# ELASTICACHE

Provides a private serverless Valkey cache. Use a TLS-capable client.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `subnets` | `list(string)` | Required | Private subnet IDs in at least two availability zones. |
| `sg` | `map(string)` | Required | Security group IDs keyed by network tier. |

## Outputs

- `host` - Valkey cache hostname.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "elasticache" {
  count   = var.lightweight ? 0 : 1
  source  = "../12_elasticache"
  name    = var.name
  subnets = module.vpc.private
  sg      = module.security_groups.ids
}
```
