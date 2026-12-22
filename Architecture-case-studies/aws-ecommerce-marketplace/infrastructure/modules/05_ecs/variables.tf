variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "tags" {
  description = "Image tags keyed by service to deploy."
  type        = map(string)
  nullable    = false
  validation {
    condition     = alltrue([for service, tag in var.tags : contains(keys(var.urls), service) && contains(keys(var.roles), service) && contains(keys(var.targets), service) && can(regex("^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$", tag))])
    error_message = "Use a configured service and a valid container tag of 1 to 128 characters without a repository prefix."
  }
}

variable "urls" {
  description = "ECR repository URLs keyed by service."
  type        = map(string)
  nullable    = false
  validation {
    condition     = alltrue([for key, val in var.urls : try(trimspace(key) != "" && trimspace(val) != "", false)])
    error_message = "Map keys and values must be nonempty."
  }
}

variable "targets" {
  description = "ALB target group ARNs keyed by service."
  type        = map(string)
  nullable    = false
  validation {
    condition     = alltrue([for key, val in var.targets : try(trimspace(key) != "" && trimspace(val) != "", false)])
    error_message = "Map keys and values must be nonempty."
  }
}

variable "roles" {
  description = "Task role ARNs keyed by service."
  type        = map(string)
  nullable    = false
  validation {
    condition     = alltrue([for key, val in var.roles : try(trimspace(key) != "" && trimspace(val) != "", false)])
    error_message = "Map keys and values must be nonempty."
  }
}

variable "execution" {
  description = "ECS task execution role ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.execution)) > 0
    error_message = "Provide a nonempty execution value."
  }
}

variable "logs" {
  description = "CloudWatch log group name for ECS tasks."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.logs)) > 0
    error_message = "Provide a nonempty logs value."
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
  description = "Security group ID for ECS tasks."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.sg)) > 0
    error_message = "Provide a nonempty sg value."
  }
}

variable "env" {
  description = "Nonsecret environment variables shared by all tasks."
  type        = map(string)
  nullable    = false
  validation {
    condition     = alltrue([for key, val in var.env : try(trimspace(key) != "" && trimspace(val) != "", false)])
    error_message = "Map keys and values must be nonempty."
  }
}

variable "production" {
  description = "Enable production redundancy and applicable deletion safeguards."
  type        = bool
  nullable    = false
  default     = false
}
