output "vpc_id" {
  value = aws_vpc.lab.id
}

output "private_subnet_ids" {
  value      = [for subnet in aws_subnet.private : subnet.id]
  depends_on = [aws_route_table_association.private]
}
