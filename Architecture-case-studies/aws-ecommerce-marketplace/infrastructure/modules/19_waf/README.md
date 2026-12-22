# WAF

Applies an IP rate limit to the CloudFront distribution through a global web ACL in us-east-1.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `log_key` | `string` | Required | KMS key ARN in the log group region. |

## Outputs

- `arn` - CloudFront web ACL ARN.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "waf" {
  log_key = module.observability.waf_key
  source  = "../19_waf"
  name    = var.name

}
```
