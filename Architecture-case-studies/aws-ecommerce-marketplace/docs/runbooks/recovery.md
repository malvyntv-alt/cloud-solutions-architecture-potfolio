# Transport, audit logging and recovery

## Internal TLS

Production requires this setting. The certificate must be issued in the ALB region, cover the specified hostname and chain to an authority trusted by API Gateway. The CloudFront certificate is separate.

```hcl
internal_tls = {
  cert = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"
  host = "internal.example.com"
}
```

The [API Gateway private integration](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-develop-integrations-private.html) uses that hostname for certificate verification. The ALB forwards HTTPS to port 8080 and checks /health over HTTPS. Provide TLS support and a certificate inside each service before enabling this setting. The ALB backend hop provides encryption without application identity verification. Test a canary deployment before switching traffic. Target groups may require replacement, which the current delivery workflow refuses on apply.

## Audit delivery

Read the audit bucket name from terraform output marketplace. Check flow/ after generating network traffic and alb/ after an authenticated API request reaches the ALB. Verify both accepted and rejected network flows. See the [ALB access log delivery requirements](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/enable-access-logging.html). Review S3 delivery policy changes after deployment.

Set trail = true in just one environment per account if management events are not already covered. This creates a multi-region account trail with log file validation under trail/. Confirm logging status and recent delivery in CloudTrail. The default is off to avoid duplicating existing trails. This does not collect S3 object data events.

Restrict access to logs. Avoid secrets in URLs. WAF logging redacts authorization, cookies and query strings. Check the aws-waf-logs- group in us-east-1. Managed CloudWatch groups retain logs for 365 days. The versioned audit bucket has no automated expiry. Decide retention and costs before provisioning. The bucket can prevent teardown while nonempty.

## Recovery rehearsal

1. Use an initialized full environment and AWS CLI credentials with read-only access to its state and backup metadata. After daily backup and copy jobs finish, run `python scripts/verify_backups.py dev` from the repository root. Replace dev with the intended stage. The script requires completed encrypted points created within 48 hours for both source ARNs in both vaults.
2. With separate authorized restore credentials, restore each remote point into new disposable resources in an isolated destination VPC and account context. Use unique identifiers, disable outbound integrations, preserve the source and record recovery point ARNs and start times. Restore an Aurora instance for the restored cluster. Do not redirect live traffic.
3. Use read-only checks against the restored resources. Compare database migrations, row counts, known order totals and cart keys against a timestamped control sample from the backup window. Confirm a test client can read the restored data. Record observed data loss and elapsed recovery time against the agreed objectives.
4. Run `python scripts/verify_backups.py dev --require-restore`. This also checks [restore job metadata](https://docs.aws.amazon.com/aws-backup/latest/APIReference/API_RestoreJobsListMember.html) for a completed job in the last 28 days tied to each resource's retained destination points. A missing validation status is allowed. Metadata alone cannot establish data integrity. Investigate mismatched ARNs, missing copies, expired points or failed validation before declaring success.
5. Record evidence and remove only approved rehearsal resources. Preserve retained copies, encryption keys and audit records. No restore or cleanup is performed by the checker.
