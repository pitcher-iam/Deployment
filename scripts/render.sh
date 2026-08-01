#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env

rm -rf "${RENDER_DIR}"
mkdir -p "${RENDER_DIR}"

render_file() {
  local src="$1"
  local dst="$2"
  if command -v envsubst >/dev/null 2>&1; then
    envsubst <"${src}" >"${dst}"
  else
    python3 "${DEPLOY_LIB}/render.py" "${src}" "${dst}"
  fi
}

echo "==> Rendering manifests to ${RENDER_DIR}"

cp "${DEPLOY_DIR}/manifests/00-namespace.yaml" "${RENDER_DIR}/"
cp "${DEPLOY_DIR}/manifests/03-redis.yaml" "${RENDER_DIR}/"

for tpl in "${DEPLOY_DIR}"/templates/*.tpl; do
  base="$(basename "${tpl}" .tpl)"
  render_file "${tpl}" "${RENDER_DIR}/${base}"
done

echo "==> Rendered $(find "${RENDER_DIR}" -name '*.yaml' | wc -l | tr -d ' ') manifests"
