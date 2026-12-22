# SQS

Delivers order events to SQS and isolates messages after five unsuccessful receives.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `rule` | `string` | Required | EventBridge order rule ARN. |

## Outputs

- `arn` - Order queue ARN.
- `dead` - Dead-letter queue name.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "sqs" {
  source = "../14_sqs"
  name   = var.name
  rule   = module.eventbridge.rule
}
```
