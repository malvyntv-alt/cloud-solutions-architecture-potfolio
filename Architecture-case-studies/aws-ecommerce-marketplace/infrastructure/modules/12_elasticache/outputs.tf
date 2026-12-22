output "host" {
  description = "Valkey cache hostname."
  value       = aws_elasticache_serverless_cache.cache.endpoint[0].address
}
