# SolidaryTech - atalhos de infraestrutura (Terraform)
# Pré-requisitos: terraform >= 1.10, aws cli (autenticada), kubectl
PRIMARY_REGION ?= us-east-1
DR_REGION      ?= us-west-2
ACCOUNT_ID     := $(shell aws sts get-caller-identity --query Account --output text 2>/dev/null)
BUCKET_PRIMARY  = solidarytech-tfstate-$(ACCOUNT_ID)-$(PRIMARY_REGION)
BUCKET_DR       = solidarytech-tfstate-$(ACCOUNT_ID)-$(DR_REGION)

.PHONY: help bootstrap init-primary plan-primary primary-up init-dr plan-dr dr-up dr-failover dr-down fmt validate scan tags-evidence

help:
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*##/ -/'

bootstrap: ## 1x: cria os buckets de state (primario e DR)
	cd bootstrap && terraform init && terraform apply -auto-approve

# ----------------------------- PRIMARIO ---------------------------------------
init-primary:
	terraform init -reconfigure \
		-backend-config="bucket=$(BUCKET_PRIMARY)" \
		-backend-config="key=prod/primary/terraform.tfstate" \
		-backend-config="region=$(PRIMARY_REGION)" \
		-backend-config="use_lockfile=true"

plan-primary: init-primary ## terraform plan do primario
	terraform plan -var-file=envs/primary.tfvars

primary-up: init-primary ## sobe o ambiente primario
	terraform apply -var-file=envs/primary.tfvars

# ----------------------------- DR (WARM STANDBY) ------------------------------
init-dr:
	terraform init -reconfigure \
		-backend-config="bucket=$(BUCKET_DR)" \
		-backend-config="key=prod/dr/terraform.tfstate" \
		-backend-config="region=$(DR_REGION)" \
		-backend-config="use_lockfile=true"

plan-dr: init-dr ## terraform plan do ambiente espelho
	terraform plan -var-file=envs/dr.tfvars

dr-up: init-dr ## UM COMANDO: levanta o ambiente espelho na regiao DR
	terraform apply -var-file=envs/dr.tfvars

dr-failover: init-dr ## failover: promove as replicas RDS do DR a instancias independentes
	terraform apply -var-file=envs/dr.tfvars -var promote_replicas=true

dr-down: init-dr ## derruba o ambiente espelho (economia)
	terraform destroy -var-file=envs/dr.tfvars

# ----------------------------- QUALIDADE / EVIDENCIAS -------------------------
fmt:
	terraform fmt -recursive

validate:
	terraform init -backend=false && terraform validate

scan: ## DevSecOps: scan de misconfiguration (Trivy)
	trivy config --severity HIGH,CRITICAL .

tags-evidence: ## evidencia FinOps: recursos por tag obrigatoria
	./scripts/tags-evidence.sh $(PRIMARY_REGION)
