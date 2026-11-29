#  Creates the RDS subnet group from the supplied private subnets.
# Defines where RDS can place the database instance.
resource "aws_db_subnet_group" "lab" {
  name       = var.name
  subnet_ids = var.private_subnet_ids
}

# Creates a security group for the database in the dispatch VPC.
# Provides the group that the PostgreSQL ingress rule targets.
resource "aws_security_group" "db" {
  name   = "${var.name}-db"
  vpc_id = var.vpc_id
}

# Allows inbound PostgreSQL traffic on TCP port 5432.
# Limits the source to the EKS cluster security group.
resource "aws_vpc_security_group_ingress_rule" "db" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = var.cluster_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

# Creates a private, Single-AZ PostgreSQL 17 instance with encrypted storage.
# Creates the dispatch database and lets RDS manage the master password.
resource "aws_db_instance" "lab" {
  identifier                  = var.name
  engine                      = "postgres"
  engine_version              = "17"
  instance_class              = "db.t4g.micro"
  allocated_storage           = 20
  storage_type                = "gp3"
  storage_encrypted           = true
  db_name                     = "fielddispatch"
  username                    = "dispatch_admin"
  manage_master_user_password = true
  db_subnet_group_name        = aws_db_subnet_group.lab.name
  vpc_security_group_ids      = [aws_security_group.db.id]
  publicly_accessible         = false
  multi_az                    = false
  backup_retention_period     = 0
  skip_final_snapshot         = true
  delete_automated_backups    = true
  apply_immediately           = true
}
