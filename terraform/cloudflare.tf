variable "cloudflare" {
  description = "Cloudflare account, zone, and hostnames. Leave null to deploy the AWS stack without Cloudflare."
  type = object({
    account_id       = string
    zone_id          = string
    web_hostname     = string
    grafana_hostname = string
  })
  default  = null
  nullable = true

  validation {
    condition = var.cloudflare == null ? true : (
      can(regex("^[0-9a-f]{32}$", var.cloudflare.account_id)) &&
      can(regex("^[0-9a-f]{32}$", var.cloudflare.zone_id)) &&
      alltrue([
        for hostname in [var.cloudflare.web_hostname, var.cloudflare.grafana_hostname] :
        length(hostname) <= 253 && can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", hostname))
      ]) &&
      var.cloudflare.web_hostname != var.cloudflare.grafana_hostname
    )
    error_message = "Supply valid Cloudflare account and zone IDs and two distinct lowercase hostnames."
  }
}

resource "aws_secretsmanager_secret" "cloudflare_tunnel_token" {
  count = var.cloudflare == null ? 0 : 1

  name        = "devops/final-project/cloudflare-tunnel-token"
  description = "Grafana tunnel connector token; set the value outside Terraform."
}

resource "cloudflare_dns_record" "web" {
  count = var.cloudflare == null ? 0 : 1

  zone_id = var.cloudflare.zone_id
  name    = var.cloudflare.web_hostname
  type    = "A"
  content = aws_eip.elastic_ip.public_ip
  ttl     = 1
  proxied = true
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "grafana" {
  count = var.cloudflare == null ? 0 : 1

  account_id = var.cloudflare.account_id
  name       = "devops-grafana"
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "grafana" {
  count = var.cloudflare == null ? 0 : 1

  account_id = var.cloudflare.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.grafana[0].id
  source     = "cloudflare"
  config = {
    ingress = [
      {
        hostname = var.cloudflare.grafana_hostname
        service  = "http://127.0.0.1:3000"
      },
      { service = "http_status:404" },
    ]
  }
}

resource "cloudflare_dns_record" "grafana" {
  count = var.cloudflare == null ? 0 : 1

  zone_id = var.cloudflare.zone_id
  name    = var.cloudflare.grafana_hostname
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared_config.grafana[0].tunnel_id}.cfargotunnel.com"
  ttl     = 1
  proxied = true
}

output "cloudflare_tunnel_id" {
  description = "ID of the remotely managed Grafana Tunnel."
  value       = one(cloudflare_zero_trust_tunnel_cloudflared.grafana[*].id)
}

output "cloudflare_tunnel_token_secret" {
  description = "Secrets Manager secret name; store the Grafana tunnel token as its secret value."
  value       = one(aws_secretsmanager_secret.cloudflare_tunnel_token[*].name)
}
