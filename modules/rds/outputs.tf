output "endpoints" {
  value = { for k, db in aws_db_instance.postgres : k => db.endpoint }
}

output "arns" {
  value = { for k, db in aws_db_instance.postgres : k => db.arn }
}

output "host_parameter_names" {
  value = { for k, p in aws_ssm_parameter.host : k => p.name }
}

output "credentials_secret_names" {
  value = { for k, s in aws_secretsmanager_secret.credentials : k => s.name }
}
