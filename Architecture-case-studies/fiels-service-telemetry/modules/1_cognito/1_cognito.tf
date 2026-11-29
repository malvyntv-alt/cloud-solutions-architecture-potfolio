resource "aws_cognito_user_pool" "demo" {
  name = var.name
  admin_create_user_config {
    allow_admin_create_user_only = true
  }
}

resource "aws_cognito_user_pool_client" "demo" {
  name                = var.name
  user_pool_id        = aws_cognito_user_pool.demo.id
  explicit_auth_flows = ["ALLOW_USER_PASSWORD_AUTH", "ALLOW_REFRESH_TOKEN_AUTH"]
}
