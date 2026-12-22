moved {
  from = aws_eip.nat
  to   = aws_eip.nat[0]
}
moved {
  from = aws_nat_gateway.nat
  to   = aws_nat_gateway.nat[0]
}
