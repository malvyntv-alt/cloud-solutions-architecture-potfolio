resource "aws_iam_role" "execution" { assume_role_policy = local.trust }

resource "aws_iam_role_policy_attachment" "exec" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "task" {
  for_each           = var.services
  assume_role_policy = local.trust
}

resource "aws_iam_role_policy" "task" {
  for_each = { cart = { actions = ["dynamodb:GetItem", "dynamodb:PutItem"], arn = var.cart }, orders = { actions = ["events:PutEvents"], arn = var.bus }, media = { actions = ["s3:GetObject", "s3:PutObject"], arn = "${var.media}/uploads/*" } }
  role     = aws_iam_role.task[each.key].name
  policy   = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = each.value.actions, Resource = each.value.arn }] })
}

resource "aws_iam_role_policy" "connect" {
  for_each = var.db_access
  role     = aws_iam_role.task[each.key].name
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "rds-db:connect", Resource = each.value }]
  })
}

resource "aws_iam_role_policy" "checkout_cart" {
  role = aws_iam_role.task["orders"].name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["dynamodb:GetItem", "dynamodb:UpdateItem"]
      Resource = var.cart
    }]
  })
}
