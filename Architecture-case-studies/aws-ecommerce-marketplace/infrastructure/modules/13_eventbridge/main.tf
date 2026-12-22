resource "aws_cloudwatch_event_bus" "bus" { name = var.name }

resource "aws_cloudwatch_event_rule" "orders" {
  event_bus_name = aws_cloudwatch_event_bus.bus.name
  name           = "orders"
  event_pattern  = jsonencode({ source = ["marketplace.orders"] })
}
