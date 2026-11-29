# Provisions the EKS cluster and its managed worker nodes.
# Uses private subnets and limits public API access to the operator CIDR.

module "eks" {
  source = "./modules/eks"

  name               = local.name
  eks_version        = var.eks_version
  operator_cidr      = var.operator_cidr
  private_subnet_ids = module.network.private_subnet_ids
}
