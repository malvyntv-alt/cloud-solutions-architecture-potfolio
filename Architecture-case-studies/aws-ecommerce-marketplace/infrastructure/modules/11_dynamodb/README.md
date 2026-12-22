# DYNAMODB

Stores carts by customer key with on-demand billing and point-in-time recovery.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |

## Outputs

- `arn` - Cart table ARN.
- `table` - Cart table name.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "dynamodb" {
  source = "../11_dynamodb"
  name   = var.name

}
```
