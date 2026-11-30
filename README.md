# Istio traffic-split demo on kind

A tiny Python service (`/`, `/health`, `/metrics`) deployed twice (`app-v1`, `app-v2`)
in an Istio sidecar mesh on a local kind cluster: 90/10 traffic split and strict mTLS.

## Prerequisites

Docker (running), [kind](https://kind.sigs.k8s.io/), [Helm](https://helm.sh/) 3, kubectl, bash, make (optional).
Internet access is needed (Istio charts, base images). Nothing paid, no secrets or keys anywhere.

## Run from scratch

```bash
make up          # or: ./scripts/up.sh
```

This will: create a kind cluster, build the image and load it into kind, install Istio
(`base` + `istiod` Helm charts, sidecar mode), create namespace `app` with injection enabled,
install the chart, and run a smoke check that calls `/health` and `/metrics` from inside the mesh.

Then:

```bash
make traffic     # 100 requests from a meshed pod, prints count per version
make mtls        # shows a non-mesh pod is rejected (strict mTLS)
make down        # delete the cluster
```

Example `make traffic` output (random split, so not exactly 90/10 each time):

```
v1: 88
v2: 12
```

## Useful commands

```bash
kubectl -n app get deploy                 # app-v1, app-v2
kubectl -n app get pods                   # READY 2/2 = app + istio-proxy sidecar
kubectl -n app get virtualservice,destinationrule,peerauthentication
kubectl -n app logs deploy/app-v1 -c app
N=1000 ./scripts/traffic.sh               # more requests = closer to 90/10
```

Change the split without touching code:

```bash
helm upgrade app chart/app -n app --set versions[0].weight=50 --set versions[1].weight=50
```
(Easier: edit `versions:` in `chart/app/values.yaml` and run `helm upgrade app chart/app -n app`.)

## Layout

```
app/                  main.py (stdlib only) + Dockerfile
chart/app/            Helm chart
  templates/deployment.yaml   one Deployment per entry in values.versions -> app-v1, app-v2
  templates/service.yaml      one Service "app" selecting pods of all versions
  templates/istio.yaml        DestinationRule (subsets), VirtualService (weights), PeerAuthentication (STRICT)
scripts/              up.sh, check.sh, traffic.sh, mtls-check.sh, down.sh
Makefile              shortcuts
```

## Design notes

- **Versions are data.** `values.versions` drives the Deployments, the Istio subsets and the weights,
  so there is one place to edit. Both Deployments use the same image; only the `VERSION` env differs.
- **One Service, two Deployments.** The Service selects `app=app`; Istio splits by the `version` label.
- **Strict mTLS** is a namespace-wide `PeerAuthentication`. `make mtls` proves it: a pod in `default`
  (no sidecar) is rejected.
- **Probes** hit `/health`. Istio rewrites them so kubelet can still probe under strict mTLS.
- **Versions pinned** (Istio 1.24.3, kind node v1.31.2) because Istio supports a window of
  Kubernetes versions. Override with `ISTIO_VERSION=... KIND_NODE_IMAGE=... make up`.
- Container runs as non-root, read-only filesystem, all capabilities dropped; handles SIGTERM.

## Troubleshooting

- Re-running `make up` is safe (idempotent). If you change `app/main.py`, rebuild and restart:
  `make up && kubectl -n app rollout restart deploy/app-v1 deploy/app-v2`.
- Pods stuck without sidecar: the namespace must be labelled `istio-injection=enabled` *before* pods are created.
- `kind load` fails on Docker Desktop with the containerd image store: disable that option or use Docker Engine.
