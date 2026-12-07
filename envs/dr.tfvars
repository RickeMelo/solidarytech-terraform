# Ambiente ESPELHO (Warm Standby) na região DR
# Subir: make dr-up   (= terraform apply -var-file=envs/dr.tfvars)
aws_region     = "us-west-2"
primary_region = "us-east-1"
dr_region      = "us-west-2"
is_dr          = true

cluster_name = "solidarytech-eks-dr" # nomes de IAM são globais: precisa ser diferente do primário
vpc_cidr     = "10.1.0.0/16"         # não sobrepõe o primário (permite peering futuro)

# Standby enxuto; o cluster-autoscaler / este arquivo escalam no failover
node_instance_types = ["t3.medium"]
node_desired_size   = 2
node_min_size       = 2
node_max_size       = 5

enable_nat_gateway    = false # economia no standby (nós em subnets públicas)
enable_dr_replication = false # replicação é configurada pelo stack primário

secret_recovery_window_days = 0

gitops_repo_url  = "https://github.com/CHANGE-ME/solidarytech-gitops.git"
gitops_repo_path = "k8s/overlays/dr"
