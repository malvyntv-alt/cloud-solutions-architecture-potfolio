# SECURITY GROUPS

Limits inbound traffic to the API link, load balancer, tasks, proxy, database and cache along their expected paths.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `vpc` | `string` | Required | VPC ID for the network resources. |
| `tls` | `bool` | false | Use the HTTPS listener port. |

## Outputs

- `ids` - Security group IDs keyed by tier.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "security_groups" {
  tls    = var.internal_tls != null
  source = "../02_security_groups"
  vpc    = module.vpc.id
}
```
