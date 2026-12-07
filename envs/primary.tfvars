# Ambiente PRIMÁRIO (produção)
aws_region     = "us-east-1"
primary_region = "us-east-1"
dr_region      = "us-west-2"
is_dr          = false

cluster_name = "solidarytech-eks"
vpc_cidr     = "10.0.0.0/16"

# Rightsizing: poucos nós médios no lugar de muitos t3.micro
node_instance_types = ["t3.medium"]
node_desired_size   = 3
node_min_size       = 2
node_max_size       = 5

enable_dr_replication = true # DynamoDB global table + Secrets + ECR replicados para a região DR

rds_multi_az            = false # true em produção real (dobra o custo do RDS)
rds_deletion_protection = false
rds_skip_final_snapshot = true

secret_recovery_window_days = 0 # laboratório; use 7+ em produção real

gitops_repo_url  = "https://github.com/CHANGE-ME/solidarytech-gitops.git"
gitops_repo_path = "k8s/overlays/primary"

budget_monthly_limit_usd  = 300
budget_notification_email = "" # preencha para criar o AWS Budget
