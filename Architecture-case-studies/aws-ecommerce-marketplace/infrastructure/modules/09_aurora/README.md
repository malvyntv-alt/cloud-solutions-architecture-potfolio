# AURORA

Provisions an encrypted Aurora PostgreSQL cluster with a Serverless v2 writer, managed credentials and a production reader.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `subnets` | `list(string)` | Required | Private subnet IDs in at least two availability zones. |
| `sg` | `map(string)` | Required | Security group IDs keyed by network tier. |
| `production` | `bool` | `false` | Enable production redundancy and applicable deletion safeguards. |

## Outputs

- `secret` - Secrets Manager ARN for Aurora credentials.
- `id` - Aurora cluster identifier.
- `arn` - Aurora cluster ARN.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "aurora" {
  production = var.production
  count      = var.lightweight ? 0 : 1
  source     = "../09_aurora"
  name       = var.name
  subnets    = module.vpc.private
  sg         = module.security_groups.ids
}
```
