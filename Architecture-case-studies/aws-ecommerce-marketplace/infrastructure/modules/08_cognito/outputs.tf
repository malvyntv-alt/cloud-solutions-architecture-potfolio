output "client" {
  description = "Cognito app client ID."
  value       = aws_cognito_user_pool_client.client.id
}

output "issuer" {
  description = "Cognito JWT issuer URL."
  value       = "https://${aws_cognito_user_pool.pool.endpoint}"
}
