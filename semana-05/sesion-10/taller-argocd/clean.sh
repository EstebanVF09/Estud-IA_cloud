#!/usr/bin/env bash
set -euo pipefail

cluster="taller-gitops"
context="kind-${cluster}"

if [[ -t 1 ]]; then
  yellow=$'\033[33m'
  red=$'\033[31m'
  green=$'\033[32m'
  reset=$'\033[0m'
else
  yellow=""
  red=""
  green=""
  reset=""
fi

if ! kind get clusters 2>/dev/null | grep -qx "$cluster"; then
  printf '%sEl clúster %s no existe.%s\n' "$yellow" "$cluster" "$reset"
  exit 0
fi

if kubectl config use-context "$context"; then
  printf '%sEliminando Argo CD...%s\n' "$yellow" "$reset"
  kubectl -n argocd delete application taller-app --ignore-not-found --wait=false || true
  kubectl delete namespace argocd taller --ignore-not-found --wait=false || true
fi

printf '%sDestruyendo el clúster %s...%s\n' "$red" "$cluster" "$reset"
kind delete cluster --name "$cluster"
printf '%sClúster %s destruido.%s\n' "$green" "$cluster" "$reset"
