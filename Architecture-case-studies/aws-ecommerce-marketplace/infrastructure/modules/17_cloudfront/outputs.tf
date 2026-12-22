output "host" {
  description = "CloudFront distribution domain name."
  value       = aws_cloudfront_distribution.site.domain_name
}

output "zone" {
  description = "CloudFront hosted zone ID for alias records."
  value       = aws_cloudfront_distribution.site.hosted_zone_id
}
