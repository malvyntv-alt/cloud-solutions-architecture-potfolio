output "arn" {
  description = "Cart table ARN."
  value       = aws_dynamodb_table.cart.arn
}

output "table" {
  description = "Cart table name."
  value       = aws_dynamodb_table.cart.name
}
