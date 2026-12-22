# LAMBDA

Packages worker.py and consumes SQS batches. The sample handler logs event IDs and acknowledges messages.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `name` | `string` | Required | Environment prefix shared by marketplace resources. |
| `queue` | `string` | Required | Source SQS queue ARN. |
| `log_key` | `string` | Required | KMS key ARN in the log group region. |

## Outputs

No exported values.

## Usage

From [the shared stack](../stack/main.tf) with its existing variables and dependencies.

```hcl
module "lambda" {
  log_key = module.observability.log_key
  source  = "../15_lambda"
  name    = var.name
  queue   = module.sqs.arn
}
```
