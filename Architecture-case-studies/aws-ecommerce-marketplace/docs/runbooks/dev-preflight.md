# Development deployment review

December 21, 2026. AWS authentication succeeded. No infrastructure was applied.

## Terraform plans

The checks found no matching market-state bucket, initialized dev backend, market-dev ECR repositories or resources tagged Project=market-dev in us-east-1. Those checks cannot rule out every existing resource. DynamoDB advanced backup management returned true in both regions.

Bootstrap used the project's local root. Dev plans used the real AWS provider in an isolated copy without backend.tf. These are empty-state previews. Each dev row represents an alternative configuration. Replan against the real locked S3 backend before deployment.

| Configuration | Add | Change | Destroy | Estimated monthly subtotal |
| --- | ---: | ---: | ---: | ---: |
| Bootstrap, separate from dev | 6 | 0 | 0 | State usage excluded |
| Lightweight dev, no tasks | 132 | 0 | 0 | $61.93 |
| Full dev, no tasks | 148 | 0 | 0 | $118.73 |
| Full dev, six example images and four example secrets | 164 | 0 | 0 | $174.39 |

## Cost assumptions

USD for 730 hours in us-east-1 at minimum database and cache capacity. Rates reflect December 2026. Recheck WAF pricing after January 2027. Totals use unrounded values. The operational key adds $1 per month in us-east-1 before requests and rotation charges. Deploying in another region adds a separate WAF key in us-east-1.

| Component | Calculation | Monthly USD |
| --- | --- | ---: |
| [NAT and public IPv4](https://aws.amazon.com/vpc/pricing/) | 730 x (0.045 + 0.005) | 36.50 |
| [Internal ALB](https://aws.amazon.com/elasticloadbalancing/pricing/) | 730 x 0.0225 | 16.43 |
| [WAF](https://aws.amazon.com/waf/pricing/) | One ACL and two rule entries | 7.00 |
| [KMS](https://aws.amazon.com/kms/pricing/) | Cart and operational keys plus a database key in full mode | 1.00 each |
| [Aurora](https://aws.amazon.com/rds/aurora/pricing/) | 0.5 ACU x 730 x 0.12 | 43.80 |
| [RDS Proxy](https://aws.amazon.com/rds/proxy/pricing/) | 0.5 ACU x 730 x 0.015 | 5.48 |
| [Valkey](https://aws.amazon.com/elasticache/pricing/) | 0.1 GB x 730 x 0.084 | 6.13 |
| [Secrets Manager](https://aws.amazon.com/secrets-manager/pricing/) | One managed database secret plus four application secrets for six services | 0.40 each |
| [Fargate](https://aws.amazon.com/fargate/pricing/) | Six Linux x86 tasks x 730 hours x 3600 seconds x (0.25 x 0.000011244 + 0.5 x 0.000001235) | 54.06 |

These estimates exclude storage, monitoring, API requests, load balancer capacity units, data processing and transfer, backups, higher database capacity, credits and taxes. Running Aurora at the configured maximum of 4 ACUs for a month would add about $345 in Aurora and proxy charges over the minimum model.

## Before deployment

1. Confirm the AWS account, spending window, alerts and teardown owner. Lightweight dev supports Cart and Media only. Use full dev for checkout.
2. Review the [54 remaining security findings](checkov.md), especially log and vault encryption, public access controls and preflight handling. Keep test data synthetic.
3. Bootstrap state and initialize the S3 backend using the [root instructions](../../README.md#start-in-dev). Inspect a fresh plan with state locking enabled.
4. Start full dev without application tags. Establish private migration access, create database users, run the four migrations and publish immutable images using the [backend guide](../../microservices/README.md). Replace every sample ARN and image tag before planning the service rollout.
5. Verify authentication, checkout, uploads, event delivery and restoration in AWS. Track retained snapshots, objects, images and recovery points after teardown. Stopping ECS alone leaves network and database costs running.
