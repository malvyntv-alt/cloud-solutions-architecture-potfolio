variable "services" {
  description = "Service names used as resource keys."
  type        = set(string)
  nullable    = false
  validation {
    condition     = length(var.services) > 0 && alltrue([for s in var.services : can(regex("^[a-z][a-z0-9-]*$", s))]) && length(setsubtract(["cart", "orders", "media", "catalog"], var.services)) == 0
    error_message = "Use lowercase service names starting with a letter. Include cart, orders, media and catalog."
  }
}

variable "cart" {
  description = "Cart DynamoDB table ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.cart)) > 0
    error_message = "Provide a nonempty cart value."
  }
}

variable "bus" {
  description = "Order event bus ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.bus)) > 0
    error_message = "Provide a nonempty bus value."
  }
}

variable "media" {
  description = "Media bucket ARN."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.media)) > 0
    error_message = "Provide a nonempty media value."
  }
}

variable "db_access" {
  description = "Proxy database user ARN by permitted service."
  type        = map(string)
  default     = {}
  nullable    = false
  validation {
    condition     = alltrue([for service, arn in var.db_access : contains(var.services, service) && endswith(arn, "/${service}") && !strcontains(arn, "*")])
    error_message = "Database access must name a single matching service user."
  }
}
