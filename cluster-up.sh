#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
source lib/common.sh
load_env
require_commands k3d docker kubectl

K3D_HTTP_PORT="${K3D_HTTP_PORT:-80}"
K3D_HTTPS_PORT="${K3D_HTTPS_PORT:-443}"
K3D_API_PORT="${K3D_API_PORT:-6550}"

if k3d cluster get "${CLUSTER_NAME}" >/dev/null 2>&1; then
  echo "==> k3d cluster '${CLUSTER_NAME}' already exists"
  echo "    Data dir on host: ${DATA_POSTGRES_DIR} (postgres), ${DATA_MINIO_DIR} (minio)"
  exit 0
fi

mkdir -p "${DATA_POSTGRES_DIR}" "${DATA_MINIO_DIR}"
echo "==> Host data directories:"
echo "    Postgres: ${DATA_POSTGRES_DIR}"
echo "    MinIO:    ${DATA_MINIO_DIR}"

echo "==> Creating k3d cluster '${CLUSTER_NAME}'"
k3d cluster create "${CLUSTER_NAME}" \
  --api-port "${K3D_API_PORT}" \
  --port "${K3D_HTTP_PORT}:80@loadbalancer" \
  --port "${K3D_HTTPS_PORT}:443@loadbalancer" \
  --volume "${DATA_POSTGRES_DIR}:/data/cortex/postgres@server:0" \
  --volume "${DATA_MINIO_DIR}:/data/cortex/minio@server:0" \
  --wait

echo "==> Cluster ready"
kubectl cluster-info
