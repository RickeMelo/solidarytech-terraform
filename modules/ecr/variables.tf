variable "repository_names" { type = list(string) }

variable "create" {
  description = "false no DR: repositórios são criados pela replicação do registry"
  type        = bool
  default     = true
}

variable "replication_regions" {
  type    = list(string)
  default = []
}

variable "keep_last_images" {
  type    = number
  default = 20
}
