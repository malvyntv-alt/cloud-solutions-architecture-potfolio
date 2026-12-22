variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "cluster" {
  description = "Aurora cluster ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.cluster)) > 0
    error_message = "Provide a nonempty cluster value."
  }
}

variable "table" {
  description = "Cart DynamoDB table ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.table)) > 0
    error_message = "Provide a nonempty table value."
  }
}

variable "destination" {
  description = "AWS region for the destination vault."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.destination))
    error_message = "Use an AWS region code such as us-west-2. Select a different region for backup copies."
  }
}
