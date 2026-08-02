#!/usr/bin/env bash
# Wait for Rancher bootstrap dependencies, then print login instructions.
# Usage: ./scripts/rancher-login.sh [--reset-password]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env
require_commands kubectl

RESET=false
for arg in "$@"; do
  case "${arg}" in
    --reset-password) RESET=true ;;
  esac
done

echo "==> Waiting for Rancher core components..."
kubectl -n cattle-system rollout status deploy/rancher --timeout=10m
kubectl -n cattle-system rollout status deploy/rancher-webhook --timeout=5m 2>/dev/null || true

echo "==> Waiting for Fleet local cluster (can take 2–5 minutes on first boot)..."
deadline=$((SECONDS + 300))
while ((SECONDS < deadline)); do
  if kubectl get clusters.provisioning.cattle.io local -n fleet-local -o jsonpath='{.status.ready}' 2>/dev/null | grep -q true; then
    echo "==> Fleet local cluster is ready"
    break
  fi
  sleep 10
done

kubectl -n cattle-system exec deploy/rancher -- ensure-default-admin >/dev/null 2>&1 || true

if [[ "${RESET}" == true ]]; then
  echo ""
  echo "==> New admin password:"
  kubectl -n cattle-system exec deploy/rancher -- reset-password
  echo ""
fi

first_login="$(kubectl get settings.management.cattle.io first-login -o jsonpath='{.value}' 2>/dev/null || echo unknown)"

cat <<EOF

Rancher URL:     ${RANCHER_URL}
Login page:      ${RANCHER_URL}/dashboard/auth/login
first-login:     ${first_login}

If setup wizard shows "Failed waiting for: first login to be completed":
  1. Wait until Fleet is ready (re-run: ./scripts/rancher-login.sh)
  2. Use the login page instead of setup: ${RANCHER_URL}/dashboard/auth/login
  3. Reset password: ./scripts/rancher-login.sh --reset-password

Bootstrap secret (if setup page still asks):
  kubectl get secret -n cattle-system bootstrap-secret -o go-template='{{.data.bootstrapPassword|base64decode}}{{"\\n"}}'

EOF
