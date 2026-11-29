resource "aws_dynamodb_table" "events" {
  name         = var.name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "technicianId"
  range_key    = "eventId"
  attribute {
    name = "technicianId"
    type = "S"
  }
  attribute {
    name = "eventId"
    type = "S"
  }
}
