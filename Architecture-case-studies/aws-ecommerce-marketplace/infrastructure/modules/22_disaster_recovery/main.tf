resource "aws_backup_vault" "local" { name = var.name }

resource "aws_backup_vault" "remote" {
  name   = "${var.name}-copy"
  region = var.destination
}

resource "aws_backup_plan" "daily" {
  name = var.name
  rule {
    rule_name         = "daily"
    target_vault_name = aws_backup_vault.local.name
    schedule          = "cron(0 5 * * ? *)"
    lifecycle { delete_after = 14 }
    copy_action {
      destination_vault_arn = aws_backup_vault.remote.arn
      lifecycle { delete_after = 30 }
    }
  }
}

resource "aws_iam_role" "backup" {
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Principal = { Service = "backup.amazonaws.com" }, Action = "sts:AssumeRole" }] })
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_backup_selection" "data" {
  name         = var.name
  plan_id      = aws_backup_plan.daily.id
  iam_role_arn = aws_iam_role.backup.arn
  resources    = [var.cluster, var.table]
  depends_on   = [aws_iam_role_policy_attachment.backup]
}
