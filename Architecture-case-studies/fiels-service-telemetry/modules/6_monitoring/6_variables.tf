variable "name" {
  description = "Resource name prefix"
  type        = string
}

variable "dead_letter_name" {
  description = "SQS dead-letter queue name"
  type        = string
}
