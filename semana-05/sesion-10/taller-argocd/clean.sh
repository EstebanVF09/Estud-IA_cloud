#!/usr/bin/env bash
set -euo pipefail

cluster="taller-gitops"
context="kind-${cluster}"

if ! kind get clusters 2>/dev/null | grep -qx "$cluster"; then
  echo "El clúster ${cluster} no existe."
  exit 0
fi

if kubectl config use-context "$context"; then
  echo "Eliminando Argo CD..."
  kubectl -n argocd delete application taller-app --ignore-not-found --wait=false || true
  kubectl delete namespace argocd taller --ignore-not-found --wait=false || true
fi

echo "Destruyendo el clúster ${cluster}..."
kind delete cluster --name "$cluster"
