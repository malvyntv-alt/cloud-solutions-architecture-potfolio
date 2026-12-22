resource "aws_security_group" "sg" {
  for_each    = toset(["link", "alb", "app", "proxy", "db", "cache"])
  name_prefix = each.key
  description = "Marketplace ${each.key} network boundary"
  vpc_id      = var.vpc
}

resource "aws_vpc_security_group_ingress_rule" "allow" {
  for_each                     = local.paths
  description                  = "TCP from ${each.value.source} to ${each.value.target}"
  security_group_id            = aws_security_group.sg[each.value.target].id
  referenced_security_group_id = aws_security_group.sg[each.value.source].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
}

resource "aws_vpc_security_group_egress_rule" "path" {
  for_each                     = local.paths
  description                  = "TCP from ${each.value.source} to ${each.value.target}"
  security_group_id            = aws_security_group.sg[each.value.source].id
  referenced_security_group_id = aws_security_group.sg[each.value.target].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
}
resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.sg["app"].id
  description       = "HTTPS for AWS APIs and external service calls"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}
