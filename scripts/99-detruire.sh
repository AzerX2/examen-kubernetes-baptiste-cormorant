#!/usr/bin/env bash
# Supprime le cluster de l'examen et l'état Terraform local
source "$(dirname "$0")/commun.sh"
command kind delete cluster --name "$CLUSTER" || exit 1   # échec : on garde l'état Terraform
rm -f terraform/*/terraform.tfstate terraform/*/terraform.tfstate.backup
