locals {
  web_private_ip        = "10.0.0.5"
  monitoring_private_ip = "10.0.0.136"
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = "devops-vpc"
  cidr = "10.0.0.0/24"

  # Single-AZ layout matching vpc-design.png.
  azs                  = ["ap-southeast-1a"]
  public_subnets       = ["10.0.0.0/25"]
  private_subnets      = ["10.0.0.128/25"]
  public_subnet_names  = ["devops-public-subnet"]
  private_subnet_names = ["devops-private-subnet"]

  enable_dns_hostnames = true
  enable_dns_support   = true

  # Public subnet routes to the internet gateway. Instances still need an
  # explicitly assigned public IPv4 address or Elastic IP for internet access.
  create_igw              = true
  map_public_ip_on_launch = false
  public_route_table_tags = {
    Name = "devops-public-route"
  }
  igw_tags = {
    Name = "devops-igw"
  }

  # One public NAT gateway and Elastic IP provide private-subnet egress.
  enable_nat_gateway = true
  single_nat_gateway = true
  nat_gateway_names  = ["devops-ngw"]
  nat_eip_names      = ["devops-ngw-eip"]
  private_route_table_tags = {
    Name = "devops-private-route"
  }
}
