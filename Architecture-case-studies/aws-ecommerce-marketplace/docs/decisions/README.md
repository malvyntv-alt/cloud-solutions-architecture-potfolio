# Grove architecture decisions

[Project overview](../../README.md) / [System diagram](../architecture/marketplace.png)

The first four records describe application behavior and recovery strategy. The remaining records compare the AWS design with alternatives during this review. These are design judgments. No cloud performance or cost benchmark was run.

| Area | Records |
| --- | --- |
| Correctness | [Cart and inventory](#adr-001---split-cart-edits-from-inventory-commitments) / [Outbox](#adr-002---commit-the-order-before-contacting-the-event-bus) / [Database](#adr-006---database) |
| Request path | [Public endpoints](#adr-003---separate-browser-delivery-from-api-access) / [Compute](#adr-005---compute) / [Identity](#adr-007---identity) / [Hosting](#adr-009---hosting) |
| Operations | [Recovery](#adr-004---recover-from-copies-in-a-second-region) / [Messaging](#adr-008---messaging) / [Cache](#adr-010---cache) / [Provisioning](#adr-011---provisioning) |

## ADR 001 - Split cart edits from inventory commitments

**Decision.** Store a versioned cart per shopper in DynamoDB. Keep inventory and orders together in PostgreSQL. A cart represents intent. Adding the last mug to a bag does not reserve it.

**Why.** Cart edits need a conditional update to one shopper's record. Checkout needs a consistent view of several products and a single commit for stock and the order. Keeping those writes together avoids a distributed inventory rollback on a failed insert. A single PostgreSQL database for everything would simplify operations, particularly at demo scale.

**Consequence.** Cart cleanup can lag. If version 8 was purchased and the shopper has already saved version 9, cleanup must leave version 9 alone. Revisit the split if stale carts cause support issues or operating two stores outweighs the benefit.

[Cart API](../../microservices/cart/README.md) / [Orders transaction](../../microservices/orders/db.py)

## ADR 002 - Commit the order before contacting the event bus

**Decision.** Save delivery work in the order transaction. Retry publication and conditional cart cleanup independently after commit.

**Why.** Publishing first could announce an order that rolls back. Publishing only after commit without a durable record could lose the notification during a crash.

**Consequence.** A crash after publication and before recording success can produce a duplicate. Before adding fulfillment, persist a deduplication key based on event type and order ID and test replay. Order creation alone gives no permission to ship. The current consumer logs identifiers.

[Schema](../../microservices/orders/001_orders.sql) / [Delivery worker](../../microservices/orders/delivery.py) / [Queue diagram](../architecture/services.png)

## ADR 003 - Separate browser delivery from API access

**Decision.** Serve static assets from private S3 through CloudFront. Send browser API requests to API Gateway with Cognito access tokens. Use a VPC link and internal load balancer for path routing to private Fargate services.

**Why.** This keeps service tasks off the public internet and separates static delivery from authenticated requests. Sharing a load balancer reduces the number of routing resources compared with one per service.

**Alternative.** A public ALB with service-side token validation removes the VPC link and API Gateway. The chosen design keeps the ALB private and rejects invalid access tokens before routing to a service. It adds another routing layer to configure and troubleshoot.

**Consequence.** The storefront WAF does not cover the direct API hostname. Test API throttling, token rejection and seller ownership independently. Reassess the two entry points if API filtering requirements change.

[Network paths](../architecture/network.png) / [Terraform stack](../../infrastructure/modules/stack/main.tf)

## ADR 004 - Recover from copies in a second region

**Decision.** Plan daily production backups of Aurora and DynamoDB with cross-region copies. Provision a separate recovery environment and restore manually.

**Why.** A continuously running second stack would add recurring expense before recovery targets have been agreed. Backup copies leave a gap between the last usable copy and an outage.

**Consequence.** An empty stack cannot recover customer data. Reconcile orders, carts and stock after restoring, and recover identities and media separately. Revisit warm standby if a timed rehearsal misses the agreed recovery targets.

[Recovery rehearsal](../runbooks/recovery.md#recovery-rehearsal) / [Backup module](../../infrastructure/modules/22_disaster_recovery/main.tf)


## ADR 005 - Compute

**Decision.** Run the six FastAPI services on [ECS Fargate](../../infrastructure/modules/05_ecs/main.tf). Use Lambda for [queue consumption](../../infrastructure/modules/15_lambda/worker.py) and [media metadata](../../infrastructure/modules/21_media_processing/media.py).

**Why.** Orders runs an HTTP server and a [delivery loop](../../microservices/orders/delivery.py). Moving the API to Lambda would require a separate trigger for pending work. EKS could run the containers, but this application has no identified dependency on Kubernetes controllers. ECS on EC2 adds host capacity and patch management.

**Revisit when** measured idle time justifies a request-driven design or steady utilization warrants pricing EC2 capacity. Compare total cost and delivery delay under the same traffic trace. [AWS compute comparison](https://docs.aws.amazon.com/decision-guides/latest/decision-guides/fargate-or-lambda.html)

## ADR 006 - Database

**Decision.** The full environment uses [Aurora PostgreSQL Serverless v2](../../infrastructure/modules/09_aurora/main.tf) behind [RDS Proxy](../../infrastructure/modules/10_rds_proxy/main.tf). Local tests exercise PostgreSQL transactions.

**Why.** The checkout code already expresses ordered row locks, stock checks and uniqueness in SQL. Moving orders to DynamoDB would require redesigning that transaction. Provisioned RDS for PostgreSQL could preserve the SQL design. Aurora adds a configurable capacity range for variable demand, with a minimum capacity cost in this configuration.

**Revisit when** traffic measurements are available. Compare provisioned RDS and Aurora at the same availability target using checkout latency, peak connections and monthly cost. The local tests establish no performance advantage for Aurora. [AWS capacity model](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2.html)

## ADR 007 - Identity

**Decision.** Use a [Cognito user pool](../../infrastructure/modules/08_cognito/main.tf) and [API Gateway JWT validation](../../infrastructure/modules/07_api_gateway/main.tf). Seller permissions and resource ownership remain application concerns.

**Why.** A custom issuer would make the team responsible for credential handling, account recovery and signing keys. An external provider such as Auth0 would add a separate identity configuration without an identified requirement for it.

**Revisit when** an organization requires an existing identity provider. Before release, test valid tokens with insufficient permissions as well as expired tokens. Local signed test tokens do not verify the Cognito integration.

## ADR 008 - Messaging

**Decision.** [EventBridge](../../infrastructure/modules/13_eventbridge/main.tf) matches the order source. [SQS](../../infrastructure/modules/14_sqs/main.tf) buffers work for Lambda and isolates repeatedly failing messages.

**Why.** Direct Lambda invocation removes a queue but also removes the explicit backlog operators can inspect. SNS with SQS could handle straightforward fan-out. EventBridge keeps routing rules separate from the publisher. The current single logging consumer gives limited benefit from that flexibility. No requirement for a replayable stream justifies MSK.

**Revisit when** consumer requirements are known. If only one worker remains, compare direct SQS publication with the extra routing layer. Test replay and duplicate delivery before enabling business actions. [AWS messaging comparison](https://docs.aws.amazon.com/decision-guides/latest/decision-guides/sns-or-sqs-or-eventbridge.html)

## ADR 009 - Hosting

**Decision.** Use [CloudFront](../../infrastructure/modules/17_cloudfront/main.tf) with a private [S3 origin](../../infrastructure/modules/16_s3/main.tf) for the built storefront.

**Why.** The project manages the origin, distribution and [WAF rules](../../infrastructure/modules/19_waf/main.tf) in Terraform. Amplify Hosting would simplify build and release management. The current choice leaves asset publication and cache refresh with the release process.

**Revisit when** preview environments or frequent frontend releases make that work expensive. Compare with the portfolio's [Amplify hosting decision](../../../amplify-portfolio-hosting/docs/architecture/decisions/001-managed-static-hosting.md).

## ADR 010 - Cache

**Status.** Open for simplification. The full stack provisions [Valkey](../../infrastructure/modules/12_elasticache/main.tf). The application does not currently depend on it.

**Alternatives.** Direct database reads avoid invalidation work. A process-local cache could serve repeated catalog reads but each task could see a different value. A shared cache adds expense and still needs an expiry policy. Checkout must check authoritative stock and prices.

**Decision criterion.** Prefer no cache for the demo. Before retaining Valkey for a deployment, measure repeat reads, database load and p95 latency with and without caching. Include the [idle cost](../cost-optimization.md) and stale listing behavior in the comparison.

## ADR 011 - Provisioning

**Decision.** Compose the [Terraform modules](../../infrastructure/modules/stack/main.tf) through separate [environment roots](../../infrastructure/environments/).

**Why.** The existing modules and tests let reviewers inspect environment differences before applying a plan. CloudFormation could remove the need for a separately managed Terraform backend. CDK could express the stack in a programming language. Either change would require porting the modules and tests.

**Revisit when** a platform team standardizes on a different deployment tool or the cost of maintaining state and provider upgrades exceeds the value of reuse. Keep environment state isolated and review changes before deployment.
