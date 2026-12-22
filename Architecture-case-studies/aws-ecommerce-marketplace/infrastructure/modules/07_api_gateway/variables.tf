variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "origin" {
  description = "HTTPS frontend origin allowed by CORS."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.origin)) > 0
    error_message = "Provide a nonempty origin value."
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

variable "listener" {
  description = "Internal ALB listener ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.listener)) > 0
    error_message = "Provide a nonempty listener value."
  }
}

variable "client" {
  description = "Cognito app client ID."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.client)) > 0
    error_message = "Provide a nonempty client value."
  }
}

variable "issuer" {
  description = "Cognito JWT issuer URL."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.issuer)) > 0
    error_message = "Provide a nonempty issuer value."
  }
}

variable "server_name" {
  description = "Verify the internal listener certificate against this hostname."
  type        = string
  default     = null
}

variable "log_key" {
  description = "Regional KMS key ARN for CloudWatch Logs."
  type        = string
}
