variable "dns" {
  description = "Optional DNS settings with host name, Route 53 zone ID and us-east-1 ACM certificate ARN."
  type        = object({ host = string, zone = string, cert = string })
  default     = null
  validation {
    condition     = var.dns == null ? true : try(can(regex("^[a-zA-Z0-9-]+([.][a-zA-Z0-9-]+)+$", var.dns.host)) && length(trimspace(var.dns.zone)) > 0 && can(regex("^arn:aws:acm:us-east-1:[0-9]{12}:certificate/[a-fA-F0-9-]+$", var.dns.cert)), false)
    error_message = "Provide a DNS host, zone ID and us-east-1 ACM certificate ARN, or omit dns."
  }
}

variable "host" {
  description = "CloudFront distribution domain name."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.host)) > 0
    error_message = "Provide a nonempty host value."
  }
}

variable "zone" {
  description = "CloudFront hosted zone ID for alias records."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.zone)) > 0
    error_message = "Provide a nonempty zone value."
  }
}
