resource "aws_vpc" "v" {
  cidr_block           = "10.44.0.0/16"
  enable_dns_hostnames = true
}

resource "aws_internet_gateway" "gw" { vpc_id = aws_vpc.v.id }

resource "aws_subnet" "s" {
  count             = 4
  vpc_id            = aws_vpc.v.id
  availability_zone = data.aws_availability_zones.az.names[count.index % 2]
  cidr_block        = cidrsubnet(aws_vpc.v.cidr_block, 8, count.index)
}

resource "aws_eip" "nat" {
  count  = var.redundant ? 2 : 1
  domain = "vpc"
}

resource "aws_nat_gateway" "nat" {
  count         = var.redundant ? 2 : 1
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.s[count.index].id
  depends_on    = [aws_internet_gateway.gw]
}

resource "aws_route_table" "r" {
  count  = var.redundant ? 3 : 2
  vpc_id = aws_vpc.v.id
  route {
    cidr_block     = "0.0.0.0/0"
    gateway_id     = count.index == 0 ? aws_internet_gateway.gw.id : null
    nat_gateway_id = count.index > 0 ? aws_nat_gateway.nat[count.index - 1].id : null
  }
}

resource "aws_route_table_association" "a" {
  count          = 4
  subnet_id      = aws_subnet.s[count.index].id
  route_table_id = aws_route_table.r[var.redundant && count.index == 3 ? 2 : floor(count.index / 2)].id
}

resource "aws_vpc_endpoint" "gateway" {
  for_each        = toset(["s3", "dynamodb"])
  vpc_id          = aws_vpc.v.id
  service_name    = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  route_table_ids = slice(aws_route_table.r[*].id, 1, length(aws_route_table.r))
}

resource "aws_default_security_group" "closed" {
  vpc_id = aws_vpc.v.id
}
