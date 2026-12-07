data "aws_partition" "current" {}

data "aws_iam_policy_document" "deployment_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "deployment" {
  for_each = toset(["ansible-controller", "web-server"])

  name               = "devops-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.deployment_trust.json
}

resource "aws_iam_role_policy_attachment" "deployment_ssm" {
  for_each = aws_iam_role.deployment

  role       = each.value.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "deployment" {
  for_each = aws_iam_role.deployment

  name = each.value.name
  role = each.value.name

  depends_on = [aws_iam_role_policy_attachment.deployment_ssm]
}

data "aws_iam_policy_document" "web_server_ecr" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = [aws_ecr_repository.web_server.arn]
  }
}

resource "aws_iam_role_policy" "web_server_ecr" {
  name   = "pull-web-server-image"
  role   = aws_iam_role.deployment["web-server"].name
  policy = data.aws_iam_policy_document.web_server_ecr.json
}

resource "aws_s3_bucket" "ansible" {
  bucket_prefix = "devops-ansible-"
}

resource "aws_s3_bucket_public_access_block" "ansible" {
  bucket = aws_s3_bucket.ansible.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "ansible" {
  bucket = aws_s3_bucket.ansible.id

  rule {
    id     = "expire-leftover-ssm-transfers"
    status = "Enabled"

    filter {
      prefix = "i-"
    }

    expiration {
      days = 1
    }
  }
}

data "aws_iam_policy_document" "ansible_controller" {
  statement {
    actions = ["ssm:StartSession"]
    resources = [
      module.web_server.arn,
      "arn:${data.aws_partition.current.partition}:ssm:${local.aws_region}:${data.aws_caller_identity.my_account.account_id}:document/SSM-SessionManagerRunShell",
    ]
  }

  statement {
    actions   = ["ssm:TerminateSession"]
    resources = ["arn:${data.aws_partition.current.partition}:ssm:${local.aws_region}:${data.aws_caller_identity.my_account.account_id}:session/*"]

    condition {
      test     = "StringEquals"
      variable = "ssm:resourceTag/aws:ssmmessages:session-id"
      values   = ["&{aws:userid}"]
    }
  }

  statement {
    actions   = ["s3:GetBucketLocation", "s3:ListBucket"]
    resources = [aws_s3_bucket.ansible.arn]
  }

  statement {
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.ansible.arn}/deployment/*"]
  }

  statement {
    actions   = ["s3:DeleteObject", "s3:GetObject", "s3:PutObject"]
    resources = ["${aws_s3_bucket.ansible.arn}/${module.web_server.id}/*"]
  }
}

resource "aws_iam_role_policy" "ansible_controller" {
  name   = "manage-web-server"
  role   = aws_iam_role.deployment["ansible-controller"].name
  policy = data.aws_iam_policy_document.ansible_controller.json
}

resource "aws_s3_object" "ansible_deployment" {
  for_each = {
    "deploy.yml" = file("${path.module}/../ansible/deploy.yml")
    "inventory.yml" = yamlencode({
      web_servers = {
        hosts = {
          web_server = {
            ansible_host = module.web_server.id
          }
        }
        vars = {
          ansible_connection          = "amazon.aws.aws_ssm"
          ansible_aws_ssm_bucket_name = aws_s3_bucket.ansible.id
          ansible_aws_ssm_region      = local.aws_region
          ansible_python_interpreter  = "/usr/bin/python3"
          ecr_repository_url          = aws_ecr_repository.web_server.repository_url
        }
      }
    })
  }

  bucket       = aws_s3_bucket.ansible.id
  key          = "deployment/${each.key}"
  content      = each.value
  content_type = "application/yaml"
}

output "ansible_deployment_bucket" {
  description = "Private S3 bucket containing the controller inventory and playbook."
  value       = aws_s3_bucket.ansible.id
}
