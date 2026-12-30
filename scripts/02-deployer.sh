#!/usr/bin/env bash
# Déploiement complet avec Terraform
#   1. terraform/01-plateforme : charts Helm, base de données, application, monitoring, logs
#   2. terraform/02-vault      : moteurs Vault, puis objets Kubernetes qui en dépendent
source "$(dirname "$0")/commun.sh"
exiger_cle
TF="${TF:-terraform}"
export TF_VAR_kube_context="$CTX" TF_IN_AUTOMATION=1

appliquer() { "$TF" -chdir="terraform/$1" init -input=false && "$TF" -chdir="terraform/$1" apply -input=false -auto-approve; }

appliquer 01-plateforme || exit 1
echo ">> Attente de la base, de la table items et de Vault"
kubectl -n todolist wait --for=condition=complete job/init-db --timeout=600s || exit 1
kubectl -n vault wait --for=condition=Ready pod/vault-0 --timeout=300s || exit 1

redirige vault vault 8200 8200 || exit 1
appliquer 02-vault || exit 1
bash scripts/03-index-pattern.sh
