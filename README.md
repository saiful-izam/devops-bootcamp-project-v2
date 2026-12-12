# DevOps bootcamp VPC

[`terraform/`](terraform/) implements [`architecture.md`](architecture.md). It creates `devops-vpc` (`10.0.0.0/24`) in `ap-southeast-1` with both subnets in `ap-southeast-1a`.

| Subnet | CIDR | Route table | Default IPv4 route |
| --- | --- | --- | --- |
| `devops-public-subnet` | `10.0.0.0/25` | `devops-public-route` | `0.0.0.0/0` → `devops-igw` |
| `devops-private-subnet` | `10.0.0.128/25` | `devops-private-route` | `0.0.0.0/0` → `devops-ngw` |

`devops-ngw` is a public NAT gateway with an Elastic IP in the public subnet. The private subnet uses it for outbound internet access. An instance in the public subnet needs an explicitly assigned public IPv4 address or Elastic IP for direct IPv4 internet access.

The web server is the only instance with a public IP. All three instances use Session Manager for administration. The web security group allows public HTTP and permits TCP `9100` only from the monitoring server (`10.0.0.136/32`).

## Plan and deploy

Use Terraform 1.10 or later and AWS credentials with access to the existing `devops-bootcamp-terraform-saiful-izam` S3 state bucket and permission to provision the stack, including IAM roles. A running NAT gateway and its public IPv4 address incur AWS charges.

### Existing deployments

Before initializing, check for state under `devops-bootcamp-project/terraform.tfstate` and `final-project/terraform.tfstate` in that bucket.

- If only the old key contains this stack's state, use `terraform -chdir=terraform init -migrate-state` from a working directory initialized against the old key. On a fresh checkout, first initialize against the old key explicitly with `terraform -chdir=terraform init -reconfigure -backend-config=key=devops-bootcamp-project/terraform.tfstate`, then run `init -migrate-state` without the override. Verify `terraform -chdir=terraform state list` before planning.
- If both keys contain state, identify the authoritative state before migrating or applying. If only the new key exists or this is a new stack, use regular `init`.
- Inspect the plan before applying. Removing the old EC2 key-pair association can replace the web instance, so plan for downtime and redeploy the app afterward. If the plan replaces the old ECR repository (`devops-web-server`), retain or migrate its images first; Terraform does not move image tags. If `devops-bootcamp/final-project-saiful` already exists, import it into `aws_ecr_repository.web_server` once that state address no longer refers to the old repository.

### Cloudflare inputs

For the full architecture, create `terraform/cloudflare.auto.tfvars` with your zone and hostnames:

```hcl
cloudflare = {
  account_id       = "<Cloudflare account ID>"
  zone_id          = "<Cloudflare zone ID>"
  web_hostname     = "web.example.com"
  grafana_hostname = "grafana.example.com"
}
```

Set `CLOUDFLARE_API_TOKEN` in your environment with permission to edit DNS in the zone and manage Cloudflare Tunnels in the account. Import any existing matching records or tunnel before applying to avoid duplicates. Omitting `cloudflare` deploys the AWS stack without the Cloudflare integration. Keep the setting on subsequent runs if you want to retain the records and tunnel.

The web origin only serves HTTP on port `80`. If you serve browser HTTPS through the proxy, configure that hostname's Cloudflare origin mode to use HTTP; a mode that requires HTTPS at the origin will fail. Grafana's public hostname uses HTTPS at Cloudflare and reaches its local origin over the tunnel.

### Terraform commands

From the repository root:

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=stack.tfplan
terraform -chdir=terraform apply stack.tfplan
```

## Deploy the app from ECR

Terraform bootstraps the private Ansible controller and publishes the playbook and generated SSM inventory to a private S3 bucket. Adding or changing the bootstrap replaces an existing controller so cloud-init runs on the new instance. Review the Terraform plan before applying.

GitHub Actions tests and builds the app on pull requests and pushes to `main` that change `app/`. Only pushes to `main` publish the built image.

Terraform creates the ECR repository and a GitHub OIDC role that can publish only to that repository. The role trusts the immutable OIDC subject for `main` in `saiful-izam/devops-bootcamp-project-v2`. In GitHub, set the Actions repository variable `AWS_ECR_PUSH_ROLE_ARN` to the output of `terraform -chdir=terraform output -raw github_ecr_push_role_arn`.

1. Use the image tag printed in the **Push the image to ECR** job summary, or build and push a `linux/amd64` image manually. Use a fresh tag for each manual release; ECR tags are immutable.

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

## Deploy monitoring

1. If Cloudflare is enabled, get the connector token for the `devops-grafana` tunnel from Cloudflare Zero Trust. In AWS Secrets Manager (`ap-southeast-1`), open the secret below and set its value to the **raw connector token** as plaintext. The Terraform-created secret has no value until this step; Secrets Manager charges apply.

   ```sh
   terraform -chdir=terraform output -raw cloudflare_tunnel_token_secret
   ```

2. On the controller, download the latest deployment files as in the web deployment instructions, then run:

   ```sh
   /opt/ansible/bin/ansible-playbook -i inventory.yml monitoring.yml
   ```

   This installs Node Exporter on the web server, checks that Prometheus reports its target `UP`, provisions the Prometheus data source in Grafana, and starts the tunnel if configured. The monitoring instance reads the connector token directly from Secrets Manager. After rotating it, update the secret and rerun the playbook.

3. On first Grafana setup, get the initial `admin` password from the monitoring instance. Use existing credentials if it already has a Grafana database.

   ```sh
   aws ssm start-session --region ap-southeast-1 \
     --target "$(terraform -chdir=terraform output -raw monitoring_instance_id)"
   ```

   Inside that session, read `/etc/grafana/devops-admin.env` with `sudo`. With Cloudflare enabled, verify the proxied web hostname and sign in to Grafana at `https://<grafana_hostname>`. Without Cloudflare, open an SSM port-forwarding session and browse to `http://127.0.0.1:3000`:

   ```sh
   aws ssm start-session --region ap-southeast-1 \
     --target "$(terraform -chdir=terraform output -raw monitoring_instance_id)" \
     --document-name AWS-StartPortForwardingSession \
     --parameters '{"portNumber":["3000"],"localPortNumber":["3000"]}'
   ```
