module "public_security_group" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "devops-public-sg"
  use_name_prefix = false
  # Keep the original description because changing it replaces the group.
  description = "Public instances: HTTP, monitoring, and SSH from the VPC."
  vpc_id      = module.vpc.vpc_id

  ingress_rules = {
    http = {
      description = "HTTP from anywhere"
      ip_protocol = "tcp"
      from_port   = 80
      to_port     = 80
      cidr_ipv4   = "0.0.0.0/0"
    }

    node_exporter = {
      description = "Node Exporter metrics from the monitoring server"
      ip_protocol = "tcp"
      from_port   = 9100
      to_port     = 9100
      cidr_ipv4   = "${local.monitoring_private_ip}/32"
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
  # Keep the original description because changing it replaces the group.
  description = "Private instances: SSH from the VPC only."
  vpc_id      = module.vpc.vpc_id

  egress_rules = merge(
    {
      https = {
        description = "HTTPS to AWS services and package repositories through NAT"
        ip_protocol = "tcp"
        from_port   = 443
        to_port     = 443
        cidr_ipv4   = "0.0.0.0/0"
      }
      node_exporter = {
        description = "Scrape metrics from the web server"
        ip_protocol = "tcp"
        from_port   = 9100
        to_port     = 9100
        cidr_ipv4   = "${local.web_private_ip}/32"
      }
    },
    {
      for protocol in(var.cloudflare == null ? [] : ["tcp", "udp"]) : "cloudflare_tunnel_${protocol}" => {
        description = "Cloudflare Tunnel through NAT"
        ip_protocol = protocol
        from_port   = 7844
        to_port     = 7844
        cidr_ipv4   = "0.0.0.0/0"
      }
    },
  )

  tags = {
    Name = "devops-private-sg"
  }
}
