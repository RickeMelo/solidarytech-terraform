variable "name_prefix" { type = string }
variable "secret_prefix" { type = string }
variable "vpc_id" { type = string }
variable "subnet_ids" { type = list(string) }
variable "eks_security_group_id" { type = string }

variable "instances" {
  type = map(object({
    username          = string
    db_name           = string
    instance_class    = optional(string)
    allocated_storage = optional(number)
  }))
}

variable "instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "allocated_storage" {
  type    = number
  default = 20
}

variable "engine_version" {
  type    = string
  default = "15"
}

variable "multi_az" {
  type    = bool
  default = false
}

variable "backup_retention_period" {
  type    = number
  default = 7
}

variable "deletion_protection" {
  type    = bool
  default = false
}

variable "skip_final_snapshot" {
  type    = bool
  default = true
}

variable "secret_recovery_window_days" {
  type    = number
  default = 7
}

variable "secret_replica_regions" {
  description = "Regiões para onde replicar o secret de credenciais (Secrets Manager multi-region)"
  type        = list(string)
  default     = []
}

variable "replica_source_region" {
  description = "Se preenchida, este stack cria READ REPLICAS cross-region a partir dessa região (modo DR)"
  type        = string
  default     = ""
}

variable "promote_replicas" {
  description = "Failover: remove replicate_source_db e promove as réplicas a instâncias standalone"
  type        = bool
  default     = false
}
