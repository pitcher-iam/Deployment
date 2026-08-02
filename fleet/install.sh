#!/usr/bin/env bash
# Register the Cortex Fleet GitRepo in Rancher (continuous deployment from Git).
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
source lib/common.sh
load_env

if [[ -z "${GIT_REPO_URL}" ]]; then
  echo "Set GIT_REPO_URL in .env (Git remote Fleet should pull from)." >&2
  exit 1
fi

require_commands kubectl envsubst

mkdir -p "${RENDER_DIR}"
OUT="${RENDER_DIR}/fleet-gitrepo.yaml"
envsubst <"${DEPLOY_DIR}/fleet/gitrepo.yaml.tpl" >"${OUT}"

if kubectl get secret fleet-git-auth -n "${FLEET_NAMESPACE}" >/dev/null 2>&1; then
  sed -i '' 's/# clientSecretName:/clientSecretName:/' "${OUT}" 2>/dev/null || \
    sed -i 's/# clientSecretName:/clientSecretName:/' "${OUT}"
fi

echo "==> Applying Fleet GitRepo ${FLEET_GITREPO_NAME}"
kubectl apply -f "${OUT}"

echo ""
echo "Fleet CD configured:"
echo "  repo:   ${GIT_REPO_URL}"
echo "  branch: ${GIT_DEPLOY_BRANCH}"
echo "  path:   ${FLEET_BUNDLE_PATH}"
echo ""
echo "Status:"
echo "  kubectl get gitrepo -n ${FLEET_NAMESPACE}"
echo "  kubectl get bundles -n ${FLEET_NAMESPACE}"
echo ""
echo "After pushing manifest changes, Fleet syncs automatically."
echo "Force sync: kubectl -n ${FLEET_NAMESPACE} annotate gitrepo ${FLEET_GITREPO_NAME} fleet.cattle.io/force-reconcile=\$(date +%s) --overwrite"
