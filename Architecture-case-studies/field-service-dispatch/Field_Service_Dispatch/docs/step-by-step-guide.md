# Field Service Dispatch: understand, deploy, and manage the lab

This guide reverse engineers the **current code**, then walks through a fresh
local run and an AWS staging deployment. It is not a record of the exact
historical development sequence. The [validation record](../evidence/aws-validation-2026-11-28.md)
describes the earlier lab run; following this guide creates a new environment.

## 1. What you are building

The application is a small HTTP API for dispatching work orders. PostgreSQL
stores the current state and a history of each change. In AWS, Terraform creates
the network, EKS cluster, ECR image repository, and RDS database. A migration
Job initializes the database. Helm deploys the API to EKS, and, optionally,
the AWS Load Balancer Controller creates an internal Application Load Balancer
(ALB) from the chart's Ingress.

```text
Local:  client -> localhost:8080 -> API container -> PostgreSQL container
AWS:    VPC client -> internal ALB -> API pods -> private RDS PostgreSQL
                                      ^
                          ECR image by digest; Helm release
```

In the AWS path, pods connect to PostgreSQL on port 5432 using TLS. The ALB
listens on HTTP port 80 and routes to pod port 8080. The internal ALB is not
accessible directly from your laptop over the public internet. Port-forwarding
is a separate way to test from your machine without an ALB.

### Read the project in this order

| File | Purpose |
| --- | --- |
| [schema.sql](../schema.sql) | Two tables and three synthetic seed work orders. |
| [app.py](../app.py) | HTTP routes, transaction rules, history, and reports. |
| [Dockerfile](../Dockerfile), [compose.yaml](../compose.yaml) | Build and run the local API and database. |
| [infra/](../infra/) | Root Terraform configuration and four local modules. |
| [scripts/](../scripts/) | Secret conversion, schema Job, smoke test, and staging deployment. |
| [helm/](../helm/) | Chart defaults and Kubernetes Deployment, Service, and optional Ingress. |
| [Architecture decisions](architecture/decisions/README.md) | Rationale and limitations. |

### Understand the application before deploying

`work_orders` stores the latest status, assigned technician, timestamps, and a
version. `work_order_events` records each accepted change and its actor.
`PATCH /work-orders/<id>` locks the row, checks the supplied version and status
transition, updates the order, and inserts the event in one transaction. Two
writers using the same version cannot silently overwrite one another: the stale
one receives HTTP 409. Allowed progress is `open -> assigned -> in_progress ->
completed`; reassignment is also supported.

| Route | What it checks or returns |
| --- | --- |
| `GET /healthz` | Process is responding; does not check the database. |
| `GET /readyz` | Database connection and access to the work-order table. |
| `GET /work-orders` | Current work orders and versions. |
| `PATCH /work-orders/<id>` | Change assignment or status using a JSON body containing `version`, `status`, `actor`, and, for assignment, `technician`. |
| `GET /work-orders/<id>/history` | Events ordered by version. |
| `GET /reports/completion` | Completed-job counts and median/p90 durations; optional `region`, `technician`, `customer`, and `job_type` query filters. |

The API trusts the supplied actor and has no authentication or authorization.
The lab uses the RDS master user for both migration and API access. **Use only
synthetic data in an isolated sandbox.** This is not a production security,
availability, backup, or recovery configuration.

## 2. Prepare your environment

The commands below use **Bash**, not PowerShell. On Windows, use a configured
WSL Linux shell with Docker integration, or another Bash environment with the
tools installed. Start every command from the `Field_Service_Dispatch` project
directory, not the repository's top-level directory. Keep the same shell for
the AWS steps so its variables persist; if you open another shell, set them
again. The port-forward step intentionally needs a second terminal.

For the local run you need Docker with Compose, Python 3, and curl. For AWS you
also need the AWS CLI, Terraform, kubectl, Helm **4**, and, for the optional ALB,
`eksctl`. Confirm access and versions:

```bash
docker --version
docker compose version
python3 --version
curl --version
terraform version
aws --version
kubectl version --client
helm version
eksctl version  # only needed for the ALB controller
```

