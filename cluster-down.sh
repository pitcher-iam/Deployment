#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
source lib/common.sh
load_env

if ! k3d cluster get "${CLUSTER_NAME}" >/dev/null 2>&1; then
  echo "Cluster '${CLUSTER_NAME}' does not exist."
  exit 0
fi

echo "==> Deleting k3d cluster '${CLUSTER_NAME}'"
k3d cluster delete "${CLUSTER_NAME}"
