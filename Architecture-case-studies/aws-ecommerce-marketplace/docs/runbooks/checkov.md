# Checkov review

The local Terraform scan with Checkov 3.4.15 passed 397 checks and failed 54. There were no skipped checks or parsing errors. Each row groups failures by rule. Counts include repeated evaluations across modules.

Run `checkov -d infrastructure --framework terraform --skip-download --compact --quiet` from the repository root to reproduce the scan. The security workflow will report failures until the findings are resolved.

## Triage

The remediation scan covers 165 resources. Checkov could not resolve the dynamic AWS region for one operational key. Terraform's provider-backed dev plan selects one us-east-1 key. The simulated us-west-2 test requires two regional keys to cover WAF separately. Neither test establishes live delivery.

- Verify S3 access controls, versioning, lifecycle, flow logs, security group attachments and backup selections against deployed resources. The scanner reports some controls implemented across separate resources and modules.
- OPTIONS is intentionally unauthenticated for CORS. An ALB rule returns 204 before service routing. Test this through the real API. The order Lambda uses the source queue's redrive policy. Failed asynchronous media events have their own queue.
- Review remaining items before release, especially backup key ownership, Lambda signing and monitoring, CloudFront logging, cross-region data coverage and access logs. Production-only deletion protection and Container Insights are conditional. No scan findings have been suppressed.

| Rule | Count | Check | Resources |
| --- | ---: | --- | --- |
| CKV2_AWS_11 | 1 | Ensure VPC flow logging is enabled in all VPCs | aws_vpc.v |
| CKV2_AWS_27 | 1 | Ensure Postgres RDS as aws_rds_cluster has Query Logging enabled | aws_rds_cluster.db |
| CKV2_AWS_47 | 1 | Ensure AWS CloudFront attached WAFv2 WebACL is configured with AMR for Log4j Vulnerability | aws_cloudfront_distribution.site |
| CKV2_AWS_5 | 6 | Ensure that Security Groups are attached to another resource | aws_security_group.sg["alb"], aws_security_group.sg["app"], aws_security_group.sg["cache"], aws_security_group.sg["db"], aws_security_group.sg["link"], aws_security_group.sg["proxy"] |
| CKV2_AWS_6 | 1 | Ensure that S3 bucket has a Public Access block | aws_s3_bucket.bucket["media"] |
| CKV2_AWS_61 | 2 | Ensure that an S3 bucket has a lifecycle configuration | aws_s3_bucket.bucket["media"], aws_s3_bucket.bucket["site"] |
| CKV2_AWS_62 | 4 | Ensure S3 buckets should have event notifications enabled | aws_s3_bucket.audit, aws_s3_bucket.bucket["media"], aws_s3_bucket.bucket["site"], aws_s3_bucket.state |
| CKV2_AWS_8 | 1 | Ensure that RDS clusters has backup plan of AWS Backup | aws_rds_cluster.db |
| CKV_AWS_115 | 2 | Ensure that AWS Lambda function is configured for function-level concurrent execution limit | aws_lambda_function.media, aws_lambda_function.worker |
| CKV_AWS_116 | 1 | Ensure that AWS Lambda function is configured for a Dead Letter Queue(DLQ) | aws_lambda_function.worker |
| CKV_AWS_117 | 2 | Ensure that AWS Lambda function is configured inside a VPC | aws_lambda_function.media, aws_lambda_function.worker |
| CKV_AWS_118 | 2 | Ensure that enhanced monitoring is enabled for Amazon RDS instances | aws_rds_cluster_instance.reader[0], aws_rds_cluster_instance.writer |
| CKV_AWS_139 | 1 | Ensure that RDS clusters have deletion protection enabled | aws_rds_cluster.db |
| CKV_AWS_144 | 4 | Ensure that S3 bucket has cross-region replication enabled | aws_s3_bucket.audit, aws_s3_bucket.bucket["media"], aws_s3_bucket.bucket["site"], aws_s3_bucket.state |
| CKV_AWS_145 | 3 | Ensure that S3 buckets are encrypted with KMS by default | aws_s3_bucket.audit, aws_s3_bucket.bucket["media"], aws_s3_bucket.bucket["site"] |
| CKV_AWS_150 | 1 | Ensure that Load Balancer has deletion protection enabled | aws_lb.lb |
| CKV_AWS_162 | 1 | Ensure RDS cluster has IAM authentication enabled | aws_rds_cluster.db |
| CKV_AWS_166 | 2 | Ensure Backup Vault is encrypted at rest using KMS CMK | aws_backup_vault.local, aws_backup_vault.remote |
| CKV_AWS_18 | 4 | Ensure the S3 bucket has access logging enabled | aws_s3_bucket.audit, aws_s3_bucket.bucket["media"], aws_s3_bucket.bucket["site"], aws_s3_bucket.state |
| CKV_AWS_21 | 1 | Ensure all data stored in the S3 bucket have versioning enabled | aws_s3_bucket.bucket["media"] |
| CKV_AWS_259 | 1 | Ensure CloudFront response header policy enforces Strict Transport Security | aws_cloudfront_response_headers_policy.site |
| CKV_AWS_272 | 2 | Ensure AWS Lambda function is configured to validate code-signing | aws_lambda_function.media, aws_lambda_function.worker |
| CKV_AWS_309 | 1 | Ensure API GatewayV2 routes specify an authorization type | aws_apigatewayv2_route.preflight |
| CKV_AWS_310 | 1 | Ensure CloudFront distributions should have origin failover configured | aws_cloudfront_distribution.site |
| CKV_AWS_353 | 2 | Ensure that RDS instances have performance insights enabled | aws_rds_cluster_instance.reader[0], aws_rds_cluster_instance.writer |
| CKV_AWS_374 | 1 | Ensure AWS CloudFront web distribution has geo restriction enabled | aws_cloudfront_distribution.site |
| CKV_AWS_394 | 1 | Ensure aws_availability_zones data source pins zone identity so its result set does not silently expand when AWS adds an Availability Zone | aws_availability_zones.az |
| CKV_AWS_50 | 2 | X-Ray tracing is enabled for Lambda | aws_lambda_function.media, aws_lambda_function.worker |
| CKV_AWS_65 | 1 | Ensure container insights are enabled on ECS cluster | aws_ecs_cluster.cluster |
| CKV_AWS_86 | 1 | Ensure CloudFront distribution has Access Logging enabled | aws_cloudfront_distribution.site |
