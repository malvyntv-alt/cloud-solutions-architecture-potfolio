moved {
  from = aws_cognito_user_pool.demo
  to   = module.cognito.aws_cognito_user_pool.demo
}

moved {
  from = aws_cognito_user_pool_client.demo
  to   = module.cognito.aws_cognito_user_pool_client.demo
}

moved {
  from = aws_sqs_queue.dead
  to   = module.queue.aws_sqs_queue.dead
}

moved {
  from = aws_sqs_queue.events
  to   = module.queue.aws_sqs_queue.events
}

moved {
  from = aws_dynamodb_table.events
  to   = module.database.aws_dynamodb_table.events
}

moved {
  from = aws_apigatewayv2_api.events
  to   = module.api.aws_apigatewayv2_api.events
}

moved {
  from = aws_apigatewayv2_authorizer.demo
  to   = module.api.aws_apigatewayv2_authorizer.demo
}

moved {
  from = aws_iam_role.gateway
  to   = module.api.aws_iam_role.gateway
}

moved {
  from = aws_iam_role_policy.gateway
  to   = module.api.aws_iam_role_policy.gateway
}

moved {
  from = aws_apigatewayv2_integration.queue
  to   = module.api.aws_apigatewayv2_integration.queue
}

moved {
  from = aws_apigatewayv2_route.events
  to   = module.api.aws_apigatewayv2_route.events
}

moved {
  from = aws_apigatewayv2_stage.default
  to   = module.api.aws_apigatewayv2_stage.default
}

moved {
  from = aws_cloudwatch_log_group.worker
  to   = module.worker.aws_cloudwatch_log_group.worker
}

moved {
  from = aws_iam_role.worker
  to   = module.worker.aws_iam_role.worker
}

moved {
  from = aws_iam_role_policy.worker
  to   = module.worker.aws_iam_role_policy.worker
}

moved {
  from = data.archive_file.worker
  to   = module.worker.data.archive_file.worker
}

moved {
  from = aws_lambda_function.worker
  to   = module.worker.aws_lambda_function.worker
}

moved {
  from = aws_lambda_event_source_mapping.queue
  to   = module.worker.aws_lambda_event_source_mapping.queue
}

moved {
  from = aws_cloudwatch_metric_alarm.dead
  to   = module.monitoring.aws_cloudwatch_metric_alarm.dead
}
