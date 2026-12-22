# COGNITO

Creates an email-based user pool and a public application client and a sellers group for approved merchant accounts.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |

## Outputs

- `client` - Cognito app client ID.
- `issuer` - Cognito JWT issuer URL.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "cognito" {
  source = "../08_cognito"
  name   = var.name

}
```
