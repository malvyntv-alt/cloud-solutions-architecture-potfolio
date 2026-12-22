module "vpc" {
  redundant = var.production
  source    = "../01_vpc"

}

module "security_groups" {
  tls    = var.internal_tls != null
  source = "../02_security_groups"
  vpc    = module.vpc.id
}

module "ecr" {
  source   = "../04_ecr"
  name     = var.name
  services = local.services
}

module "alb" {
  audit       = module.observability.audit
  certificate = try(var.internal_tls.cert, null)
  production  = var.production
  source      = "../06_alb"
  name        = var.name
  services    = local.services
  vpc         = module.vpc.id
  subnets     = module.vpc.private
  sg          = module.security_groups.ids
}

module "cognito" {
  source = "../08_cognito"
  name   = var.name

}

module "api_gateway" {
  log_key     = module.observability.log_key
  server_name = try(var.internal_tls.host, null)
  origin      = var.dns == null ? "https://${module.cloudfront.host}" : "https://${var.dns.host}"
  source      = "../07_api_gateway"
  name        = var.name
  subnets     = module.vpc.private
  sg          = module.security_groups.ids
  listener    = module.alb.listener
  client      = module.cognito.client
  issuer      = module.cognito.issuer
}

module "aurora" {
  production = var.production
  count      = var.lightweight ? 0 : 1
  source     = "../09_aurora"
  name       = var.name
  subnets    = module.vpc.private
  sg         = module.security_groups.ids
}

module "rds_proxy" {
  db_secrets = var.db_secrets
  depends_on = [module.aurora]
  count      = var.lightweight ? 0 : 1
  source     = "../10_rds_proxy"
  name       = var.name
  subnets    = module.vpc.private
  sg         = module.security_groups.ids
  secret     = module.aurora[0].secret
  cluster    = module.aurora[0].id
}

module "dynamodb" {
  source = "../11_dynamodb"
  name   = var.name

}

module "elasticache" {
  count   = var.lightweight ? 0 : 1
  source  = "../12_elasticache"
  name    = var.name
  subnets = module.vpc.private
  sg      = module.security_groups.ids
}

module "eventbridge" {
  source = "../13_eventbridge"
  name   = var.name

}

module "sqs" {
  source = "../14_sqs"
  name   = var.name
  rule   = module.eventbridge.rule
}

module "observability" {
  vpc    = module.vpc.id
  trail  = var.trail
  source = "../20_observability"
  name   = var.name
  dead   = module.sqs.dead
}

module "lambda" {
  log_key = module.observability.log_key
  source  = "../15_lambda"
  name    = var.name
  queue   = module.sqs.arn
}

module "iam" {
  db_access = var.lightweight ? {} : { for service in keys(var.db_secrets) : service => "${module.rds_proxy[0].connect_prefix}/${service}" }
  source    = "../03_iam"
  services  = local.services
  cart      = module.dynamodb.arn
  bus       = module.eventbridge.arn
  media     = module.s3.arns.media
}

module "bedrock" {
  source = "../23_bedrock"
  model  = var.model_arn
  role   = module.iam.catalog
}

module "ecs" {
  production = var.production
  source     = "../05_ecs"
  name       = var.name
  tags       = var.image_tags
  urls       = module.ecr.urls
  targets    = module.alb.targets
  roles      = module.iam.roles
  execution  = module.iam.execution
  logs       = module.observability.logs
  subnets    = module.vpc.private
  sg         = module.security_groups.ids.app
  env = merge({
    SIMULATE_PAYMENTS = tostring(var.simulate_payments)
    COGNITO_ISSUER    = module.cognito.issuer
    COGNITO_CLIENT_ID = module.cognito.client
    INTERNAL_TLS      = tostring(var.internal_tls != null)
    CART_TABLE        = module.dynamodb.table
    EVENT_BUS         = module.eventbridge.arn
    MEDIA_BUCKET      = module.s3.names.media
    }, var.lightweight ? {} : {
    CACHE_HOST = module.elasticache[0].host
    DB_HOST    = module.rds_proxy[0].endpoint
  })
  depends_on = [module.alb, module.iam]
}

module "s3" {
  source = "../16_s3"
  name   = var.name

}

module "waf" {
  log_key = module.observability.waf_key
  source  = "../19_waf"
  name    = var.name

}

module "cloudfront" {
  source = "../17_cloudfront"
  name   = var.name
  domain = module.s3.domain
  bucket = module.s3.names.site
  arn    = module.s3.arns.site
  waf    = module.waf.arn
  dns    = var.dns
}

module "route53" {
  source = "../18_route53"
  dns    = var.dns
  host   = module.cloudfront.host
  zone   = module.cloudfront.zone
}

module "media_processing" {
  alerts  = module.observability.alerts
  log_key = module.observability.log_key
  source  = "../21_media_processing"
  name    = var.name
  bucket  = module.s3.names.media
  arn     = module.s3.arns.media
}

module "disaster_recovery" {
  count       = var.lightweight ? 0 : 1
  source      = "../22_disaster_recovery"
  name        = var.name
  cluster     = module.aurora[0].arn
  table       = module.dynamodb.arn
  destination = var.backup_region
}
