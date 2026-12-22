data "archive_file" "media" {
  type        = "zip"
  output_path = "${path.root}/.terraform/media.zip"
  source_file = "${path.module}/media.py"
}

data "aws_caller_identity" "current" {}
