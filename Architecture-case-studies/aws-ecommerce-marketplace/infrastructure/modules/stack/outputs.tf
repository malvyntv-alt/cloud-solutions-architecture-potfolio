output "details" {
  description = "Repository URLs, API endpoint, Cognito settings, distribution host and bucket names."
  value       = { backup = var.lightweight ? null : module.disaster_recovery[0].verification, audit = module.observability.audit, lightweight = var.lightweight, alerts = module.observability.alerts, repositories = module.ecr.urls, api = module.api_gateway.url, client = module.cognito.client, issuer = module.cognito.issuer, site = module.cloudfront.host, buckets = module.s3.names }
}
