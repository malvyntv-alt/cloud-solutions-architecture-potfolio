variable "vpc" {
  description = "VPC ID for the network resources."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.vpc)) > 0
    error_message = "Provide a nonempty vpc value."
  }
}

variable "tls" {
  description = "Use the HTTPS listener port."
  type        = bool
  default     = false
}
