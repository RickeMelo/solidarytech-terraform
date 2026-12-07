data "aws_caller_identity" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

# 1. Rede (VPC, subnets públicas/privadas, NAT opcional, VPC endpoints S3/DynamoDB)
module "vpc" {
  source = "./modules/vpc"

  name                 = var.cluster_name
  cluster_name         = var.cluster_name
  vpc_cidr             = var.vpc_cidr
  public_subnets_cidr  = local.public_subnets_cidr
  private_subnets_cidr = local.private_subnets_cidr
  availability_zones   = local.azs
  enable_nat_gateway   = var.enable_nat_gateway
}

# 2. IAM (roles do cluster e dos nós)
module "iam" {
  source = "./modules/iam"

  cluster_name  = var.cluster_name
  aws_region    = var.aws_region
  secret_prefix = var.secret_prefix
}

# 3. Kubernetes (EKS + node group + add-ons)
module "eks" {
  source = "./modules/eks"

  cluster_name     = var.cluster_name
  cluster_version  = var.cluster_version
  subnet_ids       = local.node_subnet_ids
  cluster_role_arn = module.iam.eks_cluster_role_arn
  node_role_arn    = module.iam.eks_node_role_arn

  instance_types = var.node_instance_types
  capacity_type  = var.node_capacity_type
  desired_size   = var.node_desired_size
  min_size       = var.node_min_size
  max_size       = var.node_max_size

  # Tags propagadas para ASG/EC2 dos nós (default_tags não alcança as instâncias)
  tags = local.common_tags
}

# 4. Bancos relacionais: ngo_db e donation_db (no DR viram réplicas cross-region)
module "rds" {
  source = "./modules/rds"

  name_prefix           = "solidary"
  secret_prefix         = var.secret_prefix
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.private_subnet_ids
  eks_security_group_id = module.eks.cluster_security_group_id

  instances               = var.rds_instances
  instance_class          = var.rds_instance_class
  multi_az                = var.rds_multi_az
  backup_retention_period = var.rds_backup_retention_days
  deletion_protection     = var.rds_deletion_protection
  skip_final_snapshot     = var.rds_skip_final_snapshot

  secret_recovery_window_days = var.secret_recovery_window_days
  secret_replica_regions      = local.dr_replication_regions

  replica_source_region = var.is_dr ? var.primary_region : ""
  promote_replicas      = var.promote_replicas
}

# 5. Mensageria (SQS + DLQ) - donation-service publica eventos
module "sqs" {
  source = "./modules/sqs"

  queue_name = var.donations_queue_name
}

# 6. NoSQL (DynamoDB) - volunteer-service. Global table para o DR.
module "dynamodb" {
  source = "./modules/dynamodb"

  create_table    = !var.is_dr # no DR a tabela já existe como réplica da global table
  table_name      = var.volunteers_table_name
  hash_key        = "volunteer_id"
  replica_regions = local.dr_replication_regions
}

# 7. ECR (no DR as imagens chegam por replicação do registry)
module "ecr" {
  source = "./modules/ecr"

  create              = !var.is_dr
  repository_names    = var.services
  replication_regions = local.dr_replication_regions
}

# 8. IRSA: permissões mínimas por serviço (ngo-service só usa RDS, sem acesso AWS direto)
locals {
  service_irsa_policies = {
    "donation-service" = [{
      Effect   = "Allow"
      Action   = ["sqs:SendMessage", "sqs:GetQueueAttributes"]
      Resource = [module.sqs.queue_arn]
    }]
    "volunteer-service" = [{
      Effect   = "Allow"
      Action   = ["dynamodb:PutItem", "dynamodb:GetItem", "dynamodb:Query", "dynamodb:Scan"]
      Resource = [module.dynamodb.table_arn]
    }]
  }
}

module "service_irsa" {
  source   = "./modules/service-irsa"
  for_each = local.service_irsa_policies

  cluster_name      = var.cluster_name
  service_name      = each.key
  namespace         = var.namespace
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer_url   = module.eks.oidc_issuer_url
  policy_statements = each.value
}

module "external_secrets" {
  source = "./modules/external-secrets"

  cluster_name      = var.cluster_name
  aws_region        = var.aws_region
  secret_prefix     = var.secret_prefix
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer_url   = module.eks.oidc_issuer_url
}

module "cluster_autoscaler" {
  source = "./modules/cluster-autoscaler"

  cluster_name      = var.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer_url   = module.eks.oidc_issuer_url
}

# 9. Plataforma no cluster via Helm: ingress, ArgoCD (+ Application GitOps), ESO, metrics-server, autoscaler
module "helm" {
  source = "./modules/helm"

  cluster_name                = var.cluster_name
  aws_region                  = var.aws_region
  external_secrets_role_arn   = module.external_secrets.role_arn
  cluster_autoscaler_role_arn = module.cluster_autoscaler.role_arn

  app_namespace              = var.namespace
  gitops_repo_url            = var.gitops_repo_url
  gitops_repo_path           = var.gitops_repo_path
  gitops_revision            = var.gitops_revision
  enable_observability_stack = var.enable_observability_stack

  depends_on = [
    module.eks,
    module.external_secrets,
    module.cluster_autoscaler
  ]
}

# 10. FinOps: AWS Budget filtrado pela tag Project (somente no primário)
module "finops" {
  source = "./modules/finops"

  count = var.is_dr ? 0 : 1

  project            = var.project
  monthly_limit_usd  = var.budget_monthly_limit_usd
  notification_email = var.budget_notification_email
}
