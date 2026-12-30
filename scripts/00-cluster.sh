#!/usr/bin/env bash
# Crée le cluster kind (ports 80 et 443 publiés sur la machine)
source "$(dirname "$0")/commun.sh"
if command kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
  echo "Le cluster $CLUSTER existe déjà"
  command kind export kubeconfig --name "$CLUSTER" || exit 1   # rétablit le contexte kubectl
else
  command kind create cluster --name "$CLUSTER" --config kind/cluster.yaml --wait 120s || exit 1
fi
kubectl get nodes
