variable "table_name" { type = string }
variable "hash_key" { type = string }

variable "create_table" {
  description = "false no DR: a tabela já existe como réplica da global table criada no primário"
  type        = bool
  default     = true
}

variable "replica_regions" {
  description = "Regiões de réplica (global table). Vazio = tabela regional"
  type        = list(string)
  default     = []
}
