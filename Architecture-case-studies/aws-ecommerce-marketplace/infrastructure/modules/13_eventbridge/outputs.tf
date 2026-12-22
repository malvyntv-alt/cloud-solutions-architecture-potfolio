output "rule" {
  description = "EventBridge order rule ARN."
  value       = aws_cloudwatch_event_rule.orders.arn
}

output "arn" {
  description = "Order event bus ARN."
  value       = aws_cloudwatch_event_bus.bus.arn
}
