variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "subnets" {
  description = "Private subnet IDs in at least two availability zones."
  type        = list(string)
  nullable    = false
  validation {
    condition     = length(distinct(var.subnets)) >= 2 && alltrue([for s in var.subnets : try(trimspace(s) != "", false)])
    error_message = "Provide at least two distinct nonempty subnet IDs."
  }
}

variable "sg" {
  description = "Security group IDs keyed by network tier."
  type        = map(string)
  nullable    = false
  validation {
    condition     = alltrue([for key, val in var.sg : try(trimspace(key) != "" && trimspace(val) != "", false)])
    error_message = "Map keys and values must be nonempty."
  }
}

variable "secret" {
  description = "Secrets Manager ARN for Aurora credentials."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.secret)) > 0
    error_message = "Provide a nonempty secret value."
  }
}

variable "cluster" {
  description = "Aurora cluster identifier."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.cluster)) > 0
    error_message = "Provide a nonempty cluster value."
  }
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
