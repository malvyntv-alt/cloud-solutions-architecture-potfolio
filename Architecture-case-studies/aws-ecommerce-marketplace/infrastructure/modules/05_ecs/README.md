# ECS

Runs one Fargate task per configured tag and two in production. Containers must listen on port 8080 and serve /health.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `tags` | `map(string)` | Required | Image tags keyed by service to deploy. |
| `urls` | `map(string)` | Required | ECR repository URLs keyed by service. |
| `targets` | `map(string)` | Required | ALB target group ARNs keyed by service. |
| `roles` | `map(string)` | Required | Task role ARNs keyed by service. |
| `execution` | `string` | Required | ECS task execution role ARN. |
| `logs` | `string` | Required | CloudWatch log group name for ECS tasks. |
| `subnets` | `list(string)` | Required | Private subnet IDs in at least two availability zones. |
| `sg` | `string` | Required | Security group ID for ECS tasks. |
| `env` | `map(string)` | Required | Nonsecret environment variables shared by all tasks. |
| `production` | `bool` | `false` | Enable production redundancy and applicable deletion safeguards. |

## Outputs

No exported values.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "ecs" {
  production = var.production
  source     = "../05_ecs"
  name       = var.name
  tags       = var.image_tags
  urls       = module.ecr.urls
  targets    = module.alb.targets
  roles      = module.iam.roles
  execution  = module.iam.execution
  logs       = module.observability.logs
  subnets    = module.vpc.private
  sg         = module.security_groups.ids.app
  env = merge({
    CART_TABLE   = module.dynamodb.table
    EVENT_BUS    = module.eventbridge.arn
    MEDIA_BUCKET = module.s3.names.media
    }, var.lightweight ? {} : {
    CACHE_HOST = module.elasticache[0].host
    DB_HOST    = module.rds_proxy[0].endpoint
  })
  depends_on = [module.alb, module.iam]
}
```
