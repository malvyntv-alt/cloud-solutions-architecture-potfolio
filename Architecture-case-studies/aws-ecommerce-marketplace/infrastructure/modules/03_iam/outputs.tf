output "execution" {
  description = "ECS task execution role ARN."
  value       = aws_iam_role.execution.arn
}

output "roles" {
  description = "Task role ARNs keyed by service."
  value       = { for k, v in aws_iam_role.task : k => v.arn }
}

output "catalog" {
  description = "Catalog task role name."
  value       = aws_iam_role.task["catalog"].name
}
