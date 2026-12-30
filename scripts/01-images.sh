#!/usr/bin/env bash
# Construit les images et les charge dans le nœud kind (équivalent de "minikube image load")
source "$(dirname "$0")/commun.sh"
docker build -q -t exam-kubernetes-backend:latest ./backend & b=$!
docker build -q -t exam-kubernetes-frontend:latest --build-arg VITE_API_BASE_URL="" ./frontend & f=$!
wait "$b" && wait "$f" || { echo "Échec du build"; exit 1; }
command kind load docker-image exam-kubernetes-backend:latest exam-kubernetes-frontend:latest --name "$CLUSTER"
