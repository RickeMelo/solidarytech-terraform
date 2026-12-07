variable "cluster_name" { type = string }
variable "cluster_version" { type = string }
variable "subnet_ids" { type = list(string) }
variable "cluster_role_arn" { type = string }
variable "node_role_arn" { type = string }
variable "instance_types" { type = list(string) }
variable "desired_size" { type = number }
variable "min_size" { type = number }
variable "max_size" { type = number }

variable "capacity_type" {
  type    = string
  default = "ON_DEMAND"
}

variable "endpoint_public_access" {
  type    = bool
  default = true
}

variable "tags" {
  description = "Tags FinOps propagadas ao node group (ASG e instâncias EC2)"
  type        = map(string)
  default     = {}
}
