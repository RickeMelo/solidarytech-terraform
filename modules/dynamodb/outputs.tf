output "table_name" {
  value = var.table_name
}

# ARN montado pelo nome: funciona no primário e no DR (onde a tabela é só réplica)
output "table_arn" {
  value = "arn:aws:dynamodb:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:table/${var.table_name}"
}
