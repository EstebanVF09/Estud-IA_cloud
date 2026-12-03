#!/usr/bin/env bash
set -euo pipefail

echo "Pods"
kubectl -n demo get pods -o wide
echo
echo "Service"
kubectl -n demo get svc nginx
echo
echo "Endpoints"
kubectl -n demo get endpoints nginx
