# Cart API

Each customer has one DynamoDB item keyed by the signed Cognito access token's subject. A cart holds at most 100 different product UUIDs with quantities from 1 to 99. It stores no product snapshots, prices or payment data. A UUID does not guarantee that a product exists. The [Orders API](../orders/README.md) checks current listings, prices and stock at checkout.

## Run and test

From microservices/cart with Docker Compose, run

```sh
docker compose run --build --rm tests
docker compose up --build -d api
curl http://127.0.0.1:8081/health
```

Open http://127.0.0.1:8081/docs to inspect the API. Compose exposes the API on loopback and keeps DynamoDB Local on the container network. The init service creates a disposable in-memory table. The test suite signs local JWTs and substitutes the public key lookup. To make authenticated calls outside the tests, set COGNITO_ISSUER and COGNITO_CLIENT_ID before starting Compose and use a matching Cognito access token. No authentication bypass is included.

Run `docker compose --profile test down` to stop the services and discard local carts.

## Contract

All cart routes require `Authorization: Bearer <access-token>`. Read the cart first, then send its current version on every mutation. The response contains the entire updated cart. A new cart starts at version 0.

| Method | Path | Behavior |
| --- | --- | --- |
| GET | /health | Reads a reserved key for readiness. Returns 503 on storage errors. |
| GET | /cart | Returns the caller's cart with a strongly consistent read. |
| PUT | /cart/items/{product_id}?version=0 | Add or replace the absolute quantity with a body such as `{"quantity": 2}`. |
| DELETE | /cart/items/{product_id}?version=1 | Remove one line. A missing product returns 404. |
| DELETE | /cart?version=2 | Clear all lines while retaining the new version. |

Example response after a first write

```json
{
  "version": 1,
  "items": {
    "da3a00c6-0e97-425c-9bcb-e964355b739b": 2
  }
}
```

A conditional PutItem checks that the version still matches, or that the customer key is absent on first write. On 409, read the cart again and reconcile the intended update. Clearing the cart keeps a versioned empty item so old writes cannot repopulate it. A full cart also returns 409 when adding a new product. Unknown body fields and invalid quantities return 422.

## AWS deployment

Provision the stack and ECR repository first. Publish the cart image and add its immutable tag to image_tags while retaining any other deployed services. Cart supports lightweight dev. The task needs CART_TABLE, AWS_REGION, COGNITO_ISSUER, COGNITO_CLIENT_ID and INTERNAL_TLS from the deployment. ECS supplies region credentials through its runtime and task role. The cart policy permits GetItem and PutItem on the environment table. Never copy Compose endpoint overrides or local credentials into ECS.

The container listens on port 8080. INTERNAL_TLS=true enables a temporary self-signed certificate for the private load balancer target. Verify signed requests through API Gateway, table access with the deployed role and cross-customer isolation before launch.