Use an AWS sandbox account, credentials with the permissions required to
create the resources (including IAM roles), and service quotas sufficient for
EKS, EC2, RDS, EIP, and NAT. Verify the AWS identity and Region before
proceeding. The EKS cluster, nodes, RDS, NAT, EIP, ALB, logs, storage, and data
transfer can incur charges, including while idle.

Terraform defaults to **local state** here. State, backups, saved plans, and
credentials can contain sensitive infrastructure information. Protect them,
do not commit or share them, and retain the correct state until teardown.
Never replace or delete an existing state file just to get a fresh lab. If
using an existing environment, inspect its state and plan first; coordinate
any changes with its owner.

## 3. Run and understand the API locally

### 3.1 Start the services

```bash
docker compose up -d --build --wait
curl -fsS http://127.0.0.1:8080/healthz
curl -fsS http://127.0.0.1:8080/readyz
curl -fsS http://127.0.0.1:8080/work-orders
```

Compose starts PostgreSQL 17 with a persistent Docker volume. On **first
initialization of an empty volume**, PostgreSQL runs `schema.sql`; starting an
existing volume does not re-run the seed. The API waits for database health.
The Dockerfile installs `psycopg`, runs as a non-root user, and listens on 8080.
Expect readiness to return `{"status": "ready"}` and three work orders.
If readiness fails, inspect `docker compose logs db api`.

### 3.2 Exercise the workflow

```bash
python3 scripts/smoke.py
curl -fsS http://127.0.0.1:8080/work-orders/1/history
curl -fsS 'http://127.0.0.1:8080/reports/completion?region=DFW&job_type=repair'
```

The smoke test requires fresh seed data. It attempts two simultaneous
assignments with version 0: expect one 200 and one 409. It checks an invalid
transition, reassigns the order, starts and completes it, and checks four
history events and the report. It **mutates work order 1**; a second run against
the same database will fail. Review [smoke.py](../scripts/smoke.py) to see
the exact requests.

```bash
docker compose down
```

This stops containers but retains the volume and data. For a repeatable fresh
local test only, `docker compose down -v` deletes the Compose volume and its
data. The repository's
[CI workflow](../../../../.github/workflows/field-service-dispatch-checks.yml)
runs the same local smoke test; it does not deploy to AWS.

## 4. Trace the infrastructure before running Terraform

Terraform reads all root `.tf` files together; the order below is a learning
order, not an execution order. Terraform derives dependencies from references.

1. [provider.tf](../infra/provider.tf) sets the AWS Region from `var.region`
   and adds a project tag. [variables.tf](../infra/variables.tf) defines the
   Region, required EKS version, and operator IPv4 `/32`.
2. [network.tf](../infra/network.tf) passes `10.42.0.0/16` to
   [modules/network](../infra/modules/network). It creates two public and two
   private subnets in two availability zones, an internet gateway, and one
   shared NAT gateway. Private subnet IDs are outputs consumed by EKS and RDS.
   One shared NAT is a cost/availability trade-off, not AZ-resilient egress.
3. [eks.tf](../infra/eks.tf) passes those private subnets to
   [modules/eks](../infra/modules/eks). It creates control-plane and node IAM
   roles, control-plane logs, a cluster, and a managed node group with two
   `t3.medium` workers by default. The public Kubernetes API endpoint is
   limited to the operator CIDR; private endpoint access is enabled.
4. [ecr.tf](../infra/ecr.tf) creates the repository via
   [modules/ecr](../infra/modules/ecr). Tags are immutable and scan-on-push is
   enabled.
5. [rds.tf](../infra/rds.tf) uses the network and EKS outputs with
   [modules/rds](../infra/modules/rds). RDS is private, encrypted, PostgreSQL
   17, and Single-AZ. Its security group permits port 5432 from the EKS cluster
   security group. RDS manages the master password in Secrets Manager.
6. [outputs.tf](../infra/outputs.tf) exposes the cluster name, VPC ID, image
   repository, database host, and secret ARN for deployment. The
   [moved blocks](../infra/moved.tf) map old flat resource addresses to module
   addresses when the original state is present; they do not import resources.

