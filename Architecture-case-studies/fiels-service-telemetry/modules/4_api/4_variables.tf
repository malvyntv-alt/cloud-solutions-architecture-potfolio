variable "name" {
  description = "Resource name prefix"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "pool_id" {
  description = "Cognito user pool ID"
  type        = string
}

variable "client_id" {
  description = "Cognito app client ID"
  type        = string
}

variable "queue_url" {
  description = "Ingestion SQS queue URL"
  type        = string
}

variable "queue_arn" {
  description = "Ingestion SQS queue ARN"
  type        = string
}
