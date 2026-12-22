# API GATEWAY

Checks Cognito JWTs and forwards requests through a VPC link. Applications must enforce resource ownership.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `origin` | `string` | Required | HTTPS frontend origin allowed by CORS. |
| `subnets` | `list(string)` | Required | Private subnet IDs in at least two availability zones. |
| `sg` | `map(string)` | Required | Security group IDs keyed by network tier. |
| `listener` | `string` | Required | Internal ALB listener ARN. |
| `client` | `string` | Required | Cognito app client ID. |
| `issuer` | `string` | Required | Cognito JWT issuer URL. |
| `server_name` | `string` | null | Verify the internal listener certificate against this hostname. |
| `log_key` | `string` | Required | KMS key ARN in the log group region. |

## Outputs

- `url` - HTTP API endpoint.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "api_gateway" {
  log_key     = module.observability.log_key
  server_name = try(var.internal_tls.host, null)
  origin      = var.dns == null ? "https://${module.cloudfront.host}" : "https://${var.dns.host}"
  source      = "../07_api_gateway"
  name        = var.name
  subnets     = module.vpc.private
  sg          = module.security_groups.ids
  listener    = module.alb.listener
  client      = module.cognito.client
  issuer      = module.cognito.issuer
}
```
