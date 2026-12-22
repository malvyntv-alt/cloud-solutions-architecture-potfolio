variable "name" {
  description = "Environment prefix shared by marketplace resources."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,30}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--") && !startswith(var.name, "internal-")
    error_message = "Use up to 32 lowercase letters, digits or single hyphens. Start with a letter, end with a letter or digit and avoid the internal- prefix."
  }
}

variable "queue" {
  description = "Source SQS queue ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.queue)) > 0
    error_message = "Provide a nonempty queue value."
  }
}

variable "log_key" {
  description = "Regional KMS key ARN for CloudWatch Logs."
  type        = string
}
