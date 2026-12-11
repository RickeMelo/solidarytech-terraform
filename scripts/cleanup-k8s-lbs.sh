#!/usr/bin/env bash
# Executado automaticamente no `terraform destroy` (provisioner do módulo vpc).
# Remove o que o Kubernetes criou FORA do Terraform e que bloqueia IGW/NAT/subnets/VPC:
#   - load balancers (Classic, NLB, ALB) da VPC
#   - security groups "k8s-elb-*" que o cloud-controller deixa para trás
# Idempotente: se não há nada para remover, termina em segundos.
set -uo pipefail

VPC_ID="${1:?uso: cleanup-k8s-lbs.sh <vpc-id> <region>}"
REGION="${2:?uso: cleanup-k8s-lbs.sh <vpc-id> <region>}"
GRACE="${GRACE_SECONDS:-90}"      # tempo para o cloud-controller apagar o LB sozinho
MAX_WAIT="${MAX_WAIT_SECONDS:-600}"

log() { echo "[cleanup-k8s-lbs] $*"; }
command -v aws >/dev/null 2>&1 || { log "aws CLI não encontrado no PATH"; exit 1; }

classic_lbs() {
  aws elb describe-load-balancers --region "$REGION" \
    --query "LoadBalancerDescriptions[?VPCId=='${VPC_ID}'].LoadBalancerName" --output text 2>/dev/null
}
v2_lbs() {
  aws elbv2 describe-load-balancers --region "$REGION" \
    --query "LoadBalancers[?VpcId=='${VPC_ID}'].LoadBalancerArn" --output text 2>/dev/null
}
remaining_lbs() { echo "$(classic_lbs) $(v2_lbs)" | wc -w | tr -d ' '; }
elb_enis() {
  aws ec2 describe-network-interfaces --region "$REGION" \
    --filters "Name=vpc-id,Values=${VPC_ID}" "Name=description,Values=ELB *" \
    --query 'length(NetworkInterfaces)' --output text 2>/dev/null
}
k8s_sgs() {
  aws ec2 describe-security-groups --region "$REGION" \
    --filters "Name=vpc-id,Values=${VPC_ID}" \
    --query "SecurityGroups[?starts_with(GroupName,'k8s-elb-')].GroupId" --output text 2>/dev/null
}

# 1) Dá um tempo para o Kubernetes remover os LBs sozinho (Helm acabou de desinstalar o ingress)
log "VPC ${VPC_ID} (${REGION}): aguardando LBs do Kubernetes saírem (até ${GRACE}s)..."
waited=0
while [ "$(remaining_lbs)" -gt 0 ] && [ "$waited" -lt "$GRACE" ]; do
  sleep 10; waited=$((waited + 10))
done

# 2) O que sobrou é órfão: remove
for name in $(classic_lbs); do
  log "removendo Classic LB ${name}"
  aws elb delete-load-balancer --region "$REGION" --load-balancer-name "$name"
done
for arn in $(v2_lbs); do
  log "removendo LB ${arn}"
  aws elbv2 delete-load-balancer --region "$REGION" --load-balancer-arn "$arn"
done

# 3) Espera as interfaces de rede (com IP público) do ELB desaparecerem
waited=0
while [ "$waited" -lt "$MAX_WAIT" ]; do
  n="$(elb_enis)"
  [ "$n" = "0" ] && break
  log "aguardando ${n:-?} interface(s) de ELB desaparecerem..."
  sleep 10; waited=$((waited + 10))
done

# 4) Remove security groups k8s-elb-* (com retry: dependem das ENIs acima)
for attempt in $(seq 1 20); do
  sgs="$(k8s_sgs)"
  [ -z "$sgs" ] && break
  for sg in $sgs; do
    log "removendo security group ${sg}"
    aws ec2 delete-security-group --region "$REGION" --group-id "$sg" >/dev/null 2>&1 || true
  done
  sleep 15
done

# 5) Verificação final: se algo restou, falha com mensagem clara (o destroy pode ser repetido)
if [ "$(remaining_lbs)" -gt 0 ] || [ -n "$(k8s_sgs)" ] || [ "$(elb_enis)" != "0" ]; then
  log "ERRO: ainda existem recursos do Kubernetes na VPC ${VPC_ID}. Rode o destroy novamente."
  exit 1
fi
log "VPC limpa."
