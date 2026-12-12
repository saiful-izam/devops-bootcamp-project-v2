output "vpc_id" {
  description = "ID of the devops VPC."
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = module.vpc.public_subnets
}

output "private_subnet_ids" {
  description = "IDs of the private subnets."
  value       = module.vpc.private_subnets
}

output "nat_gateway_public_ips" {
  description = "Public IPv4 addresses used for private-subnet internet egress."
  value       = module.vpc.nat_public_ips
}

output "web_server_public_ip" {
  description = "Public IPv4 address of the web server."
  value       = aws_eip.elastic_ip.public_ip
}

output "ansible_controller_instance_id" {
  description = "Instance ID to use when starting an SSM Session Manager session."
  value       = module.ansible_controller.id
}

output "monitoring_instance_id" {
  description = "Instance ID for opening a Session Manager session to the monitoring server."
  value       = module.prometheus_monitoring.id
}

output "public_security_group_id" {
  description = "Security group ID to attach to public instances."
  value       = module.public_security_group.id
}

output "private_security_group_id" {
  description = "Security group ID to attach to private instances."
  value       = module.private_security_group.id
}
