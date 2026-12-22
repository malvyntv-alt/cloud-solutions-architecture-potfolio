# Security review and delivery

## Before a first plan

Use a sandbox account. Review the [scanner findings](checkov.md) and inspect the live plan before provisioning. Budget for NAT, load balancing, WAF, KMS keys, storage, logs and traffic even with lightweight enabled.

For a new dev environment set `lightweight = true` in terraform.tfvars or use the [example](../../infrastructure/environments/dev/dev.tfvars.example). This omits Aurora, RDS Proxy, Valkey and AWS Backup. DynamoDB point-in-time recovery stays enabled. Only deploy applications that tolerate missing DB_HOST and CACHE_HOST. Enabling this option on a full deployment proposes deletion of its data services.

For an existing stack review all proposed replacements. ECR encryption, Aurora keys and security groups may require migration. Preserve old data and keys until a restore succeeds. Inspect existing security groups for legacy outbound rules after changes. Keep KMS keys active for the life of all retained snapshots and backups, including copies. A scheduled key deletion can make retained data unrecoverable. Review default security group attachments before adopting the new deny-all rules.

## Review by module

| Modules | Controls and remaining actions |
| --- | --- |
| 01 VPC, 02 security groups | S3 and DynamoDB gateway endpoints, per-tier TCP paths and production NAT per zone. Task HTTPS egress is still open to any destination. Check flow log delivery and test paths in both zones. |
| 03 IAM, 04 ECR, 05 ECS | Task roles, restricted upload prefix, immutable KMS-encrypted images and two production tasks per service. Verify image findings, autoscaling and task isolation. |
| 06 ALB, 07 API Gateway, 08 Cognito | JWT default route, preflight routing, throttling, access logs and optional authenticator MFA. Production requires HTTPS on both internal hops. Dev and DR default to HTTP. Test CORS and token rejection. Require application authorization for each operation. |
| 09 Aurora, 10 proxy | Production reader, deletion protection and longer backups. Test failover, proxy TLS and IAM login. |
| 11 DynamoDB, 12 Valkey | Cart table uses its own rotating KMS key. Test cart writes, restore and cache TLS. Configure cache user access controls before storing sensitive data. |
| 13 EventBridge, 14 SQS, 15 Lambda | Constrained delivery policy, encrypted queue and dead-letter queue. The sample consumer logs IDs. Implement idempotency and failure handling before accepting orders. |
| 16 S3, 17 CloudFront, 18 Route 53, 19 WAF | TLS-only bucket policies, private origin, browser security headers, rate and managed rules. WAF covers the site only. Verify certificate ownership, access logging and API protections. |
| 20 Observability, 21 media | Subscribe responders to the alerts output, confirm delivery and test the queue alarm. Media invocation checks the source account and bucket. Check the encrypted media failure queue, its alarm and the Lambda DeadLetterErrors metric. |
| 22 Backup, 23 Bedrock | Verify backup opt-ins and cross-region restores. Keep inference disabled until the model ARN, permissions and budget have been reviewed. |

Review [transport, audit logging and recovery](recovery.md). Check account-level CloudTrail coverage before deployment. This stack does not create an organization trail. Review log encryption, retention and export independently.

## Database onboarding

Start with an empty db_secrets map. The proxy initially has an Aurora-managed bootstrap secret and tasks have no database grants. From a trusted administrative connection create each application user with only its schema privileges. Use the service name as username. Store each username and password in an existing Secrets Manager secret in the database region, using the service-managed encryption key. Configure and test rotation independently.

```hcl
db_secrets = {
  orders = "arn:aws:secretsmanager:us-east-1:123456789012:secret:orders-abcdef"
}
```

Once configured, the proxy uses only those application secrets. The corresponding task can connect using IAM as its own username. Generate a token for the proxy endpoint at connection time. Never place passwords in Terraform or workflow settings.

## GitHub setup

1. Bootstrap state using the repository README. Create dev, prod and dr GitHub environments. Restrict deployments to main and require independent approval for production. Protect main and review changes to workflows and Terraform.
2. Configure separate AWS OIDC roles for each environment. Restrict the trust audience to `sts.amazonaws.com` and subject to `repo:malvyntv-alt/aws-ecommerce-marketplace:environment:dev` or its exact prod or dr equivalent. Limit the state access to the matching key and lock. Restrict image publication to the environment repositories. Use a permissions boundary on provisioning roles.
3. Set environment variables TF_STATE_BUCKET, TF_STATE_REGION, AWS_ACCOUNT_ID, TF_ROLE_ARN and TF_CONFIG_JSON. The JSON must contain the complete nonsecret variable set, including all currently deployed image tags. For a fresh lightweight dev use `{"lightweight":true,"image_tags":{}}`. For image publication also set MARKET_NAME, MARKET_REGION and ECR_ROLE_ARN.
4. Terraform CI runs without AWS credentials. The security workflow runs Checkov separately and reports failed checks. Require the appropriate checks in branch protection. Manual Snyk runs on main need a SNYK_TOKEN repository secret. Review external scanning permissions before enabling it.
5. Dispatch Terraform delivery with plan first. Inspect the commit, plan, security report, AWS account and current environment variables. For apply enter `apply-dev-<full commit SHA>` using the target environment name. The job generates a fresh plan and refuses deletions or replacements on apply. GitHub approval is before planning. A prior run's plan is not reused.
6. Application CI builds available Dockerfiles. After provisioning ECR, publish a service image from main, add its commit tag to image_tags in TF_CONFIG_JSON, then plan and apply. All six services have Dockerfiles. See the [backend guide](../../microservices/README.md) for migration order, tests and the dev-only payment simulator. CI builds and tests the frontend. Publishing the [storefront](../../frontend/README.md) to S3 is manual.
7. Destruction is available only for dev. Review a local destroy plan and backups before using `destroy-dev-dev-<full commit SHA>`. There is no second prompt. Retained data, snapshots and repositories may prevent teardown.

## Security checks before serving traffic

- Verify [CloudWatch Logs encryption](https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/encrypt-log-data-kms.html) on ECS, API Gateway, the two functions and WAF. An enabled trail also sends logs to its regional group. Keep the operational keys available until all corresponding records expire. The stack creates a separate us-east-1 key for WAF when deployed elsewhere.
- Subscribe responders to the alerts topic. Exercise the order and media alarms separately. Verify receipt after encryption is enabled and check [SNS key permissions](https://docs.aws.amazon.com/sns/latest/dg/sns-key-management.html) if delivery fails.
- For failed media events, inspect the queue named after the stack with suffix -media-failed. It retains messages for 14 days. Repair the cause, validate the recorded bucket and uploads/ key, then replay the original S3 event in a sandbox and verify the metadata object before acknowledging the message. Check Lambda DeadLetterErrors for failed transfers. Orders use the existing SQS redrive policy.
- Test browser [CORS preflight](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-cors.html) from the configured origin. Confirm allowed headers include Idempotency-Key. The ALB stops forwarded OPTIONS with a fixed 204 response. Verify unsigned product requests are rejected and no OPTIONS reach ECS.
- For existing environments, changing a log group's key does not re-encrypt historical logs. Do not delete the old key while retained data depends on it.
