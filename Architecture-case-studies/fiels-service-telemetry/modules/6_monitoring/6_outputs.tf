output "dead_letter_alarm_name" {
  description = "CloudWatch dead-letter alarm name"
  value       = aws_cloudwatch_metric_alarm.dead.alarm_name
}
