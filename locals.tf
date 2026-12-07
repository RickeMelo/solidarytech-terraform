# ------------------------------------------------------------------------------
# FINOPS: política de tags obrigatória (aplicada via default_tags no provider
# e também repassada aos recursos que o default_tags não alcança, ex.: nós EC2).
# ------------------------------------------------------------------------------
locals {
  common_tags = {
    Project     = var.project     # SolidaryTech
    Environment = var.environment # Production
    CostCenter  = var.cost_center # NGO-Core
    ManagedBy   = "Terraform"
    DRRole      = var.is_dr ? "dr" : "primary"
  }

  azs                  = slice(data.aws_availability_zones.available.names, 0, var.az_count)
  public_subnets_cidr  = [for i in range(var.az_count) : cidrsubnet(var.vpc_cidr, 8, i + 1)]
  private_subnets_cidr = [for i in range(var.az_count) : cidrsubnet(var.vpc_cidr, 8, i + 10)]

  # Região(ões) para onde a primária replica dados continuamente (somente no stack primário)
  dr_replication_regions = (!var.is_dr && var.enable_dr_replication) ? [var.dr_region] : []

  # Com NAT -> nós em subnets privadas. Sem NAT (economia) -> nós em subnets públicas.
  node_subnet_ids = var.enable_nat_gateway ? module.vpc.private_subnet_ids : module.vpc.public_subnet_ids
}
