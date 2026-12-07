output "repository_urls" {
  value = { for k, r in aws_ecr_repository.apps : k => r.repository_url }
}
