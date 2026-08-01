#!/usr/bin/env bash
# Delete all Postgres + MinIO files from the host data directory.
# Usage: ./scripts/wipe-data.sh [--yes]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env

if [[ "${1:-}" != "--yes" ]]; then
  echo "This will permanently delete:"
  echo "  ${DATA_POSTGRES_DIR}"
  echo "  ${DATA_MINIO_DIR}"
  echo ""
  read -r -p "Type 'yes' to continue: " confirm
  if [[ "${confirm}" != "yes" ]]; then
    echo "Aborted."
    exit 1
  fi
fi

echo "==> Stopping workloads (optional — scale down postgres/minio if running)"
kubectl scale deployment/postgres deployment/minio -n "${NAMESPACE}" --replicas=0 2>/dev/null || true

echo "==> Removing data directories"
rm -rf "${DATA_POSTGRES_DIR}" "${DATA_MINIO_DIR}"
mkdir -p "${DATA_POSTGRES_DIR}" "${DATA_MINIO_DIR}"

echo "==> Done. Run ./up.sh to start with empty databases."
