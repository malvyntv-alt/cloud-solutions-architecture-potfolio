# DISASTER RECOVERY

Schedules daily Aurora and DynamoDB backups with 14 days of local retention and 30 days for remote copies. Restore and failover are manual.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `cluster` | `string` | Required | Aurora cluster ARN. |
| `table` | `string` | Required | Cart DynamoDB table ARN. |
| `destination` | `string` | Required | AWS region for the destination vault. |

## Outputs

- `verification` - Resource ARNs, vault names and remote region for backup checks.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "disaster_recovery" {
  count       = var.lightweight ? 0 : 1
  source      = "../22_disaster_recovery"
  name        = var.name
  cluster     = module.aurora[0].arn
  table       = module.dynamodb.arn
  destination = var.backup_region
}
```
