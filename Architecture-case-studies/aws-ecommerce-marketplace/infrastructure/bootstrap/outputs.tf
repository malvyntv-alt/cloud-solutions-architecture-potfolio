output "bucket" {
  description = "Name of the versioned S3 bucket for Terraform state."
  value       = aws_s3_bucket.state.id
}
