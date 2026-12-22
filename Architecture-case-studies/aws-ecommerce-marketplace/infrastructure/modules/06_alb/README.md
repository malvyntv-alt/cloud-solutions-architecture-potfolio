# ALB

Routes each service path through an internal HTTP listener. The service prefix stays in the request path.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `services` | `set(string)` | Required | Service names used as resource keys. |
| `vpc` | `string` | Required | VPC ID for the network resources. |
| `subnets` | `list(string)` | Required | Private subnet IDs in at least two availability zones. |
| `sg` | `map(string)` | Required | Security group IDs keyed by network tier. |
| `certificate` | `string` | null | Regional ACM certificate ARN. |
| `production` | `bool` | false | Protect the production ALB from deletion. |
| `audit` | `string` | Required | Regional audit bucket for access logs. |

## Outputs

- `listener` - Internal ALB listener ARN.
- `targets` - ALB target group ARNs keyed by service.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "alb" {
  audit       = module.observability.audit
  certificate = try(var.internal_tls.cert, null)
  production  = var.production
  source      = "../06_alb"
  name        = var.name
  services    = local.services
  vpc         = module.vpc.id
  subnets     = module.vpc.private
  sg          = module.security_groups.ids
}
```
