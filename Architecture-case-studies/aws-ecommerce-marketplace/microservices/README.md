# Marketplace backend

| Service | Routes | Storage |
| --- | --- | --- |
| [Catalog](catalog/README.md) | /catalog | PostgreSQL listings and inventory |
| [Cart](cart/README.md) | /cart | DynamoDB customer carts |
| [Orders](orders/README.md) | /orders | PostgreSQL purchases and delivery jobs |
| [Payments](payments/README.md) | /payments | PostgreSQL simulated receipts |
| [Sellers](sellers/README.md) | /sellers | PostgreSQL storefronts and inventory view |
| [Media](media/README.md) | /media | S3 product images |

## Run the complete shopping journey

From this directory, use Docker Compose with Linux containers.

```sh
docker compose -p marketjourney up --build --exit-code-from checks
docker compose -p marketjourney down
```

Use a fresh project for the test. The project runs PostgreSQL in memory and uses Moto to emulate DynamoDB, S3, EventBridge and SQS. The checks container hosts a temporary JWT public key endpoint and sends signed HTTP requests to all six services. No ports are published and no AWS credentials are needed. The console reports progress and the checks container exits with the test result. Stopping the project discards its data.

The [test client](journey.py) checks service readiness, authorization, seller profiles, image upload, catalog linkage, cart checkout, stock restoration, payment replay and event delivery. It calls the metadata function directly. API Gateway, AWS identity, real service permissions, automatic Lambda invocation and load balancing require separate AWS tests.

## Deploy a full sandbox

1. Provision a full dev stack without image tags. Create dedicated PostgreSQL login roles named catalog, orders, payments and sellers. Give each role its own Secrets Manager secret with a matching username. Never run the disposable test_role.sql scripts on AWS.
2. On the marketplace database apply [Catalog](catalog/001_catalog.sql), [Orders](orders/001_orders.sql), [Payments](payments/001_payments.sql) and [Sellers](sellers/001_sellers.sql) in that order using a trusted migration owner. Reapply the updated Catalog migration on existing installations to add image_id and its grant.
3. Adapt the [full dev example](../infrastructure/environments/dev/services.tfvars.example) with your four db_secrets entries. Publish each service's Linux image to its ECR repository and add all six immutable tags to image_tags. Use the [delivery runbook](../docs/runbooks/delivery.md). Enable simulate_payments only in disposable dev environments. The simulator accepts caller-selected outcomes and has no payment provider.
4. Assign test sellers in Cognito. Verify JWT authorization, private HTTPS routing, proxy access and event delivery. Test with synthetic data. The sample order Lambda logs event IDs only. Real payments, abandoned-order expiry and fulfillment are outside this sandbox.
