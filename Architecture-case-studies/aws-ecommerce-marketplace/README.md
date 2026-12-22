# Grove | AWS e-commerce marketplace

**React + TypeScript / Six FastAPI services / PostgreSQL + DynamoDB / Terraform**

What happens when two shoppers try to buy the last mug, or a buyer retries checkout after a timeout? Grove is a homewares marketplace built around those two failure cases. Sellers manage listings and stock. Shoppers build a cart, place an order and see how a simulated payment changes inventory.

**Status** &nbsp; Runs locally with Docker. AWS deployment is on hold. The cloud diagrams show the proposed architecture. No real payments are processed.

[Run the demo](frontend/README.md#run-locally) &middot; [Architecture](#high-level-architecture) &middot; [Design decisions](docs/decisions/README.md) &middot; [Cost analysis](docs/cost-optimization.md) &middot; [Well-Architected review](docs/well-architected.md) &middot; [Interview walkthrough](docs/interview.md)

## Storefront

![Grove storefront showing the collection and product grid](docs/architecture/storefront.png)

[Start the interactive demo](frontend/README.md) to browse products, edit a seller profile, upload images, manage stock and try checkout. The demo uses one local seller identity with shopper access. Payments are simulated.

## How checkout protects the last item

1. [Cart](microservices/cart/README.md) tracks product IDs and quantities under the shopper's identity. The checkout request identifies the cart version and expected total.
2. [Orders](microservices/orders/README.md) checks current prices and locks the inventory rows in a consistent order. A competing purchase must wait and recheck availability. Stock, the pending order and its outbox record commit together in PostgreSQL.
3. If the response is lost, the buyer can retry with the same idempotency key. A second uniqueness constraint guards against ordering the same cart version with a different key.
4. [Post-commit work](microservices/orders/delivery.py) publishes the event and clears only the version purchased. A shopper's later edits survive. A [simulated decline](microservices/payments/README.md) restores stock once.

## Evidence and boundaries

| Area | Recorded local results | Still unverified |
| --- | --- | --- |
| [Application](microservices/README.md) | 18 tests across Catalog, Cart and Orders, plus a six-service journey using emulated AWS dependencies | Live Cognito, AWS permissions and event delivery |
| [Storefront](frontend/README.md) | Production build and browser walkthroughs for desktop checkout and mobile seller inventory | Hosted storefront and real sign-in |
| [Infrastructure](infrastructure/environments/) | 14 Terraform tests and dev plans against empty state | Deployment, load behavior and failover |
| [Recovery](docs/runbooks/recovery.md) | Four [backup checker tests](tests/test_backups.py) | Restore rehearsal, recovery time and data loss |
| [Security](docs/runbooks/checkov.md) | 397 Checkov checks passed and 54 failed | Finding resolution and clean rescan |

The [dev cost model](docs/cost-optimization.md) estimates **$174.39 per month** for six running services before usage-dependent costs. The local demo exercises the shopping journey without provisioning AWS resources.

**Explore the design** &nbsp; [Network](#vpc-and-network-routing) / [Services](#microservices-and-event-processing) / [Delivery](#cicd-and-service-releases) / [Recovery](#cross-region-disaster-recovery) / [Terraform setup](#start-in-dev)

## Run the backend integration tests

From the repository root with Docker Compose, run

```sh
cd microservices
docker compose -p marketjourney up --build --exit-code-from checks
docker compose -p marketjourney down
```

This disposable test uses PostgreSQL, emulated AWS services and locally signed access tokens. The [shopping journey](microservices/journey.py) exercises the service endpoints with synthetic data. It does not use AWS credentials or process real payments.

## High-level architecture

![Marketplace production design showing storefront delivery, authentication, private compute, data stores and event processing](docs/architecture/marketplace.svg)

[Full-size PNG](docs/architecture/marketplace.png) | [Editable SVG](docs/architecture/marketplace.svg) | [Terraform stack](infrastructure/modules/stack/main.tf)

The diagram shows the intended production deployment. The browser loads the storefront through CloudFront, signs in with Cognito and sends authenticated requests directly to API Gateway. WAF covers the storefront. API Gateway validates the token before routing requests through the VPC link to the internal Application Load Balancer.

The compute tier spans two Availability Zones. The data stores are grouped by purpose. Aurora, RDS Proxy and Valkey also use private subnets. Orders publish events for asynchronous processing, while media uploads trigger a separate metadata function. Cross-region backups support manual recovery.

## VPC and network routing

![Production VPC with two Availability Zones, per-zone NAT routes, gateway endpoints and API security group paths](docs/architecture/network.svg)

[Full-size PNG](docs/architecture/network.png) | [Editable SVG](docs/architecture/network.svg) | [VPC routes](infrastructure/modules/01_vpc/main.tf) | [Security group paths](infrastructure/modules/02_security_groups/locals.tf)

Read the left side from the private subnets. Each production subnet routes internet traffic through a NAT gateway in the same Availability Zone. S3 and DynamoDB traffic follows gateway endpoint routes. Dev and DR share one NAT gateway per environment to reduce costs.

Read the right side from API Gateway down. The VPC link reaches the internal load balancer over HTTPS. Fargate tasks connect to Aurora through RDS Proxy. Compute, database and cache resources share the private subnet pair, with security groups controlling connections between them. The zone numbers represent the first two available zones Terraform selects.

## Microservices and event processing

![Six Fargate routes, the order queue and failure path, and the S3 media trigger](docs/architecture/services.svg)

[Full-size PNG](docs/architecture/services.png) | [Editable SVG](docs/architecture/services.svg) | [Service permissions](infrastructure/modules/03_iam/main.tf)

The [Sellers API](microservices/sellers/README.md) manages merchant profiles and inventory views. The [Media API](microservices/media/README.md) returns an image ID for a [Catalog](microservices/catalog/README.md) listing. Shoppers add product IDs to [Cart](microservices/cart/README.md) and check out through [Orders](microservices/orders/README.md). The [Payments simulator](microservices/payments/README.md) records an approval or restores inventory on a decline. Only use it with test orders.

- **Orders** commit the purchase, stock changes and delivery tasks in one PostgreSQL transaction. A background worker publishes events with source `marketplace.orders`. EventBridge routes matching events to SQS. The [sample worker](infrastructure/modules/15_lambda/worker.py) logs event IDs. Add idempotent business processing before accepting real orders. Messages that repeatedly fail move to a dead-letter queue. Subscribe responders to the SNS topic to receive alarms.
- **Media** writes to `uploads/`. The [metadata handler](infrastructure/modules/21_media_processing/media.py) writes JSON under `metadata/` in the same bucket. The upload prefix filter keeps those writes from triggering the function again.

## CI/CD and service releases

The workflow files here are standalone examples. GitHub Actions only runs workflows from the portfolio root. Run the local commands from the marketplace directory.

![Pull request checks, manual ECR image publishing and Terraform deployment to ECS](docs/architecture/delivery.svg)

[Full-size PNG](docs/architecture/delivery.png) | [Editable SVG](docs/architecture/delivery.svg) | [GitHub Actions workflows](.github/workflows/) | [Delivery runbook](docs/runbooks/delivery.md)

Provision the ECR repositories before the first image build. Publishing an image leaves running tasks unchanged. To release a service, update its entry in `TF_CONFIG_JSON.image_tags` for the target environment, preserving all other tags. Run Terraform delivery in plan mode, review the changes and dispatch apply separately. Apply generates a fresh plan.

Terraform delivery requires Terraform CI to pass. Configure branch protection for additional required checks and GitHub environment reviewers for production approval.

## Cross-region disaster recovery

![Daily production backups in us-east-1, copies in us-west-2 and manual recovery steps](docs/architecture/recovery.svg)

[Full-size PNG](docs/architecture/recovery.png) | [Editable SVG](docs/architecture/recovery.svg) | [Backup plan](infrastructure/modules/22_disaster_recovery/main.tf) | [Recovery rehearsal](docs/runbooks/recovery.md#recovery-rehearsal)

The production plan schedules Aurora and DynamoDB backups at 05:00 UTC daily. AWS Backup retains local recovery points for 14 days and cross-region copies for 30 days. The separate DR Terraform root provisions empty resources. Operators must restore the data, reconnect services, verify the application and switch traffic manually.

Use the [read-only backup checker](scripts/verify_backups.py) with the **prod** root to inspect production copies in both regions. The **dr** root describes its own backup plan in the opposite direction. Recovery time and data loss remain unmeasured until a rehearsal succeeds.

## Start in dev

Review the [AWS plan results, cost estimate and prerequisites](docs/runbooks/dev-preflight.md) before provisioning.

Use Terraform 1.11 or newer and AWS credentials for a sandbox account. Keep the bootstrap state secure and backed up locally. Run these PowerShell commands from the repository root. Review each plan before confirming.

```powershell
Set-Location infrastructure
terraform -chdir=bootstrap init
terraform -chdir=bootstrap apply
$bucket = terraform -chdir=bootstrap output -raw bucket
$stage = "dev"
terraform "-chdir=environments/$stage" init -reconfigure "-backend-config=bucket=$bucket" "-backend-config=key=market/$stage/terraform.tfstate" "-backend-config=region=us-east-1"
# For a new dev stack only, optionally copy dev.tfvars.example to terraform.tfvars first.
terraform "-chdir=environments/$stage" plan
terraform "-chdir=environments/$stage" apply
terraform "-chdir=environments/$stage" output marketplace
```

The backend region is the bootstrap region. Use a distinct key for each environment. The shared stack under infrastructure/modules/stack calls all 23 numbered modules. Dev and prod default to us-east-1 and dr to us-west-2. Change name if it conflicts with existing resources.

**Costs start on apply even without images.** The full configuration includes NAT gateways, internal ALB, Aurora PostgreSQL, RDS Proxy, serverless Valkey, WAF and backups. Deploy only the environments you need.

## Connect the application

For all six services, follow the [full sandbox instructions](microservices/README.md#deploy-a-full-sandbox). For a lightweight environment, deploy [Cart](microservices/cart/README.md) using only the cart image tag. It runs without Aurora or a live Catalog service.

For a full stack, start with the [Catalog local setup and API reference](microservices/catalog/README.md). For AWS, provision the full stack first, create the catalog database login and apply its SQL migration before enabling the service. Substitute the real secret ARN and published image tag below.

1. Push Linux x86_64 images to the ECR URLs in the output. Use unique immutable tags. Add a terraform.tfvars file under the environment and apply again. For example

   ```hcl
   image_tags = { catalog = "v1" }
   db_secrets = { catalog = "arn:aws:secretsmanager:us-east-1:123456789012:secret:catalog-abcdef" }
   ```

   Only listed services run. Removing a key destroys that service. Valid keys are catalog, cart, media, orders, payments and sellers. Use HTTPS when internal_tls is configured and HTTP otherwise. Listen on port 8080, return 200 on /health and handle the original /service-name path prefix.
2. Configure the [storefront production build](frontend/README.md#aws-build) and upload the contents of frontend/dist to the site bucket. Serve through CloudFront. Optional dns takes host, zone (Route 53 zone ID) and cert (matching us-east-1 ACM ARN). WAF protects CloudFront only.
3. Use the Cognito issuer and client from the output. Send a valid bearer JWT to the HTTP API. Enforce seller, customer and admin permissions in the services. The private VPC link forwards requests to the ALB.
4. Tasks receive CART_TABLE, CACHE_HOST, DB_HOST, EVENT_BUS and MEDIA_BUCKET. Use TLS for cache and proxy. Create least-privilege PostgreSQL users named for each service and pass their Secrets Manager ARNs in db_secrets. The proxy and task policies use that mapping. Lightweight mode omits DB_HOST and CACHE_HOST. No task gets the master password. Supply an optional model_arn for catalog Bedrock invocation.
5. Apply the [Orders migration](microservices/orders/001_orders.sql) after Catalog and grant access through db_secrets.orders. Orders publishes with source marketplace.orders. The SQS worker logs event IDs only and acknowledges them. Implement business handling before sending real orders. Media uploads under uploads/ produce JSON metadata under metadata/.

## Operations

Read the [TLS, audit and recovery runbook](docs/runbooks/recovery.md). Production requires internal_tls. Enable trail only after checking existing account coverage. Audit data incurs storage and logging costs even in lightweight mode.

Run terraform fmt -check -recursive in infrastructure and terraform test in the initialized dev directory for a mocked plan. Run terraform validate in each initialized root.

Check regional backup opt-ins, advanced DynamoDB backup settings and encryption key permissions before the recovery rehearsal.

Production uses two NAT gateways, two tasks per enabled service, an Aurora reader and database deletion protection. Configure alarm subscribers, scaling, application authorization, database migrations and recovery testing before launch. To retire an environment, review terraform plan -destroy first. Nonempty buckets, repositories and retained backup vaults can block deletion. Preserve needed data and check for an existing matching final Aurora snapshot before destroying. The state bucket is protected from Terraform destruction.
