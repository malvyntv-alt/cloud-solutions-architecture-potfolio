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

variable "production" {
  description = "Enable production redundancy and applicable deletion safeguards."
  type        = bool
  nullable    = false
  default     = false
}
