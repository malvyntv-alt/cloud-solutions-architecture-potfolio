# EVENTBRIDGE

Matches events with source marketplace.orders on the custom bus.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |

## Outputs

- `rule` - EventBridge order rule ARN.
- `arn` - Order event bus ARN.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "eventbridge" {
  source = "../13_eventbridge"
  name   = var.name

}
```
