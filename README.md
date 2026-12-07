# DevOps bootcamp VPC

[`terraform/`](terraform/) implements the [VPC diagram](vpc-design.png). It creates `devops-vpc` (`10.0.0.0/24`) in `ap-southeast-1` with both subnets in `ap-southeast-1a`.

| Subnet | CIDR | Route table | Default IPv4 route |
| --- | --- | --- | --- |
| `devops-public-subnet` | `10.0.0.0/25` | `devops-public-route` | `0.0.0.0/0` → `devops-igw` |
| `devops-private-subnet` | `10.0.0.128/25` | `devops-private-route` | `0.0.0.0/0` → `devops-ngw` |

`devops-ngw` is a public NAT gateway with an Elastic IP in the public subnet. The private subnet uses it for outbound internet access. An instance in the public subnet needs an explicitly assigned public IPv4 address or Elastic IP for direct IPv4 internet access.

## Plan and deploy

Use Terraform 1.10 or later and AWS credentials with access to the existing `devops-bootcamp-terraform-saiful-izam` S3 state bucket and permission to provision the stack, including IAM roles. A running NAT gateway and its public IPv4 address incur AWS charges.

From the repository root:

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=stack.tfplan
terraform -chdir=terraform apply stack.tfplan
```

## Deploy the app from ECR

Terraform bootstraps the private Ansible controller and publishes the playbook and generated SSM inventory to a private S3 bucket. Adding or changing the bootstrap replaces an existing controller so cloud-init runs on the new instance. Review the Terraform plan before applying.

1. Build and push a `linux/amd64` image if the tag you want to deploy isn't already in ECR. Use a fresh tag for each release; ECR tags are immutable.

   ```sh
   IMAGE_TAG=v1
   REPOSITORY=$(terraform -chdir=terraform output -raw ecr_repository_url)
   REGISTRY=${REPOSITORY%%/*}
   aws ecr get-login-password --region ap-southeast-1 \
     | docker login --username AWS --password-stdin "$REGISTRY"
   docker build --platform linux/amd64 -t "$REPOSITORY:$IMAGE_TAG" app
   docker push "$REPOSITORY:$IMAGE_TAG"
   ```

2. Print the deployment bucket name and open a session to the controller. The local AWS CLI needs the Session Manager plugin and permission to start the session.

   ```sh
   terraform -chdir=terraform output -raw ansible_deployment_bucket
   aws ssm start-session --region ap-southeast-1 \
     --target "$(terraform -chdir=terraform output -raw ansible_controller_instance_id)"
   ```

3. On the controller, substitute the bucket name and the tag you pushed. The controller connects to the web server over SSM; the web server uses its instance role to authenticate to ECR.

   ```sh
   BUCKET='<deployment-bucket>'
   sudo cloud-init status --wait
   mkdir -p ~/devops-deployment
   cd ~/devops-deployment
   aws s3 cp "s3://$BUCKET/deployment/" . --recursive --region ap-southeast-1
   /opt/ansible/bin/ansible-playbook -i inventory.yml deploy.yml -e image_tag=v1
   ```

4. From your local terminal, verify the public endpoint:

   ```sh
   curl --fail "http://$(terraform -chdir=terraform output -raw web_server_public_ip)/"
   ```
