# Sourced by the other scripts. Every value can be overridden via env var.
CLUSTER="${CLUSTER:-demo}"
KIND_NODE_IMAGE="${KIND_NODE_IMAGE:-kindest/node:v1.31.2}"   # pinned: Istio supports a window of k8s versions
ISTIO_VERSION="${ISTIO_VERSION:-1.24.3}"
IMAGE="demo-app:local"
NS="app"
CLIENT="mesh-client"
SVC_URL="http://app.${NS}.svc.cluster.local"

use_ctx() { kubectl config use-context "kind-${CLUSTER}" >/dev/null; }

# A long-running pod inside the mesh (gets a sidecar because ns "app" is labelled).
# It reuses our own image, which already has python.
ensure_client() {
  kubectl -n "$NS" get deploy "$CLIENT" >/dev/null 2>&1 || \
    kubectl -n "$NS" create deployment "$CLIENT" --image="$IMAGE" -- sleep infinity >/dev/null
  kubectl -n "$NS" rollout status "deploy/$CLIENT" --timeout=120s >/dev/null
}

mesh_exec() { kubectl -n "$NS" exec -i "deploy/$CLIENT" -c demo-app -- "$@"; }
