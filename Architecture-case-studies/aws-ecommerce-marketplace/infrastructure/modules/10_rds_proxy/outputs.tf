output "endpoint" {
  description = "RDS Proxy endpoint."
  value       = aws_db_proxy.proxy.endpoint
}

output "connect_prefix" {
  description = "IAM database connection ARN prefix for this proxy."
  value       = replace(replace(aws_db_proxy.proxy.arn, ":rds:", ":rds-db:"), ":db-proxy:", ":dbuser:")
}
