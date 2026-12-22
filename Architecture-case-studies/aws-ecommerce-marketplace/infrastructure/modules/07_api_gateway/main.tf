resource "aws_apigatewayv2_api" "api" {
  name          = var.name
  protocol_type = "HTTP"
  cors_configuration {
    allow_origins = [var.origin]
    allow_headers = ["authorization", "content-type", "idempotency-key"]
    allow_methods = ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]
  }
}

resource "aws_apigatewayv2_vpc_link" "link" {
  name               = var.name
  subnet_ids         = var.subnets
  security_group_ids = [var.sg.link]
}

resource "aws_apigatewayv2_integration" "lb" {
  api_id             = aws_apigatewayv2_api.api.id
  integration_type   = "HTTP_PROXY"
  integration_method = "ANY"
  dynamic "tls_config" {
    for_each = var.server_name == null ? [] : [var.server_name]
    content { server_name_to_verify = tls_config.value }
  }
  integration_uri = var.listener
  connection_type = "VPC_LINK"
  connection_id   = aws_apigatewayv2_vpc_link.link.id
}

resource "aws_apigatewayv2_authorizer" "jwt" {
  api_id           = aws_apigatewayv2_api.api.id
  name             = var.name
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]
  jwt_configuration {
    audience = [var.client]
    issuer   = var.issuer
  }
}

resource "aws_apigatewayv2_route" "route" {
  api_id             = aws_apigatewayv2_api.api.id
  route_key          = "$default"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.jwt.id
  target             = "integrations/${aws_apigatewayv2_integration.lb.id}"
}

resource "aws_apigatewayv2_stage" "live" {
  api_id      = aws_apigatewayv2_api.api.id
  name        = "$default"
  auto_deploy = true
  default_route_settings {
    throttling_burst_limit = 100
    throttling_rate_limit  = 50
  }
  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api.arn
    format          = jsonencode({ requestId = "$context.requestId", status = "$context.status", latency = "$context.responseLatency", method = "$context.httpMethod" })
  }
}

resource "aws_cloudwatch_log_group" "api" {
  kms_key_id        = var.log_key
  name              = "/aws/apigateway/${var.name}"
  retention_in_days = 365
}
resource "aws_apigatewayv2_route" "preflight" {
  api_id             = aws_apigatewayv2_api.api.id
  authorization_type = "NONE"
  route_key          = "OPTIONS /{proxy+}"
  target             = "integrations/${aws_apigatewayv2_integration.lb.id}"
}
