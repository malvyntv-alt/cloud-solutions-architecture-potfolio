provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "field-service-dispatch-lab" }
  }
}
