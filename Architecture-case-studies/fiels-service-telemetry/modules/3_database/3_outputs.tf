output "arn" {
  description = "Resource ARN"
  value       = aws_dynamodb_table.events.arn
}

output "name" {
  description = "Resource name prefix"
  value       = aws_dynamodb_table.events.name
}
