# Stack de bootstrap: cria os 2 buckets de state (primário e DR). Roda uma única vez, com state local.
terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "primary_region" {
  type    = string
  default = "us-east-1"
}

variable "dr_region" {
  type    = string
  default = "us-west-2"
}

locals {
  common_tags = {
    Project     = "SolidaryTech"
    Environment = "Production"
    CostCenter  = "NGO-Core"
    ManagedBy   = "Terraform"
  }
}

provider "aws" {
  region = var.primary_region
  default_tags {
    tags = local.common_tags
  }
}

provider "aws" {
  alias  = "dr"
  region = var.dr_region
  default_tags {
    tags = local.common_tags
  }
}

data "aws_caller_identity" "current" {}

module "state_primary" {
  source      = "./state-bucket"
  bucket_name = "solidarytech-tfstate-${data.aws_caller_identity.current.account_id}-${var.primary_region}"
}

# State do DR em bucket NA REGIÃO DR: continua acessível se a região primária cair
module "state_dr" {
  source      = "./state-bucket"
  bucket_name = "solidarytech-tfstate-${data.aws_caller_identity.current.account_id}-${var.dr_region}"

  providers = {
    aws = aws.dr
  }
}

output "state_buckets" {
  value = {
    primary = module.state_primary.bucket
    dr      = module.state_dr.bucket
  }
}
