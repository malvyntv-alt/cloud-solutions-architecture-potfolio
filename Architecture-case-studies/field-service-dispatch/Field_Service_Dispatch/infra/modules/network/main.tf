data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  zones = {
    a = { az = data.aws_availability_zones.available.names[0], index = 0 }
    b = { az = data.aws_availability_zones.available.names[1], index = 1 }
  }
}

#  Creates the VPC using the configured CIDR block.
# Enables VPC DNS resolution and DNS hostnames.
resource "aws_vpc" "lab" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
}

# Creates an internet gateway and attaches it to the VPC.
# Provides the target for the public subnets' default route.
resource "aws_internet_gateway" "lab" {
  vpc_id = aws_vpc.lab.id
}

# Creates one public subnet in each selected Availability Zone.
# Tags the subnets for internet-facing Kubernetes load balancers.
resource "aws_subnet" "public" {
  for_each          = local.zones
  vpc_id            = aws_vpc.lab.id
  availability_zone = each.value.az
  cidr_block        = cidrsubnet(aws_vpc.lab.cidr_block, 8, each.value.index)
  tags              = { "kubernetes.io/role/elb" = "1" }
}

# Creates one private subnet in each selected Availability Zone.
# Tags the subnets for internal Kubernetes load balancers.
resource "aws_subnet" "private" {
  for_each          = local.zones
  vpc_id            = aws_vpc.lab.id
  availability_zone = each.value.az
  cidr_block        = cidrsubnet(aws_vpc.lab.cidr_block, 4, each.value.index + 1)
  tags              = { "kubernetes.io/role/internal-elb" = "1" }
}

# Creates the route table shared by the public subnets.
# Sends default IPv4 traffic to the internet gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.lab.id
  }
}

# Associates each public subnet with the public route table.
# Applies the internet gateway route to both public subnets.
resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# Allocates an Elastic IP address for use in the VPC.
# Gives the NAT gateway a fixed public IPv4 address.
resource "aws_eip" "nat" {
  domain = "vpc"
}

# Creates a public NAT gateway in the first public subnet.
# Uses the Elastic IP for outbound traffic from the private subnets.
resource "aws_nat_gateway" "lab" {
  subnet_id     = aws_subnet.public["a"].id
  allocation_id = aws_eip.nat.id
  depends_on    = [aws_internet_gateway.lab]
}

# Creates the route table shared by the private subnets.
# Sends default IPv4 traffic to the NAT gateway.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.lab.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.lab.id
  }
}

# Associates each private subnet with the private route table.
# Applies the NAT gateway route to both private subnets.
resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}
