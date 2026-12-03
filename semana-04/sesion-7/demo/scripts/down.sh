#!/usr/bin/env bash
set -euo pipefail

kubectl delete namespace demo --ignore-not-found
echo "Namespace demo eliminado. El clúster de minikube sigue encendido."
echo "Para apagarlo: minikube stop"
