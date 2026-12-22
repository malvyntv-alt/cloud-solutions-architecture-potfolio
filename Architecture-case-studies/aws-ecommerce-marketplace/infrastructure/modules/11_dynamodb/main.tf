resource "aws_dynamodb_table" "cart" {
  name         = "${var.name}-cart"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "customer"
  attribute {
    name = "customer"
    type = "S"
  }
  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.storage.arn
  }
  point_in_time_recovery { enabled = true }
}

resource "aws_kms_key" "storage" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DelegateAccountAdministration"
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.account.account_id}:root" }
      Action    = "kms:*"
      Resource  = "*"
    }]
  })
  description             = "${var.name} cart encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 30
}
resource "aws_kms_alias" "storage" {
  name          = "alias/${var.name}-cart"
  target_key_id = aws_kms_key.storage.key_id
}
