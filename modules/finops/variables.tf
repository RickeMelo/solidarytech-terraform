variable "project" { type = string }
variable "monthly_limit_usd" { type = number }

variable "notification_email" {
  description = "Vazio = não cria o budget"
  type        = string
  default     = ""
}
