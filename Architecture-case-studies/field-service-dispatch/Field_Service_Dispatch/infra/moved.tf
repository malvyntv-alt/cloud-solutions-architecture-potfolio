# Preserve resource identity when upgrading from the original flat configuration.

moved {
  from = aws_vpc.lab
  to   = module.network.aws_vpc.lab
}

moved {
  from = aws_internet_gateway.lab
  to   = module.network.aws_internet_gateway.lab
}

moved {
  from = aws_subnet.public
  to   = module.network.aws_subnet.public
}

moved {
  from = aws_subnet.private
  to   = module.network.aws_subnet.private
}

moved {
  from = aws_route_table.public
  to   = module.network.aws_route_table.public
}

moved {
  from = aws_route_table_association.public
  to   = module.network.aws_route_table_association.public
}

moved {
  from = aws_eip.nat
  to   = module.network.aws_eip.nat
}

moved {
  from = aws_nat_gateway.lab
  to   = module.network.aws_nat_gateway.lab
}

moved {
  from = aws_route_table.private
  to   = module.network.aws_route_table.private
}

moved {
  from = aws_route_table_association.private
  to   = module.network.aws_route_table_association.private
}

moved {
  from = aws_iam_role.cluster
  to   = module.eks.aws_iam_role.cluster
}

moved {
  from = aws_iam_role_policy_attachment.cluster
  to   = module.eks.aws_iam_role_policy_attachment.cluster
}

moved {
  from = aws_iam_role.nodes
  to   = module.eks.aws_iam_role.nodes
}

moved {
  from = aws_iam_role_policy_attachment.nodes
  to   = module.eks.aws_iam_role_policy_attachment.nodes
}

moved {
  from = aws_cloudwatch_log_group.eks
  to   = module.eks.aws_cloudwatch_log_group.eks
}

moved {
  from = aws_eks_cluster.lab
  to   = module.eks.aws_eks_cluster.lab
}

moved {
  from = aws_eks_node_group.lab
  to   = module.eks.aws_eks_node_group.lab
}

moved {
  from = aws_ecr_repository.lab
  to   = module.ecr.aws_ecr_repository.lab
}

moved {
  from = aws_db_subnet_group.lab
  to   = module.rds.aws_db_subnet_group.lab
}

moved {
  from = aws_security_group.db
  to   = module.rds.aws_security_group.db
}

moved {
  from = aws_vpc_security_group_ingress_rule.db
  to   = module.rds.aws_vpc_security_group_ingress_rule.db
}

moved {
  from = aws_db_instance.lab
  to   = module.rds.aws_db_instance.lab
}
