# Cortex portable deploy

Self-contained folder to run the full Cortex stack on **any machine** with Docker + k3d + kubectl.

Everything is driven by a single `.env` file (domains, passwords, cluster name). Manifests are rendered from templates at deploy time so the same folder works locally, on a teammate's laptop, or on a Linux server.

## Prerequisites

| Tool | Purpose | Install |
|------|---------|---------|
| Docker | Build images, k3d runtime | Docker Desktop, OrbStack, or Colima |
| k3d | Lightweight local Kubernetes | `brew install k3d` |
| kubectl | Apply manifests | `brew install kubectl` |
| curl | Health checks | usually preinstalled |

**RAM:** plan for ~3–3.5 GB (Keycloak + Spring Boot dominate).

## Quick start

```sh
cd deploy
cp .env.example .env    # edit domains if you like
./up.sh
```

Add the printed `/etc/hosts` lines, then open **http://app.cortex.test** (or your custom `CORTEX_APP_HOST`).

> **macOS:** avoid `*.cortex.local` — the `.local` TLD triggers mDNS and adds ~5 seconds to every HTTP request. Use `cortex.test` (default) instead.

## Custom domains

Edit `.env`:

```sh
CORTEX_BASE_DOMAIN=cortex.test
CORTEX_APP_HOST=app.cortex.test
CORTEX_AUTH_HOST=auth.cortex.test
CORTEX_STORAGE_HOST=storage.cortex.test
CORTEX_SCHEME=http
```

On another machine, change hosts to match your DNS (e.g. `app.dev.company.com`) and re-run `./up.sh`.

Point real DNS A-records at the server IP when not using `/etc/hosts`.

## Commands

| Command | Description |
|---------|-------------|
| `./up.sh` | Create k3d cluster, build images, render + apply manifests |
| `./up.sh --skip-cluster` | Redeploy to existing cluster |
| `./up.sh --skip-build` | Apply manifests only (images already built) |
| `./down.sh` | Delete `cortex` namespace; **host data in `data/` is kept** |
| `./down.sh --cluster` | Also delete k3d cluster; **host data in `data/` is kept** |
| `./scripts/wipe-data.sh` | Delete Postgres + MinIO files from `data/` on disk |
| `./cluster-up.sh` | Create k3d cluster only |
| `./cluster-down.sh` | Delete k3d cluster only |
| `./scripts/render.sh` | Render templates → `rendered/` |
| `./scripts/render-fleet.sh` | Render templates → `fleet/bundle/manifests/` for Fleet CD |
| `./fleet/install.sh` | Register Fleet GitRepo in Rancher (after `rancher-up.sh`) |
| `./rancher-up.sh` | Install Rancher Manager (see [RANCHER.md](./RANCHER.md)) |
| `./rancher-down.sh` | Uninstall Rancher |

Full details: **[deploy/RANCHER.md](./RANCHER.md)** (~1–2 GB extra RAM).

### Fleet CD (GitOps)

Rancher Fleet deploys from `fleet/bundle/` on branch `GIT_DEPLOY_BRANCH`. See **[fleet/README.md](./fleet/README.md)**.

```sh
./scripts/render-fleet.sh && git push origin master
./fleet/install.sh   # once, after rancher-up.sh
```

## Rancher (optional)

Install [Rancher Manager](https://rancher.com/) on the same k3d cluster for Kubernetes UI + Fleet CD:

```sh
brew install helm
./rancher-up.sh
# → https://rancher.cortex.test
```

Full details: **[RANCHER.md](./RANCHER.md)** (~1–2 GB extra RAM).

## Folder layout

```
deploy/
├── .env.example          # copy → .env (gitignored)
├── up.sh / down.sh       # main entrypoints
├── cluster-up.sh         # k3d create + port 80/443
├── lib/                  # shared shell + render.py fallback
├── manifests/            # static YAML (namespace, redis)
├── templates/            # ${VAR} templates (ingress, keycloak, backend, …)
├── rendered/             # generated output (gitignored)
├── data/                 # persistent Postgres + MinIO (gitignored contents)
├── rancher/              # Helm values template for Rancher
├── fleet/                # Rancher Fleet app bundle + GitRepo installer
├── RANCHER.md            # Rancher install guide
└── scripts/              # render, build, verify, wipe-data
```

## Data persistence

Postgres and MinIO use **host folders** under `deploy/data/` (configurable via `CORTEX_DATA_DIR` in `.env`):

| Action | `data/postgres` + `data/minio` on disk |
|--------|----------------------------------------|
| Pod / deployment restart | Kept |
| `./up.sh` redeploy | Kept |
| `./down.sh` | **Kept** |
| `./down.sh --cluster` | **Kept** |
| `./scripts/wipe-data.sh` | Deleted |

k3d mounts these folders into the cluster at cluster creation (`cluster-up.sh`). If your cluster was created **before** this layout, recreate once: `./down.sh --cluster && ./up.sh`.

Copy `deploy/data/` to another machine to migrate your database and artwork.

## Architecture

```
app.<domain>     → Ingress → frontend (nginx proxies /api → backend)
auth.<domain>    → Ingress → keycloak
storage.<domain> → Ingress → minio
```

Internal cluster DNS (`postgres`, `redis`, `keycloak:8080`) is unchanged. Only browser-facing URLs come from `.env`.

## Default logins

| User | Password | Role |
|------|----------|------|
| owner | password | OWNER |
| worker | password | WORKER |
| sysadmin | admin123 | SYSTEM_ADMIN |

## Troubleshooting

| Problem | Fix |
|---------|-----|
| Blank page after load | Rebuild frontend: `./up.sh` (Keycloak URL is baked at build time) |
| Keycloak redirect error | Check `CORTEX_APP_HOST` matches realm `redirectUris` in rendered configmap |
| Artwork upload fails | `CORTEX_STORAGE_HOST` must resolve in the browser; check `AWS_S3_PUBLIC_ENDPOINT` in rendered backend |
| Admin reports crash (`crypto.randomUUID`) | Fixed via UUID polyfill — rebuild frontend image after pull |
| Frequent logouts | Token refresh on 401 + longer Keycloak session; rebuild frontend/backend |
| Sluggish UI on macOS | **Do not use `*.local` domains** — mDNS adds ~5s per DNS lookup; default is now `cortex.test` |
| Sluggish UI | Rebuild frontend (gzip + non-blocking auth boot); backend production-board N+1 fixed |
| Port 80 in use | Set `K3D_HTTP_PORT=8080` in `.env` and use `http://app.cortex.local:8080` |
| Image pull errors | Ensure `k3d image import` ran — use full `./up.sh`, not `kubectl apply` alone |

## Production notes

This folder targets **local / dev parity**. For production:

- Use real TLS (`CORTEX_SCHEME=https`) + cert-manager or external certs
- Move secrets out of `.env` into a secret manager
- Use a registry instead of `imagePullPolicy: Never`
- Scale replicas and add resource quotas
