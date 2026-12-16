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

if [[ -t 1 ]]; then
  green=$'\033[32m'
  reset=$'\033[0m'
else
  green=""
  reset=""
fi

password="$(
  kubectl -n argocd get secret argocd-initial-admin-secret \
    -o jsonpath="{.data.password}" | base64 -d
)"
printf '%sContraseña inicial de Argo CD: %s%s\n' "$green" "$password" "$reset"
