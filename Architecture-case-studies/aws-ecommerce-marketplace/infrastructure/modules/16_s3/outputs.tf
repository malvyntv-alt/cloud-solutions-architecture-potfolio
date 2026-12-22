output "names" {
  description = "Bucket names keyed by site and media."
  value       = { for k, v in aws_s3_bucket.bucket : k => v.id }
}

output "arns" {
  description = "Bucket ARNs keyed by site and media."
  value       = { for k, v in aws_s3_bucket.bucket : k => v.arn }
}

output "domain" {
  description = "Regional S3 domain for the frontend origin."
  value       = aws_s3_bucket.bucket["site"].bucket_regional_domain_name
}
