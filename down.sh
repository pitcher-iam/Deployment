#!/usr/bin/env bash
# Tear down Cortex workloads and optionally the k3d cluster.
# Usage:
#   ./down.sh           # delete cortex namespace (keeps cluster)
#   ./down.sh --cluster # also delete k3d cluster
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
source lib/common.sh
load_env
require_commands kubectl

DELETE_CLUSTER=false
for arg in "$@"; do
  case "${arg}" in
    --cluster) DELETE_CLUSTER=true ;;
    -h|--help)
      echo "Usage: ./down.sh [--cluster]"
      exit 0
      ;;
  esac
done

echo "==> Deleting namespace ${NAMESPACE} (Kubernetes objects only)"
echo "    Postgres + MinIO files on host are kept in:"
echo "      ${DATA_POSTGRES_DIR}"
echo "      ${DATA_MINIO_DIR}"
kubectl delete namespace "${NAMESPACE}" --ignore-not-found --wait=true

# Cluster-scoped PVs survive namespace delete (Retain policy); remove so re-apply is clean.
kubectl delete pv cortex-postgres-pv cortex-minio-pv --ignore-not-found

if [[ "${DELETE_CLUSTER}" == true ]]; then
  "${DEPLOY_DIR}/cluster-down.sh"
fi

echo "==> Done"
