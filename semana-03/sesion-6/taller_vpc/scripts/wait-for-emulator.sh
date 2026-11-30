#!/bin/sh
# Wait until the emulator health route answers with its own certificate.
set -eu

cd "$(dirname "$0")/.."

if [ -f .env ]; then
    set -a
    # shellcheck disable=SC1091
    . ./.env
    set +a
fi

PORT="${EMULATOR_PORT:-9297}"
CA="./.emulator/.aws/emulator/${PORT}/ca.pem"
URL="https://127.0.0.1:${PORT}/__admin/health"

i=0
while [ "$i" -lt 90 ]; do
    if [ -f "$CA" ] && curl -fsS --cacert "$CA" "$URL" >/dev/null 2>&1; then
        echo "emulator ready on ${URL}"
        exit 0
    fi
    i=$((i + 1))
    sleep 1
done

echo "emulator did not become ready on ${URL}" >&2
echo "last emulator logs:" >&2
docker compose logs --tail 40 emulator >&2 || true
exit 1
