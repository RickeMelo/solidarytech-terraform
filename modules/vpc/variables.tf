variable "name" { type = string }
variable "cluster_name" { type = string }
variable "vpc_cidr" { type = string }
variable "public_subnets_cidr" { type = list(string) }
variable "private_subnets_cidr" { type = list(string) }
variable "availability_zones" { type = list(string) }

variable "enable_nat_gateway" {
  type    = bool
  default = true
}
