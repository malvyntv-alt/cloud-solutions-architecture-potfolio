# Field Service Dispatch Modernization

A field service API for assigning work orders, tracking status changes, and reporting completion times. The staging lab ran on Amazon EKS with RDS PostgreSQL and an internal Application Load Balancer.

**Design focus** Keep each work-order update and its history in one transaction, reject stale assignments, and verify that a failed application rollout can be reversed without losing committed data.

[Architecture](#architecture) · [Step-by-step guide](docs/step-by-step-guide.md) · [Decisions](docs/architecture/decisions/README.md) · [AWS deployment](#3-build-and-verify-the-api-through-eks) · [AWS validation](evidence/aws-validation-2026-11-28.md) · [Portfolio case study](https://malvernvito.com/field-service-dispatch.html)

## Business case and architecture decisions

Dispatchers need to assign or reassign jobs without overwriting another dispatcher's work. Technicians need to record when work starts and finishes. Managers need a history they can use to explain changes and a report they can filter by region, technician, customer, and job type. The API reports job counts, median, and 90th-percentile times for both creation-to-completion and start-to-completion. It attributes a completed job to the technician assigned when it finished.

| Decision | Rationale and trade-off |
| --- | --- |
| [001 · Commit the work order and history together](docs/architecture/decisions/README.md#001-commit-the-work-order-and-history-together) | PostgreSQL commits both records together. Row locks and version checks prevent silent overwrites. A caller that receives HTTP 409 must refresh before retrying. |
| [002 · Use private EKS workers and an internal ALB](docs/architecture/decisions/README.md#002-use-private-eks-workers-and-an-internal-alb) | Two replicas across two Availability Zones let the lab test rolling deployments and ALB target health. EKS adds cluster and controller operations. |
| [003 · Use private managed PostgreSQL](docs/architecture/decisions/README.md#003-use-private-managed-postgresql) | RDS supports the transaction model and SQL percentile reports. The lab database remains a Single-AZ dependency. |
| [004 · Deploy by digest and roll back on failed readiness](docs/architecture/decisions/README.md#004-deploy-by-digest-and-roll-back-on-failed-readiness) | The digest identifies the exact artifact Helm deploys. Helm can restore the application release after a failed probe. Database schema compatibility needs its own review. |

## Architecture

### Verified staging flow

```mermaid
flowchart LR
    Client["Test client inside the VPC"] -->|HTTP 80| ALB["Internal Application Load Balancer"]
    ALB -->|Pod IP :8080| A["EKS API pod in AZ A"]
    ALB -->|Pod IP :8080| B["EKS API pod in AZ B"]
    A -->|PostgreSQL TLS :5432| DB[("Private Single-AZ RDS PostgreSQL")]
    B -->|PostgreSQL TLS :5432| DB
    ECR["Amazon ECR image digest"] -.-> A
    ECR -.-> B
```

The AWS Load Balancer Controller reconciles the Helm Ingress, and the ALB checks pod targets at `/readyz`. The deployment process reads the RDS-managed credential from Secrets Manager and passes it to a Kubernetes Secret used by the migration Job and API.

### Target request and release workflow

[![Field Service Dispatch target architecture and release workflow](docs/architecture/diagrams/target-architecture.png)](docs/architecture/diagrams/target-architecture.png)

The diagram shows the original target design. Route 53, public HTTPS ingress, and production promotion remain planned. The staging exercise verified the internal HTTP ALB, private EKS workers, TLS to RDS, digest-pinned deployment, and rollback. The diagram's “Cloud deployment pending” footer predates that exercise.

## Validation and lab scope

- The local smoke test verified concurrent assignments and persistence after an API restart. [Local test output](evidence/local-run.txt)
- On November 28, 2026, both ALB targets were healthy. Competing assignments returned HTTP 200 and 409. Helm restored the healthy release in 93.7 seconds, all eight sampled ALB checks returned HTTP 200, and the completed work order retained all four history entries. [AWS validation record](evidence/aws-validation-2026-11-28.md)
- The AMI drill was skipped because the node group already matched the AWS recommended release. Teardown was pending at the end of validation.
- The lab uses synthetic data, trusts the caller-supplied actor, and uses the RDS master credential. Production requires authenticated actors, authorization, and a least-privilege runtime database role.

## 1. Run one work order locally

Use Docker with Compose and Python 3. Run from the repository root. Follow work order 1 from assignment through reassignment, completion, history, and the manager report. The smoke test also sends competing assignments and checks that a stale update returns HTTP 409. Save the smoke output as your baseline for AWS.

```bash
docker compose up -d --build --wait
curl -fsS http://127.0.0.1:8080/readyz
python3 scripts/smoke.py
docker compose logs --no-color
docker compose down
```

The smoke test expects fresh seed data and uses work order 1. Run `docker compose down -v` only when you want to discard the lab data and repeat from the seed. The same smoke test runs in the included GitHub Actions workflow.

## 2. Trace the modules and review one Terraform plan

Run Terraform from the `infra/` root using the existing `terraform -chdir=infra ...` commands. Start with the root files in this order, then open the matching folder under `infra/modules/`. Each module has its own `main.tf`, `variables.tf`, `outputs.tf`, and provider declaration.

| Root file | Module | What to trace |
| --- | --- | --- |
| `network.tf` | `modules/network/` | VPC, public and private subnets, internet gateway and NAT. Follow the private subnet IDs into EKS and RDS. |
| `eks.tf` | `modules/eks/` | Cluster and node IAM roles, control plane logging, managed EC2 node group, and cluster security group output. |
| `ecr.tf` | `modules/ecr/` | Image repository, tag immutability, scan-on-push, and the repository URL used by the build. |
| `rds.tf` | `modules/rds/` | Private PostgreSQL, database security group, port 5432 rule referencing the EKS cluster security group, and connection outputs. |

Root `variables.tf` holds operator inputs. Root `outputs.tf` preserves the names the deployment commands consume. `moved.tf` maps the original addresses to their module addresses if you already have state from the flat configuration. Review the plan before applying, especially if Terraform proposes replacements. A fresh sandbox has no prior state to move.

The ALB is created when the AWS Load Balancer Controller reconciles the Helm-managed Ingress. Keep the controller running during Ingress cleanup so it can remove those AWS resources.

### Plan checkpoint

Use a dedicated AWS sandbox, AWS CLI credentials, Terraform, Docker, Helm 4 and kubectl. Keep the Terraform state in a location you can use for teardown. Set your AWS Region and choose a Kubernetes version in EKS standard support. Commands below use Bash and an IPv4 `/32` for the operator. The plan includes two private node subnets and one shared NAT gateway, an ECR repository, and a private Single-AZ RDS instance. All work orders are synthetic. The lab API trusts the supplied actor and uses the RDS master login. A production implementation needs authenticated users, authorization, and a separately provisioned least-privilege app database role.

If `infra/terraform.tfvars` exists, Terraform loads it automatically and its
values override the corresponding `TF_VAR_*` environment variables below.
Review the effective values before planning. For Windows PowerShell commands,
see the [step-by-step guide](docs/step-by-step-guide.md#12-windows-powershell-deployment-walkthrough).

```bash
set -euo pipefail
export AWS_REGION=us-east-2
export TF_VAR_region="$AWS_REGION"
export TF_VAR_eks_version='<supported minor version>'
export TF_VAR_operator_cidr='<your public IPv4>/32'
aws sts get-caller-identity
terraform -chdir=infra init
terraform -chdir=infra validate
terraform -chdir=infra plan -out=lab.tfplan
terraform -chdir=infra show -no-color lab.tfplan
```

Follow `infra/modules/network/outputs.tf` → `infra/eks.tf` → `infra/modules/eks/outputs.tf` → `infra/rds.tf`. Identify the public load balancer subnets, the private node and database placement, and the rule allowing EKS to reach PostgreSQL on TCP 5432. Before applying, identify the resources that can incur idle charges, including the EKS cluster, EC2 nodes, RDS, and NAT gateway. Record your expected resources and any proposed replacements. Keep the saved plan and state private.

## 3. Build and verify the API through EKS

Apply the reviewed plan from your sandbox, then follow the image from ECR to a running pod.

```bash
terraform -chdir=infra apply lab.tfplan
CLUSTER=$(terraform -chdir=infra output -raw cluster)
REPO=$(terraform -chdir=infra output -raw repository)
export DB_HOST=$(terraform -chdir=infra output -raw db_host)
SECRET_ARN=$(terraform -chdir=infra output -raw db_admin_secret_arn)
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER" --alias dispatch-lab
kubectl --context dispatch-lab get nodes -L topology.kubernetes.io/zone
kubectl config use-context dispatch-lab
```

### Publish the image, initialize PostgreSQL, and deploy with Helm

Use a unique ECR tag per build. For a release rehearsal, scan the image with your CI scanner before publishing and review the scan results before promotion. ECR scan-on-push is also enabled.

```bash
TAG=$(date -u +%Y%m%dT%H%M%SZ)
aws ecr get-login-password | docker login --username AWS --password-stdin "${REPO%%/*}"
docker buildx build --platform linux/amd64 --load -t "$REPO:$TAG" .
docker push "$REPO:$TAG"
DIGEST=$(aws ecr describe-images --repository-name "${REPO##*/}" \
  --image-ids imageTag="$TAG" --query 'imageDetails[0].imageDigest' --output text)
export IMAGE_DIGEST="$REPO@$DIGEST"

kubectl create namespace dispatch-staging
aws secretsmanager get-secret-value --secret-id "$SECRET_ARN" --query SecretString --output text \
  | python3 scripts/db-secret.py | kubectl -n dispatch-staging create -f -
kubectl -n dispatch-staging create configmap dispatch-schema --from-file=schema.sql
kubectl -n dispatch-staging apply -f scripts/migrate.yaml
kubectl -n dispatch-staging wait --for=condition=complete --timeout=180s job/dispatch-migrate
bash scripts/deploy-stage.sh
kubectl -n dispatch-staging get pods -o wide
```

Use `kubectl -n dispatch-staging port-forward svc/dispatch 8080:80` in a separate terminal and run `python3 scripts/smoke.py`. Save the pod placement, smoke output, and timings. Do not capture secret manifests.

## 4. Add the ALB and trace a request

Install AWS Load Balancer Controller using the AWS EKS Helm guide and a dedicated controller IAM role. Upgrade the staging release with `--reuse-values --set ingress.enabled=true` for an internal ALB, then test it from inside the VPC. For a short external synthetic-data drill, set `ingress.scheme=internet-facing` and `--set-string ingress.inboundCidrs="$TF_VAR_operator_cidr"` when enabling ingress. Capture its target health and response status. The public HTTPS and Route 53 portions of the portfolio design require an ACM certificate, an HTTPS listener and a hosted zone.

The smoke test mutates work order 1 and expects fresh data. Use read-only checks through the ALB after the port-forward smoke test. Request `/readyz`, `/work-orders/1/history`, and `/reports/completion?region=DFW&job_type=repair`. Compare the same job history and report with your port-forward baseline. Trace the request from the ALB listener and target group to the pod IP, then use the API logs and readiness response to check database connectivity.

AWS Load Balancer Controller installation guide: https://docs.aws.amazon.com/eks/latest/userguide/lbc-helm.html

## 5. Recover a rollout, rehearse maintenance, and tear down

### Failed rollout and recovery

Simulate a staging deployment with `helm upgrade dispatch helm -n dispatch-staging --reuse-values --set readinessPath=/broken --rollback-on-failure --timeout 90s`. In another terminal, watch pods and capture `kubectl describe pod` and events while the failed replica still exists. Time the failure and automatic rollback. Verify `helm history`, readiness, and the completed work order and four history events. Keep the observed result and the expected result separate.

### Managed node maintenance

During an EKS managed node group AMI update, continuously send requests via the ALB and record total requests, observed errors, and recovery time. Capture node versions and pod placement before and after. Treat the EKS minor-version upgrade as another change, with version compatibility checks and a separate control plane, add-on, and node update record.

### Optional release promotion drill

Promote the same digest after approval. Use a separate production namespace and a separate initialized database with its own secret for a real staging/production exercise. The Terraform sandbox provisions one database for staging. Capture the digest, approver, rollout status, and smoke evidence. The included workflow validates locally. Cloud promotion in this runbook is manual.

### Teardown and evidence

Before removing the cluster, remove any stage or production releases containing Ingress or load-balanced Services. Keep the controller running until their AWS load balancer, target groups, and controller-managed security groups disappear. Record the created resource IDs before teardown and query those exact IDs afterward. Remove the controller and its separately created IAM resources, plus any external DNS record or certificate created for the lab.

```bash
helm uninstall dispatch -n dispatch-staging --wait
terraform -chdir=infra plan -destroy -out=lab-destroy.tfplan
terraform -chdir=infra apply lab-destroy.tfplan
terraform -chdir=infra state list
```

An empty Terraform state is one check. In the AWS Region, also verify the lab EKS cluster and worker group, RDS instance, ALB and target groups, NAT gateway, Elastic IP, EC2 volumes, ECR repository, and any extra logs or snapshots created during drills. Record the actual cleanup result. The sandbox configuration deletes the seeded RDS data without a final snapshot and force-deletes the lab ECR repository during destroy.

For each drill, record the timestamp, symptom, hypothesis, command output, cause, remediation, validation, and elapsed time. For a change, include the prechecks, approval, rollout outcome, rollback trigger, and customer-facing request results.
