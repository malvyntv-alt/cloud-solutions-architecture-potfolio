variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "domain" {
  description = "Regional S3 domain for the frontend origin."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.domain)) > 0
    error_message = "Provide a nonempty domain value."
  }
}

variable "bucket" {
  description = "S3 bucket name."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.bucket)) > 0
    error_message = "Provide a nonempty bucket value."
  }
}

variable "arn" {
  description = "S3 bucket ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.arn)) > 0
    error_message = "Provide a nonempty arn value."
  }
}

variable "waf" {
  description = "CloudFront web ACL ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.waf)) > 0
    error_message = "Provide a nonempty waf value."
  }
}

variable "dns" {
  description = "Optional DNS settings with host name, Route 53 zone ID and us-east-1 ACM certificate ARN."
  type        = object({ host = string, zone = string, cert = string })
  default     = null
  validation {
    condition     = var.dns == null ? true : try(can(regex("^[a-zA-Z0-9-]+([.][a-zA-Z0-9-]+)+$", var.dns.host)) && length(trimspace(var.dns.zone)) > 0 && can(regex("^arn:aws:acm:us-east-1:[0-9]{12}:certificate/[a-fA-F0-9-]+$", var.dns.cert)), false)
    error_message = "Provide a DNS host, zone ID and us-east-1 ACM certificate ARN, or omit dns."
  }
}
