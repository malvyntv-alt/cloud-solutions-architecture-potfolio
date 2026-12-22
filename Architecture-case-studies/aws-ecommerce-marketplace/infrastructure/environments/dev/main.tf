module "market" {
  simulate_payments = var.simulate_payments
  trail             = var.trail
  internal_tls      = var.internal_tls
  db_secrets        = var.db_secrets
  lightweight       = var.lightweight
  source            = "../../modules/stack"
  name              = var.name
  backup_region     = var.backup_region
  image_tags        = var.image_tags
  dns               = var.dns
  model_arn         = var.model_arn
}
