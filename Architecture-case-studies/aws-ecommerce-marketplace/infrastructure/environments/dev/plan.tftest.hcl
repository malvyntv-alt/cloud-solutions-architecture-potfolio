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
run "plan" {
  command = plan
  variables {
    image_tags = { cart = "v1" }
  }
  assert {
    condition     = length(output.marketplace.repositories) == 6
    error_message = "Expected six repositories"
  }
}

run "reject_bad_tag" {
  command = plan
  variables {
    image_tags = { cart = "invalid/tag" }
  }
  expect_failures = [var.image_tags]
}
run "reject_same_region" {
  command = plan
  variables {
    backup_region = "us-east-1"
  }
  expect_failures = [var.backup_region]
}

run "lightweight" {
  command = plan
  variables {
    lightweight = true
    image_tags  = { cart = "v2" }
  }
  assert {
    condition     = output.marketplace.lightweight
    error_message = "The dev root must forward the lightweight setting."
  }
}
run "network" {
  command = plan
  module { source = "../../modules/02_security_groups" }
  variables { vpc = "vpc-test" }
  assert {
    condition     = alltrue([for rule in aws_vpc_security_group_egress_rule.path : rule.ip_protocol == "tcp" && rule.from_port == rule.to_port && rule.cidr_ipv4 == null]) && aws_vpc_security_group_egress_rule.https.from_port == 443 && aws_vpc_security_group_egress_rule.https.to_port == 443
    error_message = "Restrict outbound connections to tier-specific TCP ports and HTTPS."
  }
}

run "service_database" {
  command = plan
  variables {
    db_secrets = { orders = "arn:aws:secretsmanager:us-east-1:123456789012:secret:orders-abcdef" }
    image_tags = { orders = "v1" }
  }
}

run "encrypted_audit" {
  command = plan
  variables {
    trail        = true
    internal_tls = { cert = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012", host = "internal.example.com" }
  }
}
run "tls_network" {
  command = plan
  module { source = "../../modules/02_security_groups" }
  variables {
    vpc = "vpc-test"
    tls = true
  }
  assert {
    condition     = aws_vpc_security_group_ingress_rule.allow["alb"].from_port == 443 && aws_vpc_security_group_egress_rule.path["alb"].to_port == 443
    error_message = "The VPC link must connect to the ALB on port 443."
  }
}

run "catalog" {
  command = plan
  variables {
    image_tags = { catalog = "v1" }
    db_secrets = { catalog = "arn:aws:secretsmanager:us-east-1:123456789012:secret:catalog-abcdef" }
  }
}

run "all_services" {
  command = plan
  variables {
    image_tags        = { catalog = "v1", cart = "v1", orders = "v1", payments = "v1", sellers = "v1", media = "v1" }
    db_secrets        = { for service in ["catalog", "orders", "payments", "sellers"] : service => "arn:aws:secretsmanager:us-east-1:123456789012:secret:${service}-abcdef" }
    simulate_payments = true
  }
}

run "preflight_stops_at_alb" {
  command = plan
  module { source = "../../modules/06_alb" }
  variables {
    name     = "test-market"
    services = ["cart", "orders"]
    vpc      = "vpc-12345678"
    sg       = { alb = "sg-12345678" }
    subnets  = ["subnet-12345678", "subnet-87654321"]
    audit    = "test-market-logs"
  }
  assert {
    condition     = aws_lb_listener_rule.preflight.action[0].type == "fixed-response" && aws_lb_listener_rule.preflight.action[0].fixed_response[0].status_code == "204" && contains(one(aws_lb_listener_rule.preflight.condition).http_request_method[0].values, "OPTIONS") && alltrue([for rule in aws_lb_listener_rule.service : rule.priority > aws_lb_listener_rule.preflight.priority])
    error_message = "Only a higher-priority fixed OPTIONS response should handle preflight."
  }
}

run "regional_log_keys" {
  command = plan
  module { source = "../../modules/20_observability" }
  override_data {
    target = data.aws_region.current
    values = { region = "us-west-2" }
  }
  variables {
    name  = "test-market"
    vpc   = "vpc-12345678"
    dead  = "test-dead"
    trail = true
  }
  assert {
    condition     = length(aws_kms_key.operations) == 2 && alltrue([for key in aws_kms_key.operations : key.enable_key_rotation]) && length(aws_cloudwatch_log_group.trail) == 1
    error_message = "DR requires local and us-east-1 keys, and a log group when the trail is enabled."
  }
}

run "failed_media" {
  command = plan
  module { source = "../../modules/21_media_processing" }
  variables {
    name    = "test-market"
    bucket  = "test-media"
    arn     = "arn:aws:s3:::test-media"
    log_key = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
    alerts  = "arn:aws:sns:us-east-1:123456789012:test-alerts"
  }
  assert {
    condition     = length(aws_lambda_function.media.dead_letter_config) == 1 && aws_sqs_queue.failed.sqs_managed_sse_enabled && aws_sqs_queue.failed.message_retention_seconds == 1209600 && contains(aws_cloudwatch_metric_alarm.failed.alarm_actions, var.alerts)
    error_message = "Media failures must be retained in an encrypted queue and trigger an alert."
  }
}
