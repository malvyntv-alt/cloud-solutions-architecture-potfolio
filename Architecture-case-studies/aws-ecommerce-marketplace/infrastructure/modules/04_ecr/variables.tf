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
