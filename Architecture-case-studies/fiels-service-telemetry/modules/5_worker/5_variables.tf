variable "name" {
  description = "Resource name prefix"
  type        = string
}

variable "queue_arn" {
  description = "Ingestion SQS queue ARN"
  type        = string
}

variable "table_arn" {
  description = "DynamoDB events table ARN"
  type        = string
}

variable "table_name" {
  description = "DynamoDB events table name"
  type        = string
}