Local module sources such as `./modules/network` are directories, so they do
not use the registry module `version` argument. Each module declares the AWS
provider source without a version constraint. The root
[versions.tf](../infra/versions.tf) is empty. The committed
[lock file](../infra/.terraform.lock.hcl) records the selected provider version
and checksums: normal `terraform init` reuses it; `init -upgrade` can select
a newer version. Review provider compatibility before intentionally upgrading.

## 5. Plan and create the AWS infrastructure

**Stop before applying** if the account, Region, existing state, resource
changes, expected cost, or cleanup responsibility are unclear. Choose an EKS
minor version currently in **standard support** for your Region using the
[AWS EKS version documentation](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html).
Find the actual public IPv4 address that AWS will see from your operator
connection; a VPN or changing IP can affect access.

```bash
set -euo pipefail
export AWS_REGION=us-east-2
export AWS_DEFAULT_REGION="$AWS_REGION"
export TF_VAR_region="$AWS_REGION"
export TF_VAR_eks_version='<supported-minor-version>'
export TF_VAR_operator_cidr='<operator-public-ipv4>/32'

aws sts get-caller-identity
terraform -chdir=infra init
terraform -chdir=infra validate
terraform -chdir=infra state list
terraform -chdir=infra plan -out=lab.tfplan
terraform -chdir=infra show -no-color lab.tfplan
```

Replace the placeholders before running. A fresh state has no resources; if
resources appear, do not assume the environment is disposable. Review every
create, update, replacement, and deletion, especially if using old state.
The saved plan may contain sensitive values and represents the reviewed
configuration at that moment. If it becomes stale, make and review a new plan.

Only when the plan is approved:

```bash
terraform -chdir=infra apply lab.tfplan
CLUSTER=$(terraform -chdir=infra output -raw cluster)
REPO=$(terraform -chdir=infra output -raw repository)
VPC_ID=$(terraform -chdir=infra output -raw vpc_id)
export DB_HOST=$(terraform -chdir=infra output -raw db_host)
SECRET_ARN=$(terraform -chdir=infra output -raw db_admin_secret_arn)
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER" --alias dispatch-lab
kubectl config use-context dispatch-lab
kubectl config current-context
kubectl get nodes -L topology.kubernetes.io/zone
```

Wait for both nodes to become `Ready`. Confirm `dispatch-lab` points to the
intended cluster before every Kubernetes or Helm operation. If your public IP
changes, update and review `TF_VAR_operator_cidr` through Terraform rather
than opening access broadly.

## 6. Build and publish the application image

The ECR repository requires a unique tag for each build. Build the image for
the x86-64 nodes, push it, and resolve the immutable digest used by Helm:

```bash
TAG=$(date -u +%Y%m%dT%H%M%SZ)
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "${REPO%%/*}"
docker buildx build --platform linux/amd64 --load -t "$REPO:$TAG" .
docker push "$REPO:$TAG"
DIGEST=$(aws ecr describe-images --region "$AWS_REGION" \
  --repository-name "${REPO##*/}" --image-ids imageTag="$TAG" \
  --query 'imageDetails[0].imageDigest' --output text)
export IMAGE_DIGEST="$REPO@$DIGEST"
printf 'Release image: %s\n' "$IMAGE_DIGEST"
```

Check that the result contains `@sha256:`. ECR scan-on-push is enabled; review
the findings before promoting an image. The digest identifies the exact image,
unlike a mutable tag. It does not by itself prove the image is safe.

## 7. Create the database secret and initialize the schema

The following is for the **first run** in a new namespace. The Python helper
converts the RDS-managed Secrets Manager JSON to a Kubernetes Secret with
`PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER`, `PGPASSWORD`, and `PGSSLMODE=require`.
The manifest is piped directly to kubectl, not printed to the terminal or
saved to a file. Access to Secrets Manager and Kubernetes Secrets must be
restricted. `require` encrypts the connection but does not verify the server
identity as `verify-full` would.

```bash
kubectl create namespace dispatch-staging
aws secretsmanager get-secret-value --region "$AWS_REGION" \
  --secret-id "$SECRET_ARN" --query SecretString --output text \
  | python3 scripts/db-secret.py | kubectl -n dispatch-staging create -f -
kubectl -n dispatch-staging create configmap dispatch-schema --from-file=schema.sql
kubectl -n dispatch-staging apply -f scripts/migrate.yaml
kubectl -n dispatch-staging wait --for=condition=complete --timeout=180s job/dispatch-migrate
kubectl -n dispatch-staging logs job/dispatch-migrate
```

