# BEDROCK

Grants the catalog task permission to invoke the selected Bedrock model. A null model disables the policy.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `model` | `string` | `null` | Optional Bedrock model ARN for catalog inference. |
| `role` | `string` | Required | Catalog task role name. |

## Outputs

No exported values.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "bedrock" {
  source = "../23_bedrock"
  model  = var.model_arn
  role   = module.iam.catalog
}
```
