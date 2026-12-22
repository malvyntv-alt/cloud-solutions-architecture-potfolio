# STACK

Combines the 23 marketplace modules. Use the environment roots to configure the provider, state and deployment inputs.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `image_tags` | `map(string)` | `{}` | Immutable ECR image tags keyed by service. Omit a service to leave it undeployed. Catalog, Orders, Sellers and Payments require a full environment and their own entries in db_secrets. |
| `dns` | `object({ host = string, zone = string, cert = string })` | `null` | Optional DNS settings with host name, Route 53 zone ID and us-east-1 ACM certificate ARN. |
| `model_arn` | `string` | `null` | Optional Bedrock model ARN for catalog inference. |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `backup_region` | `string` | Required | AWS region for backup copies. |
| `production` | `bool` | `false` | Enable production redundancy and applicable deletion safeguards. |
| `lightweight` | `bool` | `false` | Omit the relational database, cache and backup plan. |
| `db_secrets` | `map(string)` | `{}` | Secret ARNs keyed by service. Database usernames must match service names. |
| `internal_tls` | `object({ cert = string, host = string })` | null | Regional ACM listener certificate and matching DNS name. Services must speak HTTPS on 8080. |
| `trail` | `bool` | false | Enable an account-wide multi-region CloudTrail trail. |
| `simulate_payments` | `bool` | `false` | Allow test payment decisions in dev. |

## Outputs

- `details` - Repository URLs, API endpoint, Cognito settings, distribution host and bucket names.

## Usage

From [the dev environment](../../environments/dev/main.tf) with its existing variables and dependencies.

```hcl
module "market" {
  simulate_payments = var.simulate_payments
  trail             = var.trail
  internal_tls      = var.internal_tls
  db_secrets        = var.db_secrets
  lightweight       = var.lightweight
  source            = "../../modules/stack"
  name              = var.name
  backup_region     = var.backup_region
  image_tags        = var.image_tags
  dns               = var.dns
  model_arn         = var.model_arn
}
```
