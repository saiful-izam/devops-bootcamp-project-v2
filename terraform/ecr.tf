resource "aws_ecr_repository" "web_server" {
  name                 = "devops-web-server"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = "devops-web-server"
  }
}

output "ecr_repository_url" {
  description = "URL of the private ECR repository for the web server."
  value       = aws_ecr_repository.web_server.repository_url
}
