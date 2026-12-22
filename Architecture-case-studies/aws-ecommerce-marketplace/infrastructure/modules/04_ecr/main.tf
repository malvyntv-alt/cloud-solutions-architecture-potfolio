resource "aws_ecr_repository" "repo" {
  for_each = var.services
  name     = "${var.name}/${each.key}"
  encryption_configuration { encryption_type = "KMS" }
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration { scan_on_push = true }
}