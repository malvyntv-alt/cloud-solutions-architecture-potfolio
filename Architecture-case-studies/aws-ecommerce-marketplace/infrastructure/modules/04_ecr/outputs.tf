output "urls" {
  description = "ECR repository URLs keyed by service."
  value       = { for k, v in aws_ecr_repository.repo : k => v.repository_url }
}
