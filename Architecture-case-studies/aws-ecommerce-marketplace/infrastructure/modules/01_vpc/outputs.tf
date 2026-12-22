output "id" {
  description = "VPC ID."
  value       = aws_vpc.v.id
}

output "private" {
  description = "Private subnet IDs."
  value       = slice(aws_subnet.s[*].id, 2, 4)
}
