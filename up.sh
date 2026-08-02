#!/usr/bin/env bash
# Portable full-stack deploy: k3d cluster + render manifests + build + apply.
# Usage:
#   ./up.sh              # cluster + build + deploy
#   ./up.sh --skip-cluster   # reuse existing cluster
#   ./up.sh --skip-build     # apply only (images already built)
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
source lib/common.sh

SKIP_CLUSTER=false
SKIP_BUILD=false
for arg in "$@"; do
  case "${arg}" in
    --skip-cluster) SKIP_CLUSTER=true ;;
    --skip-build) SKIP_BUILD=true ;;
    -h|--help)
      echo "Usage: ./up.sh [--skip-cluster] [--skip-build]"
      exit 0
      ;;
    *)
      echo "Unknown option: ${arg}" >&2
      exit 1
      ;;
  esac
done

if [[ ! -f .env ]]; then
  echo "==> Creating .env from .env.example (edit domains if needed)"
  cp .env.example .env
fi

load_env
require_commands docker kubectl k3d curl python3

mkdir -p "${DATA_POSTGRES_DIR}" "${DATA_MINIO_DIR}"

"${DEPLOY_DIR}/scripts/render.sh"

if [[ "${SKIP_CLUSTER}" == false ]]; then
  "${DEPLOY_DIR}/cluster-up.sh"
fi

if [[ "${SKIP_BUILD}" == false ]]; then
  "${DEPLOY_DIR}/scripts/build.sh"
fi

# Import images if cluster was just created or build was skipped after cluster-up
if k3d cluster get "${CLUSTER_NAME}" >/dev/null 2>&1; then
  k3d image import "${BACKEND_IMAGE}" "${FRONTEND_IMAGE}" -c "${CLUSTER_NAME}" 2>/dev/null || true
fi

echo "==> Applying manifests (PVs first, then workloads)"
kubectl apply -f "${RENDER_DIR}/00-namespace.yaml"
kubectl apply -f "${RENDER_DIR}/01-postgres.yaml"
kubectl apply -f "${RENDER_DIR}/02-minio.yaml"
for manifest in "${RENDER_DIR}"/*.yaml; do
  case "$(basename "${manifest}")" in
    00-namespace.yaml|01-postgres.yaml|02-minio.yaml) continue ;;
    *) kubectl apply -f "${manifest}" ;;
  esac
done

# imagePullPolicy: Never + :latest tag — pods keep old layers until restarted after rebuild.
if [[ "${SKIP_BUILD}" == false ]] && k3d cluster get "${CLUSTER_NAME}" >/dev/null 2>&1; then
  echo "==> Rolling workloads to pick up rebuilt images"
  kubectl rollout restart deployment/frontend deployment/backend -n "${NAMESPACE}"
  kubectl rollout status deployment/frontend -n "${NAMESPACE}" --timeout=180s
  kubectl rollout status deployment/backend -n "${NAMESPACE}" --timeout=180s
fi

echo "==> Host data directories (persist across teardown):"
echo "    Postgres: ${DATA_POSTGRES_DIR}"
echo "    MinIO:    ${DATA_MINIO_DIR}"

wait_for_pods

warn_if_local_domain

echo ""
kubectl get pods -n "${NAMESPACE}"
echo ""

if curl -s --connect-timeout 2 "${APP_URL}/" >/dev/null 2>&1; then
  "${DEPLOY_DIR}/scripts/verify.sh" || true
else
  echo "==> Skipping verify (hosts may not be configured yet)"
  print_hosts_hint
fi

print_urls
