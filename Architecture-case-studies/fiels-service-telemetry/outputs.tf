output "events_url" {
  description = "HTTPS endpoint for submitting telemetry"
  value       = module.api.events_url
}

output "pool_id" {
  description = "Cognito user pool ID"
  value       = module.cognito.pool_id
}

output "client_id" {
  description = "Cognito app client ID"
  value       = module.cognito.client_id
}

output "table_name" {
  description = "DynamoDB events table name"
  value       = module.database.name
}
