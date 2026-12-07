variable "cluster_name" { type = string }
variable "service_name" { type = string }
variable "namespace" { type = string }
variable "oidc_provider_arn" { type = string }
variable "oidc_issuer_url" { type = string }

variable "policy_statements" {
  description = "Statements IAM (lista de objetos) com o mínimo privilégio do serviço"
  type        = any
}
