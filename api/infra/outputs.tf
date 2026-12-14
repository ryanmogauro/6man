output "api_url" {
  description = "Base URL for the iOS client's BIRD_API_BASE_URL / BirdAPIBaseURL."
  value       = "https://${var.api_hostname}"
}

output "alb_dns_name" {
  description = "Point api_hostname here with a CNAME if the domain's DNS is not in Route 53."
  value       = aws_lb.api.dns_name
}

output "acm_validation_record" {
  description = "DNS record proving you own api_hostname. Terraform adds this itself when route53_zone_id is set; otherwise add it at your registrar."
  value = {
    for option in aws_acm_certificate.api.domain_validation_options :
    option.domain_name => {
      name  = option.resource_record_name
      type  = option.resource_record_type
      value = option.resource_record_value
    }
  }
}

output "ecr_repository_url" {
  description = "Push target for the deploy workflow and for the first manual push."
  value       = aws_ecr_repository.api.repository_url
}

output "github_deploy_role_arn" {
  description = "Goes into .github/workflows/deploy.yml as AWS_ROLE_ARN. Not a secret: it is useless without a token from the right repository and branch."
  value       = aws_iam_role.github_deploy.arn
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "ecs_service_name" {
  value = aws_ecs_service.api.name
}

output "log_group" {
  description = "aws logs tail <this> --follow"
  value       = aws_cloudwatch_log_group.api.name
}
