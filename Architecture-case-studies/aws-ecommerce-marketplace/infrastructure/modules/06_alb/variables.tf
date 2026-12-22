variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "services" {
  description = "Service names used as resource keys."
  type        = set(string)
  nullable    = false
  validation {
    condition     = length(var.services) > 0 && alltrue([for s in var.services : can(regex("^[a-z][a-z0-9-]*$", s))])
    error_message = "Use lowercase service names starting with a letter."
  }
}

variable "vpc" {
  description = "VPC ID for the network resources."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.vpc)) > 0
    error_message = "Provide a nonempty vpc value."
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

variable "certificate" {
  description = "Regional ACM certificate ARN."
  type        = string
  default     = null
}

variable "production" {
  description = "Protect the production ALB from deletion."
  type        = bool
  default     = false
}

variable "audit" {
  description = "Regional audit bucket for access logs."
  type        = string
}
