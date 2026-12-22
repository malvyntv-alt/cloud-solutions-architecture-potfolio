output "arn" {
  description = "CloudFront web ACL ARN."
  value       = aws_wafv2_web_acl.site.arn
}
