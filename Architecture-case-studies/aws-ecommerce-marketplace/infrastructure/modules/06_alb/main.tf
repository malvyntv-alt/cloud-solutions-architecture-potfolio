resource "aws_lb" "lb" {
  access_logs {
    enabled = true
    bucket  = var.audit
    prefix  = "alb"
  }
  name                       = var.name
  internal                   = true
  enable_deletion_protection = var.production
  drop_invalid_header_fields = true
  subnets                    = var.subnets
  security_groups            = [var.sg.alb]
}

resource "aws_lb_target_group" "tg" {
  for_each    = var.services
  port        = 8080
  protocol    = var.certificate == null ? "HTTP" : "HTTPS"
  target_type = "ip"
  vpc_id      = var.vpc
  health_check {
    path     = "/health"
    protocol = var.certificate == null ? "HTTP" : "HTTPS"
  }
  lifecycle { create_before_destroy = true }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.lb.arn
  port              = var.certificate == null ? 80 : 443
  protocol          = var.certificate == null ? "HTTP" : "HTTPS"
  certificate_arn   = var.certificate
  ssl_policy        = var.certificate == null ? null : "ELBSecurityPolicy-TLS13-1-2-2021-06"
  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      status_code  = "404"
    }
  }
}

resource "aws_lb_listener_rule" "service" {
  for_each     = var.services
  listener_arn = aws_lb_listener.http.arn
  priority     = index(sort(tolist(var.services)), each.key) + 10
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg[each.key].arn
  }
  condition {
    path_pattern { values = ["/${each.key}", "/${each.key}/*"] }
  }
}

# API Gateway handles CORS. Terminate any forwarded OPTIONS before service routing.
resource "aws_lb_listener_rule" "preflight" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 1
  condition {
    http_request_method { values = ["OPTIONS"] }
  }
  action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      status_code  = "204"
    }
  }
}
