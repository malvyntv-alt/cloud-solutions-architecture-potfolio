variable "redundant" {
  description = "Use a NAT gateway per availability zone."
  type        = bool
  nullable    = false
  default     = false
}
