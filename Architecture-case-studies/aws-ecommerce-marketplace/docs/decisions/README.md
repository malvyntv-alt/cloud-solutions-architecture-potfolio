# Grove architecture decisions

[Project overview](../../README.md) / [System diagram](../architecture/marketplace.png)

These records describe decisions in the current implementation and Terraform design. Each includes a reason to revisit it.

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

**Consequence.** The storefront WAF does not cover the direct API hostname. Test API throttling, token rejection and seller ownership independently. Reassess the two entry points if API filtering requirements change.

[Network paths](../architecture/network.png) / [Terraform stack](../../infrastructure/modules/stack/main.tf)

## ADR 004 - Recover from copies in a second region

**Decision.** Plan daily production backups of Aurora and DynamoDB with cross-region copies. Provision a separate recovery environment and restore manually.

**Why.** A continuously running second stack would add recurring expense before recovery targets have been agreed. Backup copies leave a gap between the last usable copy and an outage.

**Consequence.** An empty stack cannot recover customer data. Reconcile orders, carts and stock after restoring, and recover identities and media separately. Revisit warm standby if a timed rehearsal misses the agreed recovery targets.

[Recovery rehearsal](../runbooks/recovery.md#recovery-rehearsal) / [Backup module](../../infrastructure/modules/22_disaster_recovery/main.tf)
