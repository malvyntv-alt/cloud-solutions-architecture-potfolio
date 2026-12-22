# ROUTE53

Creates an alias to CloudFront when DNS settings are supplied. Null settings skip record creation.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `dns` | `object({ host = string, zone = string, cert = string })` | `null` | Optional DNS settings with host name, Route 53 zone ID and us-east-1 ACM certificate ARN. |
| `host` | `string` | Required | CloudFront distribution domain name. |
| `zone` | `string` | Required | CloudFront hosted zone ID for alias records. |

## Outputs

No exported values.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "route53" {
  source = "../18_route53"
  dns    = var.dns
  host   = module.cloudfront.host
  zone   = module.cloudfront.zone
}
```
