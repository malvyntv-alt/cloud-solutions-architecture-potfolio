# Payments simulator

This service exercises payment outcomes with test orders. It does not collect card data, contact a payment provider or move money. Only local Compose and explicitly enabled dev environments should accept simulations. Production rejects the Terraform simulation flag. Never use simulated receipts for fulfillment.

## API

Use a Cognito access token. POST /payments requires a UUID Idempotency-Key header and the following JSON fields only.

```json
{"order_id":"bb479009-d439-43fb-b7a3-a14a70bdadd8","outcome":"approved"}
```

Use declined to simulate failure. The order supplies the USD amount. Only its buyer can submit a decision or read GET /payments/{order_id}. A new receipt returns 201. An identical retry returns 200 and the original receipt. Reusing a key for another order or submitting a different decision for a settled order returns 409. Disabled simulations return 403.

The transaction locks the order, writes one receipt and changes pending_payment to simulated_paid or payment_failed. Declines restore each product's inventory and advance its version. Both outcomes are terminal. A declined buyer must rebuild the cart for a new order. Unpaid orders do not expire automatically.

## Setup

Create a payments login and secret. Apply [001_payments.sql](001_payments.sql) after the Orders migration as a trusted migration owner with access to Orders and Catalog. Only the restricted settlement function can mutate other service data on this role's behalf. Supply db_secrets.payments and image_tags.payments. For test orders only, set simulate_payments to true in dev. Leave it off elsewhere.

Run the [six-service test](../README.md) to exercise concurrent duplicate requests, authorization, amount validation, inventory restoration and status transitions.
