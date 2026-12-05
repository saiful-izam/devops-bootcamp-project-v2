# DevOps bootcamp VPC

The [VPC diagram](vpc-design.png) is implemented in two standalone Terraform configurations. Choose one directory to deploy a single VPC.

| Directory | Implementation |
| --- | --- |
| [`terraform/`](terraform/) | Direct AWS provider resources |
| [`terraform-module/`](terraform-module/) | Terraform Registry module [`terraform-aws-modules/vpc/aws` version `6.8.0`](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/6.8.0) |

Both configurations create `devops-vpc` (`10.0.0.0/24`) in `ap-southeast-1` with both subnets in `ap-southeast-1a`.

| Subnet | CIDR | Route table | Default IPv4 route |
| --- | --- | --- | --- |
| `devops-public-subnet` | `10.0.0.0/25` | `devops-public-route` | `0.0.0.0/0` → `devops-igw` |
| `devops-private-subnet` | `10.0.0.128/25` | `devops-private-route` | `0.0.0.0/0` → `devops-ngw` |

`devops-ngw` is a public NAT gateway with an Elastic IP in the public subnet. The private subnet uses it for outbound internet access. An instance in the public subnet needs an explicitly assigned public IPv4 address or Elastic IP for direct IPv4 internet access.

## Plan and deploy

Use Terraform 1.10 or later and AWS credentials with access to the `devops-bootcamp-terraform-saiful-izam` S3 state bucket and the AWS VPC resources. The bucket must already exist. Each configuration uses its own S3 state key and S3 lockfile. A running NAT gateway and its public IPv4 address incur AWS charges.

From the repository root, run the commands for the module version. Substitute `terraform` for `terraform-module` to use the direct-resource version.

```sh
terraform -chdir=terraform-module init
terraform -chdir=terraform-module validate
terraform -chdir=terraform-module plan -out=vpc.tfplan
terraform -chdir=terraform-module apply vpc.tfplan
```

Use `terraform -chdir=terraform-module output` to read the VPC ID, subnet IDs, and NAT gateway public IP.
