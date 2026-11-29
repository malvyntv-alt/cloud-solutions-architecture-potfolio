# Provisions the ECR repository for dispatch container images.
# The repository uses immutable tags and scans images on push.
module "ecr" {
  source = "./modules/ecr"

  name = local.name
}
