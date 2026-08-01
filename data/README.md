# Persistent data (local deploy)

Postgres and MinIO store data here on the **host machine**. This folder survives:

- `./down.sh` (namespace delete)
- `./down.sh --cluster` (k3d cluster delete)
- Pod restarts and redeploys

## Layout

```
data/
├── postgres/   # PostgreSQL files (orders, users, workflows, …)
└── minio/      # Artwork objects (S3 bucket contents)
```

Path is configurable via `CORTEX_DATA_DIR` in `.env` (default: `./data` relative to `deploy/`).

## Wipe data

To delete all local database and artwork files:

```sh
./scripts/wipe-data.sh
```

Only run this when you intentionally want a fresh environment.

## Migrating to another machine

Copy this entire `data/` folder to the same path on the new machine (or set `CORTEX_DATA_DIR`), then run `./up.sh`.

**Note:** The k3d cluster must be created with host volume mounts (`./cluster-up.sh` / `./up.sh`). If you created the cluster before this feature, recreate once:

```sh
./down.sh --cluster
./up.sh
```
