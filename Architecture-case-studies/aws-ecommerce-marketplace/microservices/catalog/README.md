# Catalog API

FastAPI serves product listings and seller-managed stock on port 8080. PostgreSQL stores prices in integer US cents. Inventory is a seller-edited count. The [Orders API](../orders/README.md) deducts inventory at checkout using a restricted database function. Fulfillment remains outside Catalog.

## Run locally

From microservices/catalog with Docker Compose, run

```sh
docker compose run --build --rm tests
docker compose up --build -d api
curl http://127.0.0.1:8080/health
docker compose --profile test down
```

The local database uses disposable memory storage. Stopping PostgreSQL discards the test records. Only the API binds to the host, on loopback. The local role and password are for Compose only. Open /docs while the API is running to inspect the contract. Set COGNITO_ISSUER and COGNITO_CLIENT_ID before starting Compose to use real access tokens. The default placeholder issuer cannot authenticate users. The test container signs its own fixtures and substitutes only the key lookup.

## API contract

| Method | Path | Caller and behavior |
| --- | --- | --- |
| GET | /health | Readiness check against the catalog table, 503 on database errors |
| GET | /catalog | Signed-in user. Optional q matches a literal name substring. limit defaults to 20 and accepts 1 to 100. Pass the last id as after for the next page. |
| GET | /catalog/{id} | Signed-in user. Returns one active listing. |
| POST | /catalog | Seller. Creates a listing and returns 201. SKU is unique per seller. |
| PUT | /catalog/{id} | Owner. Replace details and stock using the latest version. SKU stays fixed. |
| DELETE | /catalog/{id}?version=1 | Owner. Archive the listing. Its SKU remains reserved. |

Send a [Cognito access token](https://docs.aws.amazon.com/cognito/latest/developerguide/amazon-cognito-user-pools-using-the-access-token.html) as Authorization: Bearer TOKEN. The service verifies the signature, issuer, expiration, client ID and token type. Only approved members of the sellers group can write. Ownership comes from the signed subject. Missing or archived products and attempts to edit another seller's listing return 404.

Pass an optional image_id UUID from [Media](../media/README.md). Retrieve it using GET /media/{seller_id}/{image_id}. Keep image_id in PUT requests to retain the link. Catalog does not verify that the object exists.

Example POST body

```json
{"sku":"BOWL-01","name":"Wooden bowl","description":"Maple","price_cents":1250,"stock":3}
```

Example PUT body after creation

```json
{"name":"Wooden bowl","description":"Maple","price_cents":1250,"stock":2,"version":1}
```

The update matches owner, ID and version in one database statement. On 409, reload the listing and reconcile changes before resubmitting. Duplicate SKU creation also returns 409.

## Deploy

1. Provision a full environment with the catalog image omitted. Lightweight mode has no Aurora cluster.
2. Create the PostgreSQL login catalog and its secret as described in the [delivery runbook](../../docs/runbooks/delivery.md). Run [001_catalog.sql](001_catalog.sql) on the marketplace database as a migration administrator. Never run test_role.sql on AWS.
3. Configure db_secrets.catalog and publish a Linux image to the catalog ECR repository. Add the immutable release tag to image_tags.catalog and review the plan before applying.
4. The stack supplies Cognito settings, DB_HOST and INTERNAL_TLS. The ECS role obtains an [IAM database token for the proxy](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/rds-proxy-connecting.html) per connection. The task verifies the proxy hostname against the system CA bundle. In TLS mode the task creates a temporary self-signed certificate for the ALB target connection. The listener uses the separate regional ACM certificate.
5. Assign approved sellers to the Cognito sellers group. Verify readiness, shopper reads, seller edits and cross-seller denial through the deployed API. Local tests do not verify AWS identity, networking or database grants.
