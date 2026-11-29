module "cognito" {
  source = "./modules/1_cognito"
  name   = var.name
}

module "queue" {
  source = "./modules/2_queue"
  name   = var.name
}

module "database" {
  source = "./modules/3_database"
  name   = var.name
}

module "api" {
  source    = "./modules/4_api"
  name      = var.name
  region    = var.region
  pool_id   = module.cognito.pool_id
  client_id = module.cognito.client_id
  queue_url = module.queue.url
  queue_arn = module.queue.arn
}

module "worker" {
  source     = "./modules/5_worker"
  name       = var.name
  queue_arn  = module.queue.arn
  table_arn  = module.database.arn
  table_name = module.database.name
}

module "monitoring" {
  source           = "./modules/6_monitoring"
  name             = var.name
  dead_letter_name = module.queue.dead_letter_name
}
