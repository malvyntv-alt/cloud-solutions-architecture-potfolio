# VPC

Creates two public and two private subnets in two availability zones. The default shares one NAT gateway. Both private route tables use gateway endpoints for S3 and DynamoDB.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `redundant` | `bool` | `false` | Provision a NAT gateway in each availability zone. |

## Outputs

- `id` - VPC ID.
- `private` - Private subnet IDs.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "vpc" {
  redundant = var.production
  source    = "../01_vpc"

}
```
