resource "aws_sqs_queue" "dead" {
  sqs_managed_sse_enabled   = true
  name                      = "${var.name}-dead"
  message_retention_seconds = 1209600
}

resource "aws_sqs_queue" "events" {
  sqs_managed_sse_enabled    = true
  name                       = var.name
  visibility_timeout_seconds = 90
  redrive_policy             = jsonencode({ deadLetterTargetArn = aws_sqs_queue.dead.arn, maxReceiveCount = 5 })
}

resource "aws_sqs_queue_policy" "allow" {
  queue_url = aws_sqs_queue.events.url
  policy    = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Principal = { Service = "events.amazonaws.com" }, Action = "sqs:SendMessage", Resource = aws_sqs_queue.events.arn, Condition = { ArnEquals = { "aws:SourceArn" = var.rule } } }] })
}

resource "aws_cloudwatch_event_target" "events" {
  event_bus_name = var.name
  rule           = "orders"
  arn            = aws_sqs_queue.events.arn
  depends_on     = [aws_sqs_queue_policy.allow]
}
