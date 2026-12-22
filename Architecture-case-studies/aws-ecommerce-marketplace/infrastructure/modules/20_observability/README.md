# OBSERVABILITY

Retains ECS logs for 365 days and raises an alarm when the dead-letter queue has visible messages.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `dead` | `string` | Required | Dead-letter queue name. |
| `vpc` | `string` | Required | VPC to monitor. |
| `trail` | `bool` | false | Capture account-wide management events. |

## Outputs

- `log_key` - Regional key for service logs and alarms.
- `waf_key` - Key for WAF logs in us-east-1.

- `audit` - Bucket for flow, ALB and optional CloudTrail logs.

- `alerts` - Subscribe operators to this SNS topic.

- `logs` - CloudWatch log group name for ECS tasks.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "observability" {
  vpc    = module.vpc.id
  trail  = var.trail
  source = "../20_observability"
  name   = var.name
  dead   = module.sqs.dead
}
```
