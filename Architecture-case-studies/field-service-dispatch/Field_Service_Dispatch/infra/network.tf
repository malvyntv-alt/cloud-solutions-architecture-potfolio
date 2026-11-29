# Provisions the VPC and its public and private subnets across two Availability Zones.
# Sets up internet routing for public subnets and NAT for private subnets.
module "network" {
  source   = "./modules/network"
  vpc_cidr = "10.42.0.0/16"
}
