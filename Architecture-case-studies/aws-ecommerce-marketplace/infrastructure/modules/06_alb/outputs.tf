output "listener" {
  description = "Internal ALB listener ARN."
  value       = aws_lb_listener.http.arn
}

output "targets" {
  description = "ALB target group ARNs keyed by service."
  value       = { for k, v in aws_lb_target_group.tg : k => v.arn }
}
