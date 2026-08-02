#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env

echo "==> Building images from ${REPO_ROOT}"
docker build -t "${BACKEND_IMAGE}" "${REPO_ROOT}/backend"
docker build \
  --build-arg VITE_API_URL=/api \
  --build-arg "VITE_KEYCLOAK_URL=${AUTH_URL}" \
  --build-arg "VITE_BUILD_STAMP=${AUTH_URL}-$(date +%s)" \
  -t "${FRONTEND_IMAGE}" \
  "${REPO_ROOT}/frontend"

if k3d cluster get "${CLUSTER_NAME}" >/dev/null 2>&1; then
  echo "==> Importing images into k3d cluster ${CLUSTER_NAME}"
  k3d image import "${BACKEND_IMAGE}" "${FRONTEND_IMAGE}" -c "${CLUSTER_NAME}"
elif command -v minikube >/dev/null 2>&1 && minikube status 2>/dev/null | grep -q Running; then
  echo "==> Loading images into minikube"
  minikube image load "${BACKEND_IMAGE}"
  minikube image load "${FRONTEND_IMAGE}"
elif command -v kind >/dev/null 2>&1 && kind get clusters 2>/dev/null | grep -q .; then
  echo "==> Loading images into kind"
  kind load docker-image "${BACKEND_IMAGE}"
  kind load docker-image "${FRONTEND_IMAGE}"
else
  echo "==> No local cluster detected yet — images built; import happens after cluster-up"
fi