The Job runs `psql` in a PostgreSQL 17 container with
`ON_ERROR_STOP=1` and a single transaction. It creates the two tables and
inserts the three seed rows if absent. `CREATE TABLE IF NOT EXISTS` does **not**
upgrade an existing table: real schema changes require separately designed
and reviewed migrations. The Job and ConfigMap are not managed by the Helm
chart. For a deliberate rerun, inspect existing data and Job status first;
update the ConfigMap if the schema file changed, and replace the completed Job
only after reviewing the impact. Do not expect this to reset the seed data.

## 8. Deploy the application Helm chart

Helm renders [templates/app.yaml](../helm/templates/app.yaml) using
[values.yaml](../helm/values.yaml). The release name `dispatch` becomes the
Deployment and Service name. Defaults are two replicas, `dispatch-db` as the
Secret, readiness `/readyz`, and Ingress disabled. The Deployment requests
resources, runs non-root, drops capabilities, and tries to spread pods across
zones; `ScheduleAnyway` is a preference, not a guarantee. A rolling update
allows one surge pod and zero unavailable pods. The ClusterIP Service maps
port 80 to container port 8080.

Inspect the chart, then deploy the digest:

```bash
helm lint helm
helm template dispatch helm -n dispatch-staging --set-string image="$IMAGE_DIGEST"
bash scripts/deploy-stage.sh
helm -n dispatch-staging status dispatch
kubectl -n dispatch-staging rollout status deployment/dispatch --timeout=5m
kubectl -n dispatch-staging get pods -o wide
kubectl -n dispatch-staging get service dispatch
```

The script checks that the image reference contains `@sha256:` and runs
`helm upgrade --install` with Helm 4's `--rollback-on-failure`. It does not
create or migrate the database. A successful rollout should show two ready
pods. The Service is cluster-internal until an Ingress is enabled.

**Important for later upgrades:** the script passes a new image value but does
not pass `--reuse-values`. On an existing release that has other overrides,
such as enabled Ingress, Helm can reset those overrides to chart defaults.
Use the explicit upgrade in section 10 to retain them, and inspect effective
values after any upgrade.

### 8.1 Test the deployed API

In a second Bash terminal, using the same kubeconfig and context:

```bash
kubectl --context dispatch-lab -n dispatch-staging port-forward svc/dispatch 8080:80
```

Keep it running. Stop a local Compose API first if it already occupies port
8080. In the first terminal:

```bash
curl -fsS http://127.0.0.1:8080/readyz
python3 scripts/smoke.py
curl -fsS http://127.0.0.1:8080/work-orders/1/history
curl -fsS 'http://127.0.0.1:8080/reports/completion?region=DFW&job_type=repair'
```

The smoke test requires fresh AWS seed data and changes work order 1. Expect
the same 200/409 concurrency result and four history events as locally. Stop
the port-forward with Ctrl+C when finished. Do not rerun the smoke test on the
same seeded order without deliberately resetting disposable data.

## 9. Optional: install the ALB controller and enable internal ingress

The chart does not install the AWS Load Balancer Controller, its IAM role, or
an OIDC provider. Complete this section only if you need ALB access and have
IAM permissions. The commands below use IRSA on EC2 nodes. Use a unique IAM
policy and role name for this lab, and first check whether resources of those
names or an OIDC provider already exist. Do not overwrite or delete resources
shared with another environment.

