variable "image_tags" {
  description = "Immutable ECR image tags keyed by service. Omit a service to leave it undeployed."
  type        = map(string)
  default     = {}
  nullable    = false
  validation {
    condition     = alltrue([for service, tag in var.image_tags : contains(["cart", "catalog", "media", "orders", "payments", "sellers"], service) && can(regex("^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$", tag))])
    error_message = "Use a configured service and a valid container tag of 1 to 128 characters without a repository prefix."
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

variable "model_arn" {
  description = "Optional Bedrock model ARN for catalog inference."
  type        = string
  default     = null
  validation {
    condition     = var.model_arn == null ? true : can(regex("^arn:aws:bedrock:[a-z0-9-]+:([0-9]{12})?:[a-z-]+/[A-Za-z0-9.:_-]+$", var.model_arn))
    error_message = "Supply a Bedrock resource ARN without wildcards or omit the model."
  }
}

variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  default     = "market-dev"
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "region" {
  description = "AWS region for the primary deployment."
  type        = string
  default     = "us-east-1"
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.region))
    error_message = "Use an AWS region code such as us-west-2. Select a different region for backup copies."
  }
}

variable "backup_region" {
  description = "AWS region for backup copies."
  type        = string
  default     = "us-west-2"
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.backup_region)) && var.backup_region != var.region
    error_message = "Use an AWS region code such as us-west-2. Select a different region for backup copies."
  }
}

variable "lightweight" {
  description = "Skip Aurora, proxy, Valkey and scheduled backups for disposable development stacks."
  type        = bool
  nullable    = false
  default     = false
}

variable "db_secrets" {
  description = "Existing application secret ARNs keyed by service. Each database username must match its service."
  type        = map(string)
  default     = {}
  nullable    = false
  validation {
    condition     = alltrue([for service, arn in var.db_secrets : contains(["catalog", "orders", "payments", "sellers", "cart", "media"], service) && can(regex("^arn:aws:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:[A-Za-z0-9/_+=.@-]+$", arn))])
    error_message = "Map a marketplace service to its Secrets Manager ARN."
  }
}

variable "internal_tls" {
  description = "Regional ACM listener certificate and matching DNS name. Services must speak HTTPS on 8080."
  type        = object({ cert = string, host = string })
  default     = null
  validation {
    condition     = var.internal_tls == null ? true : can(regex("^arn:aws:acm:[a-z0-9-]+:[0-9]{12}:certificate/[0-9a-fA-F-]+$", var.internal_tls.cert)) && can(regex("^[a-zA-Z0-9-]+([.][a-zA-Z0-9-]+)+$", var.internal_tls.host))
    error_message = "Provide a regional certificate ARN and matching host."
  }
}

variable "trail" {
  type        = bool
  description = "Enable one multi-region account trail only if needed."
  default     = false
}

variable "simulate_payments" {
  type        = bool
  description = "Allow simulated payment approvals and declines for test orders."
  default     = false
  nullable    = false
}
