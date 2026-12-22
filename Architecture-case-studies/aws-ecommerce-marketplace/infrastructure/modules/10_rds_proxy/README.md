# RDS PROXY

Connects a TLS-only proxy to Aurora. Configure application credentials and IAM connect permissions before using it.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `subnets` | `list(string)` | Required | Private subnet IDs in at least two availability zones. |
| `sg` | `map(string)` | Required | Security group IDs keyed by network tier. |
| `secret` | `string` | Required | Secrets Manager ARN for Aurora credentials. |
| `cluster` | `string` | Required | Aurora cluster identifier. |
| `db_secrets` | `map(string)` | `{}` | Secret ARNs keyed by service. Database usernames must match service names. |

## Outputs

- `connect_prefix` - Proxy database user ARN prefix.

- `endpoint` - RDS Proxy endpoint.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "rds_proxy" {
  db_secrets = var.db_secrets
  depends_on = [module.aurora]
  count      = var.lightweight ? 0 : 1
  source     = "../10_rds_proxy"
  name       = var.name
  subnets    = module.vpc.private
  sg         = module.security_groups.ids
  secret     = module.aurora[0].secret
  cluster    = module.aurora[0].id
}
```
