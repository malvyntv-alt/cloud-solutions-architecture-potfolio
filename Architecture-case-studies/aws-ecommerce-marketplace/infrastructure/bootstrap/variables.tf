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

variable "name" {
  description = "Project tag for Terraform state resources."
  type        = string
  default     = "market-state"
  nullable    = false
  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "Provide a nonempty name value."
  }
}