Follow the current [AWS controller Helm installation guide](https://docs.aws.amazon.com/eks/latest/userguide/lbc-helm.html)
to check version compatibility, prerequisites, policy contents, and any changed
steps. The example below uses the version shown in that guide when this guide
was written; verify that it remains appropriate for your cluster. `curl`,
`eksctl`, IAM policy creation, and the controller install create or modify
resources outside Terraform and need separate cleanup.

```bash
export LBC_VERSION=3.6.3
export LBC_POLICY_NAME=field-dispatch-lab-lbc-policy
export LBC_ROLE_NAME=field-dispatch-lab-lbc-role
curl -fsSLo iam_policy.json \
  "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v${LBC_VERSION}/docs/install/iam_policy.json"
```

Review the downloaded policy before creating it. This URL is for the standard
AWS partition; use the appropriate policy from AWS's guide for other
partitions.

```bash
POLICY_ARN=$(aws iam create-policy --policy-name "$LBC_POLICY_NAME" \
  --policy-document file://iam_policy.json --query 'Policy.Arn' --output text)
eksctl utils associate-iam-oidc-provider --cluster "$CLUSTER" \
  --region "$AWS_REGION" --approve
eksctl create iamserviceaccount --cluster "$CLUSTER" --region "$AWS_REGION" \
  --namespace kube-system --name aws-load-balancer-controller \
  --role-name "$LBC_ROLE_NAME" --attach-policy-arn "$POLICY_ARN" --approve
helm repo add eks https://aws.github.io/eks-charts
helm repo update eks
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system --version "$LBC_VERSION" \
  --set clusterName="$CLUSTER" --set region="$AWS_REGION" --set vpcId="$VPC_ID" \
  --set serviceAccount.create=false --set serviceAccount.name=aws-load-balancer-controller
kubectl -n kube-system rollout status deployment/aws-load-balancer-controller --timeout=5m
```

Record the policy ARN and any created IAM/OIDC resources for cleanup. If a
policy, role, or service account already exists, stop and follow the reuse
instructions in the AWS guide instead of creating duplicates or overwriting
one. The AWS guide also explains controller upgrades and CRD updates; chart
upgrades do not automatically upgrade its CRDs.

Enable the existing chart's Ingress without discarding the image override:

```bash
helm upgrade dispatch helm -n dispatch-staging --reuse-values \
  --set ingress.enabled=true --rollback-on-failure --timeout 5m
kubectl -n dispatch-staging get ingress dispatch
kubectl -n dispatch-staging describe ingress dispatch
```

The controller discovers private subnets by their internal-ELB tags and
reconciles an internal ALB with IP targets and `/readyz` health checks. Wait
for an Ingress address and healthy targets in the AWS console. Test from a
client with network access **inside the VPC**, for example via an authorized
VPN or existing managed test host:

```bash
ALB_HOST=$(kubectl -n dispatch-staging get ingress dispatch -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
printf 'Internal ALB: %s\n' "$ALB_HOST"
```

Run the following on the VPC-connected client after substituting that
hostname; the post-smoke checks are read-only:

```bash
curl -fsS "http://<internal-alb-hostname>/readyz"
curl -fsS "http://<internal-alb-hostname>/work-orders/1/history"
curl -fsS 'http://<internal-alb-hostname>/reports/completion?region=DFW&job_type=repair'
```

The internal ALB is HTTP, not HTTPS. Public HTTPS, DNS, authentication, and
production ingress are not implemented by this lab. Do not expose this
unauthenticated API publicly with real data.

## 10. Manage and troubleshoot the Helm release

### Inspect

```bash
helm -n dispatch-staging list
helm -n dispatch-staging status dispatch
helm -n dispatch-staging get values dispatch -a
helm -n dispatch-staging history dispatch
kubectl -n dispatch-staging get deployment,pods,service,ingress
kubectl -n dispatch-staging describe deployment dispatch
kubectl -n dispatch-staging logs deployment/dispatch --all-containers=true
```

`helm get values -a` includes computed defaults. Avoid publishing command
output that contains secrets; this chart refers to a Secret by name rather
than putting database credentials into Helm values.

### Upgrade or change configuration

Build and push a new uniquely tagged image as in section 6, set the new
`IMAGE_DIGEST`, and review the image scan. For an existing release, explicitly
retain overrides such as enabled Ingress:

```bash
helm upgrade dispatch helm -n dispatch-staging --reuse-values \
  --set-string image="$IMAGE_DIGEST" --rollback-on-failure --timeout 5m
kubectl -n dispatch-staging rollout status deployment/dispatch --timeout=5m
helm -n dispatch-staging get values dispatch -a
helm -n dispatch-staging history dispatch
```

Use the same pattern for a reviewed change such as `--set replicas=3`; check
node capacity and pod placement. When changing chart defaults or templates,
review how `--reuse-values` interacts with those changes and provide any new
values explicitly. Keep the release, namespace, kubeconfig context, image
digest, and rollback revision in your change record.

### Roll back

Find a known-good revision in `helm history`, then explicitly substitute it:

```bash
helm rollback dispatch <known-good-revision> -n dispatch-staging --wait --timeout 5m
kubectl -n dispatch-staging rollout status deployment/dispatch --timeout=5m
helm -n dispatch-staging history dispatch
```

Verify readiness and history with port-forward or the internal ALB. Helm rolls
back Kubernetes release resources, **not database data or schema**. Check
that the old application is compatible with the current schema before rolling
back. The optional failure drill in the [README](../README.md#failed-rollout-and-recovery)
intentionally breaks readiness and is for disposable staging only.

### Common checks

| Symptom | Start here |
| --- | --- |
| `kubectl` cannot reach the cluster | Check `kubectl config current-context`, AWS identity, Region, operator public IP/CIDR, and network access. |
| Job fails or pods are unready | Inspect `kubectl -n dispatch-staging describe job dispatch-migrate`, Job logs, pod events and API logs. Check Secret existence without printing its contents, database host, TLS, and the 5432 security-group path. |
| Image pull fails | Check the ECR digest, Region, node role pull permissions, node networking, and pod events. |
| Ingress has no address or targets are unhealthy | Check controller rollout and logs, controller IAM permissions, subnet tags, Ingress events, pod readiness, and ALB target health. |
| Smoke test returns an unexpected version | It expects a fresh database and consumes work order 1; inspect current order/history rather than blindly retrying. |

For example, `kubectl -n dispatch-staging get secret dispatch-db` checks for
the Secret without displaying its data. Kubernetes Secrets are still sensitive
and need appropriate RBAC and encryption controls.

## 11. Tear down the disposable lab

**Data-loss warning:** this Terraform configuration skips the final RDS
snapshot, deletes automated backups, and force-deletes ECR images. Destroying
it deletes the lab database and images. Confirm the account, Region, cluster,
state, backups, and all resources in the destroy plan before approval.
`docker compose down -v` separately deletes local database data.

Keep the controller running while deleting the application release so it can
remove its ALB and target groups:

```bash
kubectl config current-context
helm uninstall dispatch -n dispatch-staging --wait
kubectl -n dispatch-staging get ingress
```

Wait until the Ingress and its AWS ALB, target groups, and controller-managed
security groups are actually gone. Check the specific resource IDs in AWS;
Helm completion alone is not proof of AWS cleanup.

If you installed the controller in section 9 and confirmed these resources
belong only to this lab, remove its release, `eksctl` service account stack,
and IAM policy. Check that `CLUSTER`, `AWS_REGION`, and `POLICY_ARN` still refer
to the resources recorded in section 9:

```bash
helm uninstall aws-load-balancer-controller -n kube-system --wait
eksctl delete iamserviceaccount --cluster "$CLUSTER" --region "$AWS_REGION" \
  --namespace kube-system --name aws-load-balancer-controller --wait
aws iam delete-policy --policy-arn "$POLICY_ARN"
```

If any resource is shared or was installed differently, stop and follow its
owner's cleanup procedure instead. Remove an OIDC provider only after
confirming it is not used by any other service account or cluster.

The migration Job, ConfigMap, and database Secret are outside the chart.
Once their data is no longer needed, delete the **dedicated lab namespace**:

```bash
kubectl delete namespace dispatch-staging
terraform -chdir=infra plan -destroy -out=lab-destroy.tfplan
terraform -chdir=infra show -no-color lab-destroy.tfplan
```

After reviewing and approving that destroy plan:

```bash
terraform -chdir=infra apply lab-destroy.tfplan
terraform -chdir=infra state list
```

An empty state is not sufficient proof of cleanup. Verify the actual lab EKS
cluster and workers, RDS and managed secret, ECR repository, ALB and target
groups, NAT, EIP, volumes, logs, IAM resources, and any separately created
snapshots or DNS/certificates in the correct account and Region. Delete the
downloaded `iam_policy.json` and saved plans only when no longer needed and
after confirming their exact paths. Retain state and evidence according to
your organization's security and retention requirements.
