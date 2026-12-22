# S3

Creates private versioned site and media buckets with public access blocked.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |

## Outputs

- `names` - Bucket names keyed by site and media.
- `arns` - Bucket ARNs keyed by site and media.
- `domain` - Regional S3 domain for the frontend origin.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "s3" {
  source = "../16_s3"
  name   = var.name

}
```
