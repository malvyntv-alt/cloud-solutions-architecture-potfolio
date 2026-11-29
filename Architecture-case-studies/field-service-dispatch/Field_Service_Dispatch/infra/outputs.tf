output "cluster" {
  value = module.eks.cluster_name
}

output "vpc_id" {
  value = module.network.vpc_id
}

output "repository" {
  value = module.ecr.repository_url
}

output "db_host" {
  value = module.rds.host
}

output "db_admin_secret_arn" {
  value     = module.rds.admin_secret_arn
  sensitive = true
}
