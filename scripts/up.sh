#!/usr/bin/env bash
# One command: kind cluster -> image -> Istio -> namespace -> chart -> smoke check.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/common.sh

for tool in docker kind helm kubectl; do
  command -v "$tool" >/dev/null || { echo "missing required tool: $tool" >&2; exit 1; }
done

echo "==> kind cluster '$CLUSTER'"
if kind get clusters | grep -qx "$CLUSTER"; then
  echo "already exists, reusing"
else
  kind create cluster --name "$CLUSTER" --image "$KIND_NODE_IMAGE"
fi
use_ctx

echo "==> build image and load it into kind"
docker build -t "$IMAGE" app/
kind load docker-image "$IMAGE" --name "$CLUSTER"

echo "==> install Istio $ISTIO_VERSION (sidecar mode) via Helm"
helm repo add istio https://istio-release.storage.googleapis.com/charts --force-update >/dev/null
helm repo update istio >/dev/null
helm upgrade --install istio-base istio/base -n istio-system --create-namespace \
  --version "$ISTIO_VERSION" --wait
helm upgrade --install istiod istio/istiod -n istio-system \
  --version "$ISTIO_VERSION" --wait

echo "==> namespace '$NS' with sidecar injection"
kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
kubectl label namespace "$NS" istio-injection=enabled --overwrite

echo "==> install chart"
helm upgrade --install app chart/app -n "$NS" --wait

echo "==> smoke check (from inside the mesh)"
./scripts/check.sh

echo
echo "OK. Next: ./scripts/traffic.sh   (90/10 split)   ./scripts/mtls-check.sh   (strict mTLS)"
