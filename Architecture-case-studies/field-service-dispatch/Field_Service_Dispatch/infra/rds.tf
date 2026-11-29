# Provisions the PostgreSQL database in the private subnets.
# Allows database connections from the EKS cluster security group.
module "rds" {
  source = "./modules/rds"

  name                      = local.name
  vpc_id                    = module.network.vpc_id
  private_subnet_ids        = module.network.private_subnet_ids
  cluster_security_group_id = module.eks.cluster_security_group_id
}
