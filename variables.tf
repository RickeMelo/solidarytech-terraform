# ------------------------------ TAGS FINOPS -----------------------------------
variable "project" {
  type    = string
  default = "SolidaryTech"
}

variable "environment" {
  type    = string
  default = "Production"
}

variable "cost_center" {
  type    = string
  default = "NGO-Core"
}

# ------------------------------ REGIÕES / DR ----------------------------------
variable "aws_region" {
  description = "Região onde ESTE stack será criado (primária ou DR)"
  type        = string
  default     = "us-east-1"
}

variable "primary_region" {
  type    = string
  default = "us-east-1"
}

variable "dr_region" {
  type    = string
  default = "us-west-2"
}

variable "is_dr" {
  description = "true = stack do ambiente espelho (Warm Standby) na região DR"
  type        = bool
  default     = false
}

variable "enable_dr_replication" {
  description = "Stack primário: replica DynamoDB (global table), Secrets e ECR para a região DR"
  type        = bool
  default     = true
}

variable "promote_replicas" {
  description = "Failover: promove as réplicas RDS do DR a instâncias independentes"
  type        = bool
  default     = false
}

# ------------------------------ CLUSTER ---------------------------------------
variable "cluster_name" {
  type    = string
  default = "solidarytech-eks"
}

variable "cluster_version" {
  type    = string
  default = "1.36"
}

variable "namespace" {
  description = "Namespace K8s das aplicações (usado na trust policy do IRSA)"
  type        = string
  default     = "solidarytech"
}

variable "services" {
  type    = list(string)
  default = ["ngo-service", "donation-service", "volunteer-service"]
}

# ------------------------------ REDE ------------------------------------------
variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "az_count" {
  type    = number
  default = 2
}

variable "enable_nat_gateway" {
  description = "NAT único (custo fixo). false = nós em subnets públicas (mais barato, menos seguro)"
  type        = bool
  default     = true
}

# ------------------------------ NÓS (RIGHTSIZING) -----------------------------
variable "node_instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}

variable "node_capacity_type" {
  type    = string
  default = "ON_DEMAND"
}

variable "node_desired_size" {
  type    = number
  default = 3
}

variable "node_min_size" {
  type    = number
  default = 2
}

variable "node_max_size" {
  type    = number
  default = 5
}

# ------------------------------ BANCOS ----------------------------------------
variable "secret_prefix" {
  type    = string
  default = "solidarytech"
}

variable "secret_recovery_window_days" {
  description = "0 = apaga na hora (facilita destroy/recreate em laboratório); 7-30 em produção real"
  type        = number
  default     = 7
}

variable "rds_instances" {
  type = map(object({
    username          = string
    db_name           = string
    instance_class    = optional(string)
    allocated_storage = optional(number)
  }))
  default = {
    ngo = {
      username = "ngo_user"
      db_name  = "ngo_db"
    }
    donation = {
      username = "donation_user"
      db_name  = "donation_db"
    }
  }
}

variable "rds_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "rds_multi_az" {
  type    = bool
  default = false
}

variable "rds_backup_retention_days" {
  type    = number
  default = 7
}

variable "rds_deletion_protection" {
  type    = bool
  default = false
}

variable "rds_skip_final_snapshot" {
  type    = bool
  default = true
}

variable "volunteers_table_name" {
  type    = string
  default = "SolidaryTechVolunteers"
}

variable "donations_queue_name" {
  type    = string
  default = "solidary-donations"
}

# ------------------------------ GITOPS ----------------------------------------
variable "gitops_repo_url" {
  description = "Repositório com os manifestos K8s (ArgoCD)"
  type        = string
  default     = "https://github.com/CHANGE-ME/solidarytech-gitops.git"
}

variable "gitops_repo_path" {
  type    = string
  default = "k8s/overlays/primary"
}

variable "gitops_revision" {
  type    = string
  default = "main"
}

variable "enable_observability_stack" {
  description = "Instala kube-prometheus-stack (Prometheus + Grafana) via Helm"
  type        = bool
  default     = false
}

# ------------------------------ FINOPS ----------------------------------------
variable "budget_monthly_limit_usd" {
  type    = number
  default = 300
}

variable "budget_notification_email" {
  description = "Vazio = não cria o AWS Budget"
  type        = string
  default     = ""
}
