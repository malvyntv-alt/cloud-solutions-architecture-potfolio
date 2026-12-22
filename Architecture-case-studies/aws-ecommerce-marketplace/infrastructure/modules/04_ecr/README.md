# ECR

Creates one repository per service with immutable tags and image scanning on push.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `services` | `set(string)` | Required | Service names used as resource keys. |

## Outputs

- `urls` - ECR repository URLs keyed by service.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "ecr" {
  source   = "../04_ecr"
  name     = var.name
  services = local.services
}
```
