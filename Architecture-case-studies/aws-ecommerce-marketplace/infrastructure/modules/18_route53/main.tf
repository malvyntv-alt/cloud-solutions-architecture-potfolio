resource "aws_route53_record" "site" {
  count   = var.dns == null ? 0 : 1
  zone_id = var.dns.zone
  name    = var.dns.host
  type    = "A"
  alias {
    name                   = var.host
    zone_id                = var.zone
    evaluate_target_health = false
  }
}
