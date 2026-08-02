#!/usr/bin/env bash
# Remove Rancher Manager from the cluster (keeps cert-manager by default).
# Usage: ./rancher-down.sh [--with-cert-manager]
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
source lib/common.sh
load_env
require_commands helm kubectl

WITH_CERT_MANAGER=false
for arg in "$@"; do
  case "${arg}" in
    --with-cert-manager) WITH_CERT_MANAGER=true ;;
    -h|--help)
      echo "Usage: ./rancher-down.sh [--with-cert-manager]"
      exit 0
      ;;
  esac
done

if helm status rancher -n cattle-system >/dev/null 2>&1; then
  echo "==> Uninstalling Rancher"
  helm uninstall rancher -n cattle-system
else
  echo "==> Rancher not installed"
fi

if [[ "${WITH_CERT_MANAGER}" == true ]]; then
  if helm status cert-manager -n cert-manager >/dev/null 2>&1; then
    echo "==> Uninstalling cert-manager"
    helm uninstall cert-manager -n cert-manager
    kubectl delete namespace cert-manager --ignore-not-found --wait=true
  fi
fi

echo "==> Done (Cortex app in namespace ${NAMESPACE} is unchanged)"
