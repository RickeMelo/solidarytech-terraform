data "aws_caller_identity" "current" {}

locals {
  is_replica = var.replica_source_region != ""
  suffix     = local.is_replica ? "-dr" : ""

  # Credenciais só são geradas no primário; no DR o secret chega por replicação multi-region
  credential_instances = local.is_replica ? {} : var.instances
}

# KMS da região destino (réplica cross-region criptografada exige kms_key_id local)
data "aws_kms_key" "rds" {
  count  = local.is_replica ? 1 : 0
  key_id = "alias/aws/rds"
}

# ------------------------------------------------------------------------------
# Credenciais (somente primário)
# ------------------------------------------------------------------------------
resource "random_password" "master" {
  for_each = local.credential_instances

  length           = 16
  special          = true
  override_special = "-_" # sem @ / " ou espaço: seguro dentro da DATABASE_URL
}

resource "aws_secretsmanager_secret" "credentials" {
  for_each = local.credential_instances

  name                    = "${var.secret_prefix}/rds-${each.key}"
  recovery_window_in_days = var.secret_recovery_window_days

  dynamic "replica" {
    for_each = var.secret_replica_regions
    content {
      region = replica.value
    }
  }
}

resource "aws_secretsmanager_secret_version" "credentials" {
  for_each = local.credential_instances

  secret_id = aws_secretsmanager_secret.credentials[each.key].id
  secret_string = jsonencode({
    username = each.value.username
    password = random_password.master[each.key].result
    db_name  = each.value.db_name
    engine   = "postgres"
    port     = 5432
  })
}

# ------------------------------------------------------------------------------
# Rede / segurança
# ------------------------------------------------------------------------------
resource "aws_db_subnet_group" "main" {
  name       = "${var.name_prefix}-db-subnet-group"
  subnet_ids = var.subnet_ids
}

resource "aws_security_group" "rds" {
  name        = "${var.name_prefix}-rds-sg"
  description = "PostgreSQL acessivel apenas pelo cluster EKS"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL a partir dos nos do EKS"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.eks_security_group_id]
  }

  egress {
    description = "Saida"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ------------------------------------------------------------------------------
# Instâncias (primário) ou Read Replicas cross-region (DR)
# ------------------------------------------------------------------------------
resource "aws_db_instance" "postgres" {
  for_each = var.instances

  identifier     = "${var.name_prefix}-${each.key}${local.suffix}"
  instance_class = coalesce(each.value.instance_class, var.instance_class)

  engine            = local.is_replica ? null : "postgres"
  engine_version    = local.is_replica ? null : var.engine_version
  allocated_storage = local.is_replica ? null : coalesce(each.value.allocated_storage, var.allocated_storage)
  db_name           = local.is_replica ? null : each.value.db_name
  username          = local.is_replica ? null : each.value.username
  password          = try(random_password.master[each.key].result, null)

  # Remover replicate_source_db promove a réplica (failover via Terraform)
  replicate_source_db = (local.is_replica && !var.promote_replicas) ? "arn:aws:rds:${var.replica_source_region}:${data.aws_caller_identity.current.account_id}:db:${var.name_prefix}-${each.key}" : null

  storage_encrypted = true
  kms_key_id        = try(data.aws_kms_key.rds[0].arn, null)

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false

  multi_az                = var.multi_az
  backup_retention_period = var.backup_retention_period
  deletion_protection     = var.deletion_protection
  copy_tags_to_snapshot   = true

  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name_prefix}-${each.key}${local.suffix}-final"
}

# Host publicado em SSM (por região) -> o External Secrets monta a DATABASE_URL
# sem depender de host fixo, o que torna o DR transparente para as aplicações.
resource "aws_ssm_parameter" "host" {
  for_each = var.instances

  name  = "/${var.secret_prefix}/rds/${each.key}/host"
  type  = "String"
  value = aws_db_instance.postgres[each.key].address
}
