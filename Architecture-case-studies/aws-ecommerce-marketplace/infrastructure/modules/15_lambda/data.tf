data "archive_file" "worker" {
  type        = "zip"
  output_path = "${path.root}/.terraform/events.zip"
  source_file = "${path.module}/worker.py"
}
