output "ids" {
  description = "Security group IDs keyed by tier."
  value       = { for k, v in aws_security_group.sg : k => v.id }
}
