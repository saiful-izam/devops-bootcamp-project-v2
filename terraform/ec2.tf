data "aws_ami" "my_ami" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_eip" "elastic_ip" {
  domain = "vpc"

  tags = {
    Name = "devops-web_server-eip"
  }

  depends_on = [module.vpc]
}

resource "aws_eip_association" "web_server" {
  allocation_id = aws_eip.elastic_ip.id
  instance_id   = module.web_server.id
}

module "web_server" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "6.4.1"

  name          = "devops-web-server"
  ami           = data.aws_ami.my_ami.id
  instance_type = "t3.micro"

  create_security_group  = false
  vpc_security_group_ids = [module.public_security_group.id]
  subnet_id              = module.vpc.public_subnets[0]
  private_ip             = local.web_private_ip

  iam_instance_profile        = aws_iam_instance_profile.deployment["web-server"].name
  associate_public_ip_address = false

  tags = {
    Name = "devops-web-server"
  }
}

module "ansible_controller" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "6.4.1"

  name          = "devops-ansible-controller"
  ami           = data.aws_ami.my_ami.id
  instance_type = "t3.micro"

  create_security_group  = false
  vpc_security_group_ids = [module.private_security_group.id]
  subnet_id              = module.vpc.private_subnets[0]
  private_ip             = "10.0.0.135"

  iam_instance_profile        = aws_iam_instance_profile.deployment["ansible-controller"].name
  associate_public_ip_address = false

  user_data = templatefile("${path.module}/../ansible/bootstrap-controller.sh.tftpl", {
    collections = file("${path.module}/../ansible/requirements.yml")
  })
  user_data_replace_on_change = true

  tags = {
    Name = "devops-ansible-controller"
  }

  depends_on = [module.vpc]
}

module "prometheus_monitoring" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "6.4.1"

  name          = "devops-monitoring"
  ami           = data.aws_ami.my_ami.id
  instance_type = "t3.micro"

  create_security_group  = false
  vpc_security_group_ids = [module.private_security_group.id]
  subnet_id              = module.vpc.private_subnets[0]
  private_ip             = local.monitoring_private_ip

  iam_instance_profile        = aws_iam_instance_profile.deployment["monitoring"].name
  associate_public_ip_address = false

  root_block_device = {
    size = 16
  }

  tags = {
    Name = "devops-monitoring"
  }
}
