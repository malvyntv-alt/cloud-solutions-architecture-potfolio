# CLOUDFRONT

Serves index.html through CloudFront with signed S3 origin requests. A custom domain requires an ACM certificate.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `domain` | `string` | Required | Regional S3 domain for the frontend origin. |
| `bucket` | `string` | Required | S3 bucket name. |
| `arn` | `string` | Required | S3 bucket ARN. |
| `waf` | `string` | Required | CloudFront web ACL ARN. |
| `dns` | `object({ host = string, zone = string, cert = string })` | `null` | Optional DNS settings with host name, Route 53 zone ID and us-east-1 ACM certificate ARN. |

## Outputs

- `host` - CloudFront distribution domain name.
- `zone` - CloudFront hosted zone ID for alias records.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "cloudfront" {
  source = "../17_cloudfront"
  name   = var.name
  domain = module.s3.domain
  bucket = module.s3.names.site
  arn    = module.s3.arns.site
  waf    = module.waf.arn
  dns    = var.dns
}
```
