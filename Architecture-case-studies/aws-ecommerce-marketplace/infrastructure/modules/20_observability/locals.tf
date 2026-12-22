locals {
  regional_groups = [
    "/ecs/${var.name}", "/aws/apigateway/${var.name}",
    "/aws/lambda/${var.name}", "/aws/lambda/${var.name}-media",
    "/aws/cloudtrail/${var.name}"
  ]
  account   = data.aws_caller_identity.current.account_id
  prefix    = "AWSLogs/${local.account}"
  trail_arn = "arn:aws:cloudtrail:${data.aws_region.current.region}:${local.account}:trail/${var.name}"
  delivery = {
    StringEquals = { "aws:SourceAccount" = local.account }
    ArnLike      = { "aws:SourceArn" = "arn:aws:logs:${data.aws_region.current.region}:${local.account}:*" }
  }
}
