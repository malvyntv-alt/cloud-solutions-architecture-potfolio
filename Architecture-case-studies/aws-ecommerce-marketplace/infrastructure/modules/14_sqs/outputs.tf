output "arn" {
  description = "Order queue ARN."
  value       = aws_sqs_queue.events.arn
}

output "dead" {
  description = "Dead-letter queue name."
  value       = aws_sqs_queue.dead.name
}
