output "logs" {
  description = "CloudWatch log group name for ECS tasks."
  value       = aws_cloudwatch_log_group.ecs.name
}

output "alerts" {
  description = "SNS topic ARN for operational subscriptions."
  value       = aws_sns_topic.alerts.arn
}

output "audit" {
  description = "Private audit bucket with delivery policy installed."
  value       = aws_s3_bucket.audit.id
  depends_on  = [aws_s3_bucket_policy.audit, aws_s3_bucket_server_side_encryption_configuration.audit]
}

output "log_key" {
  description = "Regional key for application log groups."
  value       = aws_kms_key.operations[data.aws_region.current.region].arn
}
output "waf_key" {
  description = "Key for CloudFront WAF logging in us-east-1."
  value       = aws_kms_key.operations["us-east-1"].arn
}
