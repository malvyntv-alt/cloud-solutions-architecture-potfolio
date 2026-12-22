resource "aws_iam_role" "media" {
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = "sts:AssumeRole" }] })
}

resource "aws_iam_role_policy" "media" {
  role   = aws_iam_role.media.id
  policy = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "sqs:SendMessage", Resource = aws_sqs_queue.failed.arn }, { Effect = "Allow", Action = ["logs:CreateLogStream", "logs:PutLogEvents"], Resource = "${aws_cloudwatch_log_group.media.arn}:*" }, { Effect = "Allow", Action = "s3:PutObject", Resource = "${var.arn}/metadata/*" }] })
}

resource "aws_lambda_function" "media" {
  dead_letter_config { target_arn = aws_sqs_queue.failed.arn }
  timeout          = 15
  function_name    = "${var.name}-media"
  role             = aws_iam_role.media.arn
  runtime          = "python3.13"
  handler          = "media.handler"
  filename         = data.archive_file.media.output_path
  source_code_hash = data.archive_file.media.output_base64sha256
  depends_on       = [aws_iam_role_policy.media]
}

resource "aws_lambda_permission" "upload" {
  action         = "lambda:InvokeFunction"
  function_name  = aws_lambda_function.media.function_name
  principal      = "s3.amazonaws.com"
  source_arn     = var.arn
  source_account = data.aws_caller_identity.current.account_id
}

resource "aws_s3_bucket_notification" "upload" {
  bucket     = var.bucket
  depends_on = [aws_lambda_permission.upload]
  lambda_function {
    lambda_function_arn = aws_lambda_function.media.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "uploads/"
  }
}

resource "aws_cloudwatch_log_group" "media" {
  kms_key_id        = var.log_key
  name              = "/aws/lambda/${var.name}-media"
  retention_in_days = 365
}

resource "aws_sqs_queue" "failed" {
  name                      = "${var.name}-media-failed"
  message_retention_seconds = 1209600
  sqs_managed_sse_enabled   = true
}

resource "aws_cloudwatch_metric_alarm" "failed" {
  alarm_name          = "${var.name}-media-failed"
  alarm_actions       = [var.alerts]
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = aws_sqs_queue.failed.name }
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  evaluation_periods  = 1
  period              = 300
  statistic           = "Maximum"
  treat_missing_data  = "notBreaching"
}
