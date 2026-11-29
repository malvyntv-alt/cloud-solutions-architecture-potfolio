# Creates an ECR repository for dispatch container images.
# Prevents tag overwrites and scans images when they are pushed.
resource "aws_ecr_repository" "lab" {
  name                 = var.name
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  image_scanning_configuration {
    scan_on_push = true
  }
}
