#!/usr/bin/env bash
# Proves STRICT mTLS: a pod WITHOUT a sidecar (namespace "default") must be rejected.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/common.sh
use_ctx

echo "Plaintext request from a non-mesh pod (namespace default) to $SVC_URL ..."
out=$(kubectl -n default run plain-client --rm -i --restart=Never \
  --image="$IMAGE" --image-pull-policy=Never --command -- python -c "
import urllib.request
try:
    urllib.request.urlopen('$SVC_URL/health', timeout=5)
    print('RESULT=ACCEPTED')
except Exception as e:
    print('RESULT=REJECTED', type(e).__name__)
" 2>&1 || true)
echo "$out"
echo "$out" | grep -q "RESULT=REJECTED" && echo "strict mTLS works: plaintext rejected" \
  || { echo "UNEXPECTED: plaintext was accepted" >&2; exit 1; }
