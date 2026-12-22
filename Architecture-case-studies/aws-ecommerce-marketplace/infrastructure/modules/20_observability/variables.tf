variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "dead" {
  description = "Dead-letter queue name."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.dead)) > 0
    error_message = "Provide a nonempty dead value."
  }
}

variable "vpc" {
  description = "VPC to monitor."
  type        = string
}

variable "trail" {
  description = "Capture account-wide management events."
  type        = bool
  default     = false
}
