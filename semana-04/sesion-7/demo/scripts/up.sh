#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! minikube status >/dev/null 2>&1; then
  minikube start --driver=docker
fi

kubectl apply -f k8s/nginx.yaml
kubectl -n demo rollout status deployment/nginx --timeout=180s
kubectl -n demo get pods,svc
echo
echo "En otra terminal, deja corriendo: minikube tunnel"
echo "Luego: kubectl -n demo get svc nginx"
