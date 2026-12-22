# MEDIA PROCESSING

Writes upload metadata to metadata/ for new objects under uploads/. The separate prefixes prevent recursive triggers.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `bucket` | `string` | Required | S3 bucket name. |
| `arn` | `string` | Required | S3 bucket ARN. |
| `log_key` | `string` | Required | KMS key ARN in the log group region. |
| `alerts` | `string` | Required | SNS topic ARN for failed media events. |

## Outputs

No exported values.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "media_processing" {
  alerts  = module.observability.alerts
  log_key = module.observability.log_key
  source  = "../21_media_processing"
  name    = var.name
  bucket  = module.s3.names.media
  arn     = module.s3.arns.media
}
```
