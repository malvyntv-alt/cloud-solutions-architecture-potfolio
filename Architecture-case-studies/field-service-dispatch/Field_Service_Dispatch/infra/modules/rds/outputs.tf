output "host" {
  value = aws_db_instance.lab.address
}

output "admin_secret_arn" {
  value     = aws_db_instance.lab.master_user_secret[0].secret_arn
  sensitive = true
}
