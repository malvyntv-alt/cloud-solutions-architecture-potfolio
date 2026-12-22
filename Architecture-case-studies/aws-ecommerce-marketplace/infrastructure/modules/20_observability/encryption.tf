# Standard AWS partition. WAF always writes its CloudFront logs in us-east-1.
resource "aws_kms_key" "operations" {
  for_each                = toset([data.aws_region.current.region, "us-east-1"])
  region                  = each.key
  description             = "${var.name} operational logs and alerts"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      {
        Sid       = "DelegateAccountAdministration"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${local.account}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "EncryptMarketplaceLogGroups"
        Effect    = "Allow"
        Principal = { Service = "logs.${each.key}.amazonaws.com" }
        Action    = ["kms:Encrypt", "kms:Decrypt", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:DescribeKey"]
        Resource  = "*"
        Condition = { ArnEquals = { "kms:EncryptionContext:aws:logs:arn" = [
          for group in concat(
            each.key == data.aws_region.current.region ? local.regional_groups : [],
            each.key == "us-east-1" ? ["aws-waf-logs-${var.name}"] : []
          ) : "arn:aws:logs:${each.key}:${local.account}:log-group:${group}"
        ] } }
      }
      ], each.key == data.aws_region.current.region ? [{
        Sid       = "PublishEncryptedAlarms"
        Effect    = "Allow"
        Principal = { Service = "cloudwatch.amazonaws.com" }
        Action    = ["kms:GenerateDataKey*", "kms:Decrypt"]
        Resource  = "*"
        Condition = { StringEquals = { "aws:SourceAccount" = local.account } }
    }] : [])
  })
}
