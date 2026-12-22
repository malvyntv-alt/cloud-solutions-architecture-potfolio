resource "aws_iam_role_policy" "invoke" {
  count  = var.model == null ? 0 : 1
  role   = var.role
  policy = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "bedrock:InvokeModel", Resource = var.model }] })
}
