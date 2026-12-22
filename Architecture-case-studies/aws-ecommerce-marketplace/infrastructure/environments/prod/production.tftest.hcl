mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b"] }
  }
}
run "production" {
  command = plan
  variables {
    db_secrets   = { orders = "arn:aws:secretsmanager:us-east-1:123456789012:secret:orders-abcdef" }
    internal_tls = { cert = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012", host = "internal.example.com" }
    image_tags   = { orders = "v1" }
  }
  assert {
    condition     = output.marketplace.backup.remote_region != var.region && !output.marketplace.lightweight
    error_message = "Production requires full services and a separate backup region."
  }
}
