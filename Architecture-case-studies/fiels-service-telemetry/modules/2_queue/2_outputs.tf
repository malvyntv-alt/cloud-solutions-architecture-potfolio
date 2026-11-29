output "arn" {
  description = "Resource ARN"
  value       = aws_sqs_queue.events.arn
}

output "url" {
  description = "Ingestion queue URL"
  value       = aws_sqs_queue.events.url
}

output "dead_letter_name" {
  description = "SQS dead-letter queue name"
  value       = aws_sqs_queue.dead.name
}
