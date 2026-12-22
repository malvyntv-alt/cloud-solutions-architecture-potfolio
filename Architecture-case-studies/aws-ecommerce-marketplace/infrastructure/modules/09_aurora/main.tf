resource "aws_db_subnet_group" "db" { subnet_ids = var.subnets }

resource "aws_rds_cluster" "db" {
  cluster_identifier              = var.name
  engine                          = "aurora-postgresql"
  database_name                   = "marketplace"
  master_username                 = "marketadmin"
  manage_master_user_password     = true
  kms_key_id                      = aws_kms_key.storage.arn
  storage_encrypted               = true
  backup_retention_period         = var.production ? 30 : 7
  deletion_protection             = var.production
  copy_tags_to_snapshot           = true
  enabled_cloudwatch_logs_exports = ["postgresql"]
  db_subnet_group_name            = aws_db_subnet_group.db.name
  vpc_security_group_ids          = [var.sg.db]
  final_snapshot_identifier       = "${var.name}-final"
  serverlessv2_scaling_configuration {
    min_capacity = 0.5
    max_capacity = 4
  }
}

resource "aws_rds_cluster_instance" "writer" {
  cluster_identifier         = aws_rds_cluster.db.id
  auto_minor_version_upgrade = true
  instance_class             = "db.serverless"
  engine                     = aws_rds_cluster.db.engine
}

resource "aws_rds_cluster_instance" "reader" {
  count                      = var.production ? 1 : 0
  cluster_identifier         = aws_rds_cluster.db.id
  auto_minor_version_upgrade = true
  instance_class             = "db.serverless"
  engine                     = aws_rds_cluster.db.engine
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
  description             = "${var.name} aurora encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 30
}
resource "aws_kms_alias" "storage" {
  name          = "alias/${var.name}-aurora"
  target_key_id = aws_kms_key.storage.key_id
}
