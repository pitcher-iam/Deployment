# Rancher Manager on the Cortex k3d cluster

Rancher runs **on the same k3d cluster** as Cortex and manages it as the **local** cluster. You get a UI for pods, logs, workloads, and the `cortex` namespace — without changing Cortex ingress or app URLs.

## Prerequisites

- Cortex stack running: `./up.sh`
- **Helm** installed: `brew install helm`
- Extra RAM: plan **~1–2 GB** on top of Cortex (~4–5 GB total)

## Install

```sh
cd deploy
cp .env.example .env   # if not done yet — sets RANCHER_HOST=rancher.cortex.test

./rancher-up.sh
```

Add to `/etc/hosts`:

```
127.0.0.1  rancher.cortex.test
```

Open **https://rancher.cortex.test** (HTTPS required by Rancher).

| Field | Default |
|-------|---------|
| Bootstrap password | `admin` (`RANCHER_BOOTSTRAP_PASSWORD` in `.env`) |
| Server URL | `https://rancher.cortex.test` |

Accept the browser security warning — Rancher uses a **self-signed CA** locally (`ingress.tls.source=rancher`).

## What you see in Rancher

| Item | Value |
|------|-------|
| Cluster | `local` (your k3d `${CLUSTER_NAME}` cluster) |
| Cortex app | Namespace `cortex` |
| Ingress | Traefik (k3s default) — same controller as Cortex |

Browse: **Cluster → Projects/Namespaces → cortex** to inspect Postgres, backend, Keycloak, etc.

## Configuration (`.env`)

```sh
RANCHER_HOST=rancher.cortex.test
RANCHER_BOOTSTRAP_PASSWORD=admin
# CERT_MANAGER_VERSION=v1.14.5
# RANCHER_CHART_VERSION=2.9.3   # pin chart version if needed
```

## Commands

| Command | Description |
|---------|-------------|
| `./rancher-up.sh` | Install cert-manager + Rancher |
| `./rancher-up.sh --skip-cert-manager` | Rancher only (if cert-manager already present) |
| `./rancher-down.sh` | Uninstall Rancher (keeps cert-manager) |
| `./rancher-down.sh --with-cert-manager` | Remove Rancher and cert-manager |
| `./scripts/rancher-login.sh` | Wait for Fleet + print login URLs |
| `./scripts/rancher-login.sh --reset-password` | Reset admin password |

`./down.sh --cluster` removes the k3d cluster including Rancher; **`deploy/data/` is unchanged**.

## First-login error: "Failed waiting for: first login to be completed"

The setup wizard can run before **Fleet** and **rancher-webhook** finish installing (common on first k3d boot).

**Fix:**

```sh
./scripts/rancher-login.sh              # wait until Fleet local cluster is ready
open https://rancher.cortex.test/dashboard/auth/login   # use login, not setup
./scripts/rancher-login.sh --reset-password              # if password fails (user: admin)
```

Server URL in setup must be exactly `https://rancher.cortex.test`. If `first-login` is already `false`, bootstrap completed — skip setup and log in directly.

## Architecture

```
https://rancher.cortex.test  → Traefik → Rancher (cattle-system)
http://app.cortex.test       → Traefik → Cortex frontend
http://auth.cortex.test      → Traefik → Keycloak
http://storage.cortex.test   → Traefik → MinIO
```

Rancher and Cortex share the k3d load balancer on ports 80/443. Rancher uses HTTPS on 443; Cortex app URLs stay HTTP unless you add TLS separately.

## Importing this cluster into an external Rancher

If Rancher runs elsewhere (e.g. company Rancher server):

1. In Rancher UI: **Cluster Management → Import Existing**
2. Copy the `kubectl apply` manifest
3. Point kubeconfig at this cluster: `kubectl config use-context k3d-${CLUSTER_NAME}`
4. Run the import command Rancher provides

The Cortex `deploy/` folder does not install external Rancher — only local `./rancher-up.sh`.

## Troubleshooting

| Problem | Fix |
|---------|-----|
| Rancher pod pending / OOM | Free RAM or lower other workloads |
| 404 on rancher hostname | Check `/etc/hosts`; `kubectl get ingress -n cattle-system` |
| cert-manager webhook errors | Re-run `./rancher-up.sh` (fixes CRDs via `installCRDs=true`) |
| `startupapicheck` timeout | Disabled in `rancher-up.sh` for k3d; if stuck: `helm upgrade cert-manager jetstack/cert-manager -n cert-manager --reuse-values --set startupapicheck.enabled=false` |
| Helm timeout | `kubectl -n cattle-system get pods` and retry upgrade |
