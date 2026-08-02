#!/usr/bin/env bash
# Render Kubernetes manifests into the Fleet app bundle (fleet/bundle/).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env

BUNDLE_DIR="${FLEET_BUNDLE_DIR}"
mkdir -p "${BUNDLE_DIR}"

# Keep fleet.yaml; remove old rendered manifests (not fleet.yaml / README).
find "${BUNDLE_DIR}" -maxdepth 1 -name '*.yaml' ! -name 'fleet.yaml' -delete 2>/dev/null || true
rm -rf "${BUNDLE_DIR}/manifests" "${BUNDLE_DIR}/kustomization.yaml"

render_file() {
  local src="$1"
  local dst="$2"
  if command -v envsubst >/dev/null 2>&1; then
    envsubst <"${src}" >"${dst}"
  else
    python3 "${DEPLOY_LIB}/render.py" "${src}" "${dst}"
  fi
}

echo "==> Rendering Fleet bundle → ${BUNDLE_DIR}"

cp "${DEPLOY_DIR}/manifests/00-namespace.yaml" "${BUNDLE_DIR}/"
cp "${DEPLOY_DIR}/manifests/03-redis.yaml" "${BUNDLE_DIR}/"

for tpl in "${DEPLOY_DIR}"/templates/*.tpl; do
  base="$(basename "${tpl}" .tpl)"
  render_file "${tpl}" "${BUNDLE_DIR}/${base}"
done

count="$(find "${BUNDLE_DIR}" -maxdepth 1 -name '*.yaml' ! -name 'fleet.yaml' | wc -l | tr -d ' ')"
echo "==> Rendered ${count} manifests (+ fleet.yaml)"
echo "    Commit and push to ${GIT_DEPLOY_BRANCH} for Fleet to deploy."
