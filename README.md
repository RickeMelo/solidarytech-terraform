# SolidaryTech — Infraestrutura como Código (Terraform / AWS)

Infra 100% via Terraform para os 3 microsserviços do Hackathon Fase 5:

| Serviço | Dependências de infra | Porta |
|---|---|---|
| `ngo-service` | PostgreSQL (`ngo_db`) | 8081 |
| `donation-service` (hot path) | PostgreSQL (`donation_db`) + SQS | 8082 |
| `volunteer-service` | DynamoDB (`SolidaryTechVolunteers`, PK `volunteer_id`) | 8083 |

## Arquitetura

```
 PRIMARIO (us-east-1)                                   DR / WARM STANDBY (us-west-2)
 VPC 10.0.0.0/16                                        VPC 10.1.0.0/16
  ├─ EKS (t3.medium x3) + ArgoCD + ESO + autoscaler      ├─ EKS (t3.medium x2) + ArgoCD + ESO + autoscaler
  ├─ RDS ngo / donation  ──── read replica cross-region ─►├─ RDS ngo-dr / donation-dr (réplicas)
  ├─ DynamoDB (global table) ◄──────── replicação ───────►├─ réplica da tabela
  ├─ Secrets Manager (multi-region) ───────────────────► ├─ réplica dos secrets
  ├─ ECR ─────────── replicação de registry ─────────────►├─ imagens replicadas
  └─ SQS + DLQ                                           └─ SQS + DLQ (próprios)
```

## Estrutura

```
backend.tf  providers.tf  locals.tf  variables.tf  main.tf  outputs.tf
envs/primary.tfvars   envs/dr.tfvars        # <- a diferença entre os ambientes é só isso
bootstrap/                                  # buckets de state (primário e DR)
modules/ vpc | iam | eks | rds | sqs | dynamodb | ecr | service-irsa
         external-secrets | cluster-autoscaler | helm | finops
scripts/tags-evidence.sh                    # evidência FinOps
.github/workflows/terraform.yml             # fmt, validate, Trivy, plan
Makefile
```

## FinOps — política de tags

Definida **uma vez** em `locals.tf` e aplicada por `default_tags` no provider `aws`:

| Tag | Valor |
|---|---|
| `Project` | `SolidaryTech` |
| `Environment` | `Production` |
| `CostCenter` | `NGO-Core` |
| `ManagedBy` | `Terraform` |
| `DRRole` | `primary` ou `dr` |

O `default_tags` não alcança as instâncias EC2 dos nós; por isso `local.common_tags` também é passado ao
node group (`tags = var.tags`), que propaga para o ASG e as instâncias.

Evidência: `make tags-evidence` (lista recursos por tag e aponta os que têm `Project` mas não têm `CostCenter`).
Para o Cost Explorer/Budgets filtrarem por tag, ative `Project`, `Environment` e `CostCenter` como
*cost allocation tags* em Billing (leva até 24h).

Alavancas de custo já no código: nós `t3.medium` em vez de 11 `t3.micro` (rightsizing), NAT único,
VPC endpoints gratuitos de S3/DynamoDB (tráfego não passa pelo NAT), DynamoDB on-demand, lifecycle do ECR,
ArgoCD sem Dex/Notifications, ElastiCache removido (os serviços não usam Redis), AWS Budget por tag.

## Como subir

```bash
make bootstrap        # 1x: buckets de state
make primary-up       # ambiente primário
make dr-up            # ambiente espelho em outra região — UM comando
```

Antes: edite `gitops_repo_url` nos `envs/*.tfvars` e (opcional) `budget_notification_email`.
Precisa de `aws` CLI no PATH (o provider Helm autentica com `aws eks get-token`).

Ordem importa: **primário primeiro** (ele cria a global table, os secrets replicados e a replicação do ECR
que o DR consome). Depois de `dr-up`, as imagens só são replicadas para pushes posteriores à configuração:
rode o pipeline do CI/CD uma vez após o `primary-up`.

## Disaster Recovery (Opção B — Warm Standby)

- **Dados replicados continuamente:** RDS (read replica cross-region), DynamoDB (global table), Secrets Manager
  (multi-region), ECR (replicação de registry).
- **Compute em standby:** EKS do DR já provisionado com 2 nós; ArgoCD aponta para `k8s/overlays/dr`.
- **Estado do Terraform do DR** fica em bucket na região DR, acessível mesmo com a primária fora.
- **Failover:** `make dr-failover` (promove as réplicas RDS removendo `replicate_source_db`), depois escale os nós
  (`node_desired_size` no `dr.tfvars`) e aponte o DNS/ingress para o LB do DR.
- **Desligar o espelho:** `make dr-down`.

O RPO do `donation_db` é o lag da réplica (normalmente segundos a poucos minutos). O RTO é dominado pela
promoção da réplica + escala de nós + troca de DNS. Meça os dois valores reais na demo e use no PCN.
SQS não é replicada: eventos em voo na primária podem se perder (o código atual só publica, não consome).

## Integração com GitOps (o que o time de manifestos precisa saber)

- Namespace: `solidarytech`. ServiceAccounts: `donation-service` e `volunteer-service`, anotadas com os ARNs de
  `terraform output irsa_role_arns` (`eks.amazonaws.com/role-arn`). O `ngo-service` não acessa a AWS diretamente.
- `AWS_SQS_URL` = `terraform output sqs_queue_url`; `AWS_DYNAMODB_TABLE` = `SolidaryTechVolunteers`;
  `AWS_REGION` = região do cluster (use overlays `primary` e `dr`).
- `DATABASE_URL` é montada pelo External Secrets a partir de duas fontes: credenciais (Secrets Manager
  `solidarytech/rds-<svc>`) e host (SSM `/solidarytech/rds/<svc>/host`, um por região). Exemplo (`donation`):

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata: { name: donation-db, namespace: solidarytech }
spec:
  refreshInterval: 1h
  secretStoreRef: { kind: ClusterSecretStore, name: aws-secrets }   # provider SecretsManager
  target:
    name: donation-db
    template:
      data:
        DATABASE_URL: "postgres://{{ .username }}:{{ .password }}@{{ .host }}:5432/{{ .db_name }}"
  data:
    - { secretKey: username, remoteRef: { key: solidarytech/rds-donation, property: username } }
    - { secretKey: password, remoteRef: { key: solidarytech/rds-donation, property: password } }
    - { secretKey: db_name,  remoteRef: { key: solidarytech/rds-donation, property: db_name } }
    # host: use um segundo ClusterSecretStore (provider ParameterStore) para /solidarytech/rds/donation/host
```

- O `init.sql` de cada serviço não é aplicado pelo Terraform: rode como Job de migration (existe a role
  `migration_role_arn` para isso).

## Status de validação

Este código **não foi executado** (sem `terraform` no ambiente de escrita). Rode antes de usar:
`make fmt && make validate && make plan-primary`. Pontos que merecem atenção no primeiro `plan`:
versão `1.36` do EKS disponível na sua região/conta, e permissões da sua conta (se for AWS Academy,
criação de IAM/OIDC e cross-region podem ser restritas).
