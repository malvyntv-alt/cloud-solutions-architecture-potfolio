# Grove setup and operations

[Architecture overview](../../README.md) / [Local storefront](../../frontend/README.md)

Run commands from the marketplace directory unless a step changes directories. Stop the interactive demo before running the backend journey. Both use the same Compose project.

## Run the backend integration tests

From the marketplace directory with Docker Compose, run

```sh
cd microservices
docker compose -p marketjourney up --build --exit-code-from checks
docker compose -p marketjourney down
```

This disposable test uses PostgreSQL, emulated AWS services and locally signed access tokens. The [shopping journey](../../microservices/journey.py) exercises the service endpoints with synthetic data. It does not use AWS credentials or process real payments.

## Start in dev

Review the [AWS plan results, cost estimate and prerequisites](../../docs/runbooks/dev-preflight.md) before provisioning.

Use Terraform 1.11 or newer and AWS credentials for a sandbox account. Keep the bootstrap state secure and backed up locally. Run these PowerShell commands from the marketplace directory. Review each plan before confirming.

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

For all six services, follow the [full sandbox instructions](../../microservices/README.md#deploy-a-full-sandbox). For a lightweight environment, deploy [Cart](../../microservices/cart/README.md) using only the cart image tag. It runs without Aurora or a live Catalog service.

For a full stack, start with the [Catalog local setup and API reference](../../microservices/catalog/README.md). For AWS, provision the full stack first, create the catalog database login and apply its SQL migration before enabling the service. Substitute the real secret ARN and published image tag below.

1. Push Linux x86_64 images to the ECR URLs in the output. Use unique immutable tags. Add a terraform.tfvars file under the environment and apply again. For example

   ```hcl
   image_tags = { catalog = "v1" }
   db_secrets = { catalog = "arn:aws:secretsmanager:us-east-1:123456789012:secret:catalog-abcdef" }
   ```

   Only listed services run. Removing a key destroys that service. Valid keys are catalog, cart, media, orders, payments and sellers. Use HTTPS when internal_tls is configured and HTTP otherwise. Listen on port 8080, return 200 on /health and handle the original /service-name path prefix.
2. Configure the [storefront production build](../../frontend/README.md#aws-build) and upload the contents of frontend/dist to the site bucket. Serve through CloudFront. Optional dns takes host, zone (Route 53 zone ID) and cert (matching us-east-1 ACM ARN). WAF protects CloudFront only.
3. Use the Cognito issuer and client from the output. Send a valid bearer JWT to the HTTP API. Enforce seller, customer and admin permissions in the services. The private VPC link forwards requests to the ALB.
4. Tasks receive CART_TABLE, CACHE_HOST, DB_HOST, EVENT_BUS and MEDIA_BUCKET. Use TLS for cache and proxy. Create least-privilege PostgreSQL users named for each service and pass their Secrets Manager ARNs in db_secrets. The proxy and task policies use that mapping. Lightweight mode omits DB_HOST and CACHE_HOST. No task gets the master password. Supply an optional model_arn for catalog Bedrock invocation.
5. Apply the [Orders migration](../../microservices/orders/001_orders.sql) after Catalog and grant access through db_secrets.orders. Orders publishes with source marketplace.orders. The SQS worker logs event IDs only and acknowledges them. Implement business handling before sending real orders. Media uploads under uploads/ produce JSON metadata under metadata/.

## Operations

Read the [TLS, audit and recovery runbook](../../docs/runbooks/recovery.md). Production requires internal_tls. Enable trail only after checking existing account coverage. Audit data incurs storage and logging costs even in lightweight mode.

Run terraform fmt -check -recursive in infrastructure and terraform test in the initialized dev directory for a mocked plan. Run terraform validate in each initialized root.

Check regional backup opt-ins, advanced DynamoDB backup settings and encryption key permissions before the recovery rehearsal.

Production uses two NAT gateways, two tasks per enabled service, an Aurora reader and database deletion protection. Configure alarm subscribers, scaling, application authorization, database migrations and recovery testing before launch. To retire an environment, review terraform plan -destroy first. Nonempty buckets, repositories and retained backup vaults can block deletion. Preserve needed data and check for an existing matching final Aurora snapshot before destroying. The state bucket is protected from Terraform destruction.
