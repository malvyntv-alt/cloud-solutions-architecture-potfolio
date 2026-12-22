# Grove | AWS e-commerce marketplace

[Portfolio](../../README.md) / [Decision records](docs/decisions/README.md) / [Architecture diagrams](docs/architecture/README.md) / [Validation](#evidence-and-boundaries)

Two shoppers can add the last mug to their carts. Only one should be able to buy it, even if both submit checkout at once or retry after a timeout. Grove separates cart edits from inventory commitments to protect that rule.

**Scope.** Six FastAPI services and a React storefront run locally with disposable data and simulated payments. Terraform describes the proposed AWS environment. Cloud deployment is on hold.

## High-level architecture

![Marketplace production design showing storefront delivery, authentication, private compute, data stores and event processing](docs/architecture/marketplace.svg)

[Full-size PNG](docs/architecture/marketplace.png) | [Editable SVG](docs/architecture/marketplace.svg) | [Terraform stack](infrastructure/modules/stack/main.tf)

The diagram shows the intended production deployment. The browser loads the storefront through CloudFront, signs in with Cognito and sends authenticated requests directly to API Gateway. WAF covers the storefront. API Gateway validates the token before routing requests through the VPC link to the internal Application Load Balancer.

The compute tier spans two Availability Zones. The data stores are grouped by purpose. Aurora, RDS Proxy and Valkey also use private subnets. Orders publish events for asynchronous processing, while media uploads trigger a separate metadata function. Cross-region backups support manual recovery.

## Decisions that shape the design

| Constraint | Choice and trade-off |
| --- | --- |
| A cart can change during checkout | [DynamoDB and Aurora PostgreSQL](docs/decisions/README.md#adr-001---split-cart-edits-from-inventory-commitments) separate shopper edits from stock transactions. Cleanup must check the purchased version. |
| A committed order must survive a messaging outage | [An outbox, EventBridge and SQS](docs/decisions/README.md#adr-002---commit-the-order-before-contacting-the-event-bus) let delivery retry. Consumers must handle duplicates. |
| APIs and background work have different lifetimes | [ECS Fargate and Lambda](docs/decisions/README.md#adr-005---compute) preserve long-running services while isolating short event handlers. Idle tasks still cost money. |
| Recovery has a limited budget | [Cross-region backup copies](docs/decisions/README.md#adr-004---recover-from-copies-in-a-second-region) avoid a continuously running standby. Restoration is manual and unmeasured. |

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

## Supporting material

- [Network and service paths](docs/architecture/README.md) and [Well-Architected review](docs/well-architected.md)
- [Storefront screenshot](docs/architecture/storefront.png) and [local demo](frontend/README.md#run-locally)
- [Backend tests and Terraform setup](docs/runbooks/marketplace.md), [delivery](docs/runbooks/delivery.md) and [recovery](docs/runbooks/recovery.md)
