output "verification" {
  description = "Expected source resources and backup vault locations for read-only verification."
  value = {
    local_vault   = aws_backup_vault.local.name
    remote_vault  = aws_backup_vault.remote.name
    remote_region = var.destination
    resources     = [var.cluster, var.table]
  }
}
