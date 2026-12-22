resource "aws_cloudwatch_log_group" "ecs" {
  kms_key_id        = aws_kms_key.operations[data.aws_region.current.region].arn
  name              = "/ecs/${var.name}"
  retention_in_days = 365
}

resource "aws_cloudwatch_metric_alarm" "dead" {
  alarm_actions       = [aws_sns_topic.alerts.arn]
  alarm_name          = "${var.name}-failed-events"
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = var.dead }
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  period              = 300
  statistic           = "Maximum"
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching"
}

resource "aws_sns_topic" "alerts" {
  kms_master_key_id = aws_kms_key.operations[data.aws_region.current.region].arn
  name              = "${var.name}-alerts"
}
