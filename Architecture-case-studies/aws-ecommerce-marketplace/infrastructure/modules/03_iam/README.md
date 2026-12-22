# IAM

Creates ECS execution and task roles. The cart, orders and media tasks receive separate permissions. Orders can read and conditionally update the cart table and publish to the marketplace event bus.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `services` | `set(string)` | Required | Service names used as resource keys. |
| `cart` | `string` | Required | Cart DynamoDB table ARN. |
| `bus` | `string` | Required | Order event bus ARN. |
| `media` | `string` | Required | Media bucket ARN. |
| `db_access` | `map(string)` | `{}` | Proxy database user ARNs by service. |

## Outputs

- `execution` - ECS task execution role ARN.
- `roles` - Task role ARNs keyed by service.
- `catalog` - Catalog task role name.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "iam" {
  db_access = var.lightweight ? {} : { for service in keys(var.db_secrets) : service => "${module.rds_proxy[0].connect_prefix}/${service}" }
  source    = "../03_iam"
  services  = local.services
  cart      = module.dynamodb.arn
  bus       = module.eventbridge.arn
  media     = module.s3.arns.media
}
```
