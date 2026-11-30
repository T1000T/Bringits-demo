#!/usr/bin/env bash
# Sends N (default 100) requests from a pod inside the mesh; prints count per version.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/common.sh
N="${N:-100}"
use_ctx
ensure_client

echo "Sending $N requests from pod '$CLIENT' to $SVC_URL/ ..."
mesh_exec python - "$N" <<'PY' | sort | uniq -c | awk '{printf "%s: %s\n", $2, $1}'
import json, sys, urllib.request
for _ in range(int(sys.argv[1])):
    with urllib.request.urlopen("http://app.app.svc.cluster.local/", timeout=5) as r:
        print(json.load(r)["version"])
PY
