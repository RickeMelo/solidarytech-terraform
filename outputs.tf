output "region" {
  value = var.aws_region
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "common_tags" {
  description = "Tags FinOps aplicadas a todos os recursos (evidência para o relatório)"
  value       = local.common_tags
}

output "rds_endpoints" {
  value = module.rds.endpoints
}

output "rds_host_ssm_parameters" {
  description = "Parâmetros SSM com o host de cada banco (lidos pelo External Secrets)"
  value       = module.rds.host_parameter_names
}

output "rds_credentials_secrets" {
  value = module.rds.credentials_secret_names
}

output "sqs_queue_url" {
  value = module.sqs.queue_url
}

output "dynamodb_table_name" {
  value = module.dynamodb.table_name
}

output "ecr_repository_urls" {
  value = module.ecr.repository_urls
}

output "irsa_role_arns" {
  description = "Anote em cada ServiceAccount: eks.amazonaws.com/role-arn"
  value       = { for k, m in module.service_irsa : k => m.role_arn }
}

output "argocd_admin_password_cmd" {
  value = "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
}
