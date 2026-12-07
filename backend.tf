terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
  }

  # Backend PARCIAL: bucket/key/region são injetados no `terraform init`
  # (veja o Makefile: `make init-primary` / `make init-dr`).
  # O state do DR fica em um bucket na região DR, para sobreviver à queda da região primária.
  backend "s3" {}
}
