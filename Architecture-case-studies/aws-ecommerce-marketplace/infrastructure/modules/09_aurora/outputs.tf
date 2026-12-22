output "secret" {
  description = "Secrets Manager ARN for Aurora credentials."
  value       = aws_rds_cluster.db.master_user_secret[0].secret_arn
}

output "id" {
  description = "Aurora cluster identifier."
  value       = aws_rds_cluster.db.cluster_identifier
}

output "arn" {
  description = "Aurora cluster ARN."
  value       = aws_rds_cluster.db.arn
}
