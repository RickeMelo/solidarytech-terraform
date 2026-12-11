# Todos os outputs dependem da guarda de teardown: quem consome a rede (EKS, RDS, SGs...)
# é destruído ANTES da guarda executar a limpeza de LBs/SGs órfãos do Kubernetes.
output "vpc_id" {
  value      = aws_vpc.main.id
  depends_on = [terraform_data.teardown_guard]
}

output "public_subnet_ids" {
  value      = aws_subnet.public[*].id
  depends_on = [terraform_data.teardown_guard]
}

output "private_subnet_ids" {
  value      = aws_subnet.private[*].id
  depends_on = [terraform_data.teardown_guard]
}
