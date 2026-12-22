resource "aws_elasticache_serverless_cache" "cache" {
  name               = var.name
  engine             = "valkey"
  subnet_ids         = var.subnets
  security_group_ids = [var.sg.cache]
}
