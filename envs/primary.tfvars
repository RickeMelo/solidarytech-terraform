# Ambiente PRIMÁRIO (produção)
aws_region     = "us-east-1"
primary_region = "us-east-1"
dr_region      = "us-west-2"
is_dr          = false

cluster_name = "solidarytech-eks"
vpc_cidr     = "10.0.0.0/16"

# Teste no plano gratuito: t3.small (2 vCPU, 2 GiB, ~11 pods por nó).
# Por isso são 4 nós; o cluster-autoscaler pode chegar a 6.
node_instance_types = ["t3.small"]
node_desired_size   = 4
node_min_size       = 2
node_max_size       = 6

# Temporário: a criação da réplica do DynamoDB em us-west-2 falhou nesta conta.
# Reative depois que o primário estiver de pé.
enable_dr_replication = false

rds_multi_az              = false # true em produção real (dobra o custo do RDS)
rds_backup_retention_days = 1     # plano gratuito limita a retenção de backup
rds_deletion_protection   = false
rds_skip_final_snapshot   = true

secret_recovery_window_days = 0 # laboratório; use 7+ em produção real

gitops_repo_url  = "https://github.com/CHANGE-ME/solidarytech-gitops.git"
gitops_repo_path = "k8s/overlays/primary"

budget_monthly_limit_usd  = 300
budget_notification_email = "" # preencha para criar o AWS Budget