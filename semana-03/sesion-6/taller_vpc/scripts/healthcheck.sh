#!/bin/sh
# Instructor check. A failing frontend probe is the workshop's starting state.
set -eu

cd "$(dirname "$0")/.."

if [ -f .env ]; then
    set -a
    # shellcheck disable=SC1091
    . ./.env
    set +a
fi

PORT="${EMULATOR_PORT:-9297}"
FRONTEND_PORT="${FRONTEND_PORT:-8080}"
BACKEND_PORT="${BACKEND_PORT:-8000}"
CA="./.emulator/.aws/emulator/${PORT}/ca.pem"

echo "emulator"
curl -fsS --cacert "$CA" "https://127.0.0.1:${PORT}/__admin/health"
echo
echo "backend"
curl -fsS "http://127.0.0.1:${BACKEND_PORT}/health"
echo
echo "frontend"
curl -fsS "http://127.0.0.1:${FRONTEND_PORT}/"
echo
