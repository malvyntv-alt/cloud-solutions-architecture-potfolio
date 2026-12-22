# Orders API

POST /orders checks out one version of the authenticated customer's cart. It records a pending-payment order, deducts inventory and schedules two post-commit actions. The [payment simulator](../payments/README.md) records an outcome and restores stock on a decline. Real payment capture, cancellation and fulfillment are not implemented. Use test data only.

## Local tests

From microservices/orders run the suite in a separate Compose project. The tests reset their disposable PostgreSQL tables.

```sh
docker compose -p orders-tests run --build --rm tests
docker compose -p orders-tests --profile test down
```

The suite uses PostgreSQL, DynamoDB Local, locally signed JWTs and a stubbed EventBridge client. It loads the Catalog migration from the neighboring service and creates the same table layout as Cart. The local stores are isolated from separately started Catalog and Cart projects.

For the runtime API use `docker compose up --build -d api` and visit http://127.0.0.1:8082/docs or /health. Set COGNITO_ISSUER and COGNITO_CLIENT_ID before starting for signed requests. The local EventBridge endpoint intentionally points to loopback. Without an emulator, local publications remain queued. Stop with `docker compose down`. Data is ephemeral.

## Checkout contract

Send a Cognito access token as a Bearer token. The customer ID comes from the verified subject. Fetch GET /cart and current product prices before showing the final total.

```http
POST /orders
Authorization: Bearer <access-token>
Idempotency-Key: 6751d6d2-6835-4d1a-88e4-03a3bc550efe
Content-Type: application/json

{"cart_version": 3, "expected_total_cents": 2500}
```

- **201** creates an order with product names, sellers, quantities and authoritative unit prices in US cents.
- **200** returns an existing order when the same customer retries the same key, cart version and total. Preserve the key following a timeout.
- **409** signals a reused key, previously purchased cart version, changed cart or total, or unavailable inventory. Reload the cart and prices before submitting a revised checkout.
- **GET /orders** returns the caller's latest orders. The limit defaults to 20 and is capped at 100. **GET /orders/{id}** returns one order or 404 for unknown and other customers' orders.

## Consistency and operations

Orders reads DynamoDB consistently, then takes stock in UUID order using a restricted SQL function. PostgreSQL rolls back the entire basket on failure. Database uniqueness rules protect against duplicate checkouts. The transaction includes both pending work records in orders.outbox.

After commit a background worker clears the cart only when its version still matches. A shopper editing the cart during checkout keeps the newer cart, including any purchased lines still present. Reload and reconcile before checking out again. DynamoDB and PostgreSQL do not share a transaction.

A second job publishes OrderCreated on EVENT_BUS with source marketplace.orders. Detail includes order_id, total_cents, currency and status. Delivery is at least once. Deduplicate by detail.order_id and event type before processing side effects. Database jobs retry with delays capped at five minutes. Inspect orders.outbox for overdue jobs and high attempts. SQS dead letters only cover failures downstream of publication. Readiness checks the data stores, not event delivery.

## AWS prerequisites

1. Use a full environment. Create the catalog and orders database logins and apply [the Catalog migration](../catalog/001_catalog.sql) first.
2. Run [001_orders.sql](001_orders.sql) in marketplace as a trusted migration owner with catalog table access. The orders login receives execution rights on the stock function and no direct catalog update grant. Never deploy test_role.sql.
3. Configure db_secrets.orders before adding image_tags.orders. Deploy Cart and Catalog against the same environment for a functional customer journey. ECS supplies DB_HOST, CART_TABLE, EVENT_BUS, Cognito settings, region and TLS configuration.
4. Verify RDS Proxy IAM login, cart access, publication, SQS receipt and Lambda logging in a sandbox. The sample downstream handler only logs event IDs.
