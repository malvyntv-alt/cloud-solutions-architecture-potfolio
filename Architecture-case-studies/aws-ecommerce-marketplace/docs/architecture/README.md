# Grove architecture diagrams

[Overview](../../README.md) / [Decision records](../decisions/README.md) / [Setup and operations](../runbooks/marketplace.md)

## High-level architecture

![Marketplace production design showing storefront delivery, authentication, private compute, data stores and event processing](../../docs/architecture/marketplace.svg)

[Full-size PNG](../../docs/architecture/marketplace.png) | [Editable SVG](../../docs/architecture/marketplace.svg) | [Terraform stack](../../infrastructure/modules/stack/main.tf)

The diagram shows the intended production deployment. The browser loads the storefront through CloudFront, signs in with Cognito and sends authenticated requests directly to API Gateway. WAF covers the storefront. API Gateway validates the token before routing requests through the VPC link to the internal Application Load Balancer.

The compute tier spans two Availability Zones. The data stores are grouped by purpose. Aurora, RDS Proxy and Valkey also use private subnets. Orders publish events for asynchronous processing, while media uploads trigger a separate metadata function. Cross-region backups support manual recovery.

## Decisions that shape the design

| Constraint | Choice and trade-off |
| --- | --- |
| A cart can change during checkout | [DynamoDB and Aurora PostgreSQL](../../docs/decisions/README.md#adr-001---split-cart-edits-from-inventory-commitments) separate shopper edits from stock transactions. Cleanup must check the purchased version. |
| A committed order must survive a messaging outage | [An outbox, EventBridge and SQS](../../docs/decisions/README.md#adr-002---commit-the-order-before-contacting-the-event-bus) let delivery retry. Consumers must handle duplicates. |
| APIs and background work have different lifetimes | [ECS Fargate and Lambda](../../docs/decisions/README.md#adr-005---compute) preserve long-running services while isolating short event handlers. Idle tasks still cost money. |
| Recovery has a limited budget | [Cross-region backup copies](../../docs/decisions/README.md#adr-004---recover-from-copies-in-a-second-region) avoid a continuously running standby. Restoration is manual and unmeasured. |

## How checkout protects the last item

1. [Cart](../../microservices/cart/README.md) tracks product IDs and quantities under the shopper's identity. The checkout request identifies the cart version and expected total.
2. [Orders](../../microservices/orders/README.md) checks current prices and locks the inventory rows in a consistent order. A competing purchase must wait and recheck availability. Stock, the pending order and its outbox record commit together in PostgreSQL.
3. If the response is lost, the buyer can retry with the same idempotency key. A second uniqueness constraint guards against ordering the same cart version with a different key.
4. [Post-commit work](../../microservices/orders/delivery.py) publishes the event and clears only the version purchased. A shopper's later edits survive. A [simulated decline](../../microservices/payments/README.md) restores stock once.

## VPC and network routing

![Production VPC with two Availability Zones, per-zone NAT routes, gateway endpoints and API security group paths](../../docs/architecture/network.svg)

[Full-size PNG](../../docs/architecture/network.png) | [Editable SVG](../../docs/architecture/network.svg) | [VPC routes](../../infrastructure/modules/01_vpc/main.tf) | [Security group paths](../../infrastructure/modules/02_security_groups/locals.tf)

Read the left side from the private subnets. Each production subnet routes internet traffic through a NAT gateway in the same Availability Zone. S3 and DynamoDB traffic follows gateway endpoint routes. Dev and DR share one NAT gateway per environment to reduce costs.

Read the right side from API Gateway down. The VPC link reaches the internal load balancer over HTTPS. Fargate tasks connect to Aurora through RDS Proxy. Compute, database and cache resources share the private subnet pair, with security groups controlling connections between them. The zone numbers represent the first two available zones Terraform selects.

## Microservices and event processing

![Six Fargate routes, the order queue and failure path, and the S3 media trigger](../../docs/architecture/services.svg)

[Full-size PNG](../../docs/architecture/services.png) | [Editable SVG](../../docs/architecture/services.svg) | [Service permissions](../../infrastructure/modules/03_iam/main.tf)

The [Sellers API](../../microservices/sellers/README.md) manages merchant profiles and inventory views. The [Media API](../../microservices/media/README.md) returns an image ID for a [Catalog](../../microservices/catalog/README.md) listing. Shoppers add product IDs to [Cart](../../microservices/cart/README.md) and check out through [Orders](../../microservices/orders/README.md). The [Payments simulator](../../microservices/payments/README.md) records an approval or restores inventory on a decline. Only use it with test orders.

- **Orders** commit the purchase, stock changes and delivery tasks in one PostgreSQL transaction. A background worker publishes events with source `marketplace.orders`. EventBridge routes matching events to SQS. The [sample worker](../../infrastructure/modules/15_lambda/worker.py) logs event IDs. Add idempotent business processing before accepting real orders. Messages that repeatedly fail move to a dead-letter queue. Subscribe responders to the SNS topic to receive alarms.
- **Media** writes to `uploads/`. The [metadata handler](../../infrastructure/modules/21_media_processing/media.py) writes JSON under `metadata/` in the same bucket. The upload prefix filter keeps those writes from triggering the function again.

## CI/CD and service releases

The workflow files here are standalone examples. GitHub Actions only runs workflows from the portfolio root. Run the local commands from the marketplace directory.

![Pull request checks, manual ECR image publishing and Terraform deployment to ECS](../../docs/architecture/delivery.svg)

[Full-size PNG](../../docs/architecture/delivery.png) | [Editable SVG](../../docs/architecture/delivery.svg) | [GitHub Actions workflows](../../.github/workflows/) | [Delivery runbook](../../docs/runbooks/delivery.md)

Provision the ECR repositories before the first image build. Publishing an image leaves running tasks unchanged. To release a service, update its entry in `TF_CONFIG_JSON.image_tags` for the target environment, preserving all other tags. Run Terraform delivery in plan mode, review the changes and dispatch apply separately. Apply generates a fresh plan.

Terraform delivery requires Terraform CI to pass. Configure branch protection for additional required checks and GitHub environment reviewers for production approval.

## Cross-region disaster recovery

![Daily production backups in us-east-1, copies in us-west-2 and manual recovery steps](../../docs/architecture/recovery.svg)

[Full-size PNG](../../docs/architecture/recovery.png) | [Editable SVG](../../docs/architecture/recovery.svg) | [Backup plan](../../infrastructure/modules/22_disaster_recovery/main.tf) | [Recovery rehearsal](../../docs/runbooks/recovery.md#recovery-rehearsal)

The production plan schedules Aurora and DynamoDB backups at 05:00 UTC daily. AWS Backup retains local recovery points for 14 days and cross-region copies for 30 days. The separate DR Terraform root provisions empty resources. Operators must restore the data, reconnect services, verify the application and switch traffic manually.

Use the [read-only backup checker](../../scripts/verify_backups.py) with the **prod** root to inspect production copies in both regions. The **dr** root describes its own backup plan in the opposite direction. Recovery time and data loss remain unmeasured until a rehearsal succeeds.
