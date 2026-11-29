variable "name" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "eks_version" {
  type        = string
  description = "Choose a Kubernetes version currently in EKS standard support."
}

variable "operator_cidr" {
  type        = string
  description = "Your public IPv4 address with /32."
  validation {
    condition     = can(cidrnetmask(var.operator_cidr)) && endswith(var.operator_cidr, "/32")
    error_message = "Supply a single public IPv4 address with /32."
  }
}
