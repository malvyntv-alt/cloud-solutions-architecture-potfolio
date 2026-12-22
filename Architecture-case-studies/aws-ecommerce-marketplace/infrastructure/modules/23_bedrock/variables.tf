variable "model" {
  description = "Optional Bedrock model ARN for catalog inference."
  type        = string
  default     = null
  validation {
    condition     = var.model == null ? true : can(regex("^arn:aws:bedrock:[a-z0-9-]+:([0-9]{12})?:[a-z-]+/[A-Za-z0-9.:_-]+$", var.model))
    error_message = "Supply a Bedrock resource ARN without wildcards or omit the model."
  }
}

variable "role" {
  description = "Catalog task role name."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.role)) > 0
    error_message = "Provide a nonempty role value."
  }
}
