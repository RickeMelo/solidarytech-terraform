variable "cluster_name" { type = string }
variable "aws_region" { type = string }
variable "external_secrets_role_arn" { type = string }
variable "cluster_autoscaler_role_arn" { type = string }

variable "app_namespace" { type = string }
variable "gitops_repo_url" { type = string }
variable "gitops_repo_path" { type = string }

variable "gitops_revision" {
  type    = string
  default = "main"
}

variable "enable_observability_stack" {
  type    = bool
  default = false
}
