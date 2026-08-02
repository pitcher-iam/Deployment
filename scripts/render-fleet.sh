#!/usr/bin/env bash
# Render Kubernetes manifests into the Fleet app bundle (fleet/bundle/manifests/).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env

MANIFESTS_DIR="${FLEET_BUNDLE_DIR}/manifests"
rm -rf "${MANIFESTS_DIR}"
mkdir -p "${MANIFESTS_DIR}"

render_file() {
  local src="$1"
  local dst="$2"
  if command -v envsubst >/dev/null 2>&1; then
    envsubst <"${src}" >"${dst}"
  else
    python3 "${DEPLOY_LIB}/render.py" "${src}" "${dst}"
  fi
}

echo "==> Rendering Fleet bundle → ${MANIFESTS_DIR}"

cp "${DEPLOY_DIR}/manifests/00-namespace.yaml" "${MANIFESTS_DIR}/"
cp "${DEPLOY_DIR}/manifests/03-redis.yaml" "${MANIFESTS_DIR}/"

for tpl in "${DEPLOY_DIR}"/templates/*.tpl; do
  base="$(basename "${tpl}" .tpl)"
  render_file "${tpl}" "${MANIFESTS_DIR}/${base}"
done

echo "==> Rendered $(find "${MANIFESTS_DIR}" -name '*.yaml' | wc -l | tr -d ' ') manifests"
echo "    Commit and push to ${GIT_DEPLOY_BRANCH} for Fleet to deploy."
