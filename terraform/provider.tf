terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.18.0"
    }
  }

  backend "s3" {
    bucket       = "devops-bootcamp-terraform-saiful-izam"
    key          = "final-project/terraform.tfstate"
    region       = "ap-southeast-1"
    use_lockfile = true
    encrypt      = true
  }
}

locals {
  aws_region = "ap-southeast-1"
}

provider "aws" {
  region = local.aws_region
}

data "aws_caller_identity" "my_account" {}

output "aws_account_id" {
  description = "AWS account ID of the identity used by the Terraform AWS provider."
  value       = data.aws_caller_identity.my_account.account_id
}
