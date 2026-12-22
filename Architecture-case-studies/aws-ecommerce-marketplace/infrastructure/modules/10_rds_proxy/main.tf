resource "aws_iam_role" "proxy" {
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Principal = { Service = "rds.amazonaws.com" }, Action = "sts:AssumeRole" }] })
}

resource "aws_iam_role_policy" "read" {
  role   = aws_iam_role.proxy.id
  policy = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "secretsmanager:GetSecretValue", Resource = length(var.db_secrets) == 0 ? [var.secret] : values(var.db_secrets) }] })
}

resource "aws_db_proxy" "proxy" {
  name                   = var.name
  engine_family          = "POSTGRESQL"
  require_tls            = true
  role_arn               = aws_iam_role.proxy.arn
  vpc_subnet_ids         = var.subnets
  vpc_security_group_ids = [var.sg.proxy]
  depends_on             = [aws_iam_role_policy.read]
  dynamic "auth" {
    for_each = length(var.db_secrets) == 0 ? tomap({ bootstrap = var.secret }) : var.db_secrets
    content {
      auth_scheme = "SECRETS"
      secret_arn  = auth.value
      iam_auth    = "REQUIRED"
    }
  }
}

resource "aws_db_proxy_target" "db" {
  db_proxy_name         = aws_db_proxy.proxy.name
  target_group_name     = "default"
  db_cluster_identifier = var.cluster
}
