#!/usr/bin/env bash
# Evidência FinOps: lista recursos por tag obrigatória e aponta recursos sem a tag CostCenter.
# Uso: ./scripts/tags-evidence.sh [região]
set -euo pipefail
REGION="${1:-us-east-1}"

echo "== Recursos com Project=SolidaryTech em ${REGION} =="
aws resourcegroupstaggingapi get-resources --region "$REGION" \
  --tag-filters Key=Project,Values=SolidaryTech \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | sort > /tmp/tag_project.txt
wc -l < /tmp/tag_project.txt | xargs echo "total:"

for pair in "Environment=Production" "CostCenter=NGO-Core"; do
  KEY="${pair%%=*}"; VAL="${pair##*=}"
  aws resourcegroupstaggingapi get-resources --region "$REGION" \
    --tag-filters "Key=${KEY},Values=${VAL}" \
    --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | sort > "/tmp/tag_${KEY}.txt"
  echo "${KEY}=${VAL}: $(wc -l < /tmp/tag_${KEY}.txt) recursos"
  echo "  -> com Project mas SEM ${KEY}:"
  comm -23 /tmp/tag_project.txt "/tmp/tag_${KEY}.txt" | sed 's/^/     /'
done

echo
echo "== Detalhe (tabela) =="
aws resourcegroupstaggingapi get-resources --region "$REGION" \
  --tag-filters Key=Project,Values=SolidaryTech \
  --query 'ResourceTagMappingList[].{ARN:ResourceARN,CostCenter:Tags[?Key==`CostCenter`]|[0].Value,Env:Tags[?Key==`Environment`]|[0].Value}' \
  --output table
