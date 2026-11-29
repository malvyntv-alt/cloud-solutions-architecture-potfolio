output "cluster_name" {
  value = aws_eks_cluster.lab.name
}

output "cluster_security_group_id" {
  value = aws_eks_cluster.lab.vpc_config[0].cluster_security_group_id
}
