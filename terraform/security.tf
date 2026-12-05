module "public_security_group" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "devops-public-sg"
  use_name_prefix = false
  description     = "Public instances: HTTP, monitoring, and SSH from the VPC."
  vpc_id          = module.vpc.vpc_id

  ingress_rules = {
    http = {
      description = "HTTP from anywhere"
      ip_protocol = "tcp"
      from_port   = 80
      to_port     = 80
      cidr_ipv4   = "0.0.0.0/0"
    }

    ssh = {
      description = "SSH from VPC subnets only"
      ip_protocol = "tcp"
      from_port   = 22
      to_port     = 22
      cidr_ipv4   = module.vpc.vpc_cidr_block
    }
  }

  # The diagram specifies ingress only; allow outbound IPv4 traffic.
  egress_rules = {
    all_ipv4 = {
      description = "Allow all outbound IPv4 traffic"
      ip_protocol = "-1"
      cidr_ipv4   = "0.0.0.0/0"
    }
  }

  tags = {
    Name = "devops-public-sg"
  }
}

module "private_security_group" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "devops-private-sg"
  use_name_prefix = false
  description     = "Private instances: SSH from the VPC only."
  vpc_id          = module.vpc.vpc_id

  ingress_rules = {
    ssh = {
      description = "SSH from VPC subnets only"
      ip_protocol = "tcp"
      from_port   = 22
      to_port     = 22
      cidr_ipv4   = module.vpc.vpc_cidr_block
    }
  }

  egress_rules = {
    https = {
      description = "HTTPS to SSM services through the NAT gateway"
      ip_protocol = "tcp"
      from_port   = 443
      to_port     = 443
      cidr_ipv4   = "0.0.0.0/0"
    }
    ssh_vpc = {
      description = "SSH to managed instances within the VPC"
      ip_protocol = "tcp"
      from_port   = 22
      to_port     = 22
      cidr_ipv4   = module.vpc.vpc_cidr_block
    }
  }

  tags = {
    Name = "devops-private-sg"
  }
}

output "public_security_group_id" {
  description = "Security group ID to attach to public instances."
  value       = module.public_security_group.id
}

output "private_security_group_id" {
  description = "Security group ID to attach to private instances."
  value       = module.private_security_group.id
}
