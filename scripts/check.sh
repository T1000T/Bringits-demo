#!/usr/bin/env bash
# Verifies the service answers on /health and /metrics, called from a meshed pod.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/common.sh
use_ctx
ensure_client

for path in health metrics; do
  echo "--- GET /$path"
  mesh_exec python -c "
import sys, urllib.request
print(urllib.request.urlopen('$SVC_URL/$path', timeout=5).read().decode(), end='')
"
done
echo "--- service answers"
