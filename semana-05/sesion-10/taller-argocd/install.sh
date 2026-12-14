#!/usr/bin/env bash
set -euo pipefail

cluster="taller-gitops"

if ! kind get clusters | grep -qx "$cluster"; then
  kind create cluster --name "$cluster"
fi

kubectl config use-context "kind-${cluster}"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s

echo "Contraseña inicial de Argo CD:"
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d
echo
