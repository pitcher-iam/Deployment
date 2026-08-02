#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env

failures=0

# macOS mDNS stalls ~5s on every *.local lookup — flag it early.
if [[ "${CORTEX_BASE_DOMAIN}" == *.local || "${CORTEX_APP_HOST}" == *.local ]]; then
  echo "  WARN dns .local domain detected — expect ~5s stalls per request on macOS (use cortex.test)"
fi

check() {
  local name="$1"
  local url="$2"
  local code
  code="$(curl -4 -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "${url}" || echo "000")"
  if [[ "${code}" =~ ^(200|204|302)$ ]]; then
    echo "  OK  ${name} (${code}) ${url}"
  else
    echo "  FAIL ${name} (${code}) ${url}"
    failures=$((failures + 1))
  fi
}

echo "==> Verifying Cortex endpoints"
check "app" "${APP_URL}/"
check "api-proxy" "${APP_URL}/api/invitations/validate?token=__verify__"
check "keycloak" "${AUTH_URL}/health/ready"
check "minio" "${STORAGE_URL}/minio/health/live"

issuer="$(curl -4 -s --connect-timeout 5 "${AUTH_URL}/realms/${KEYCLOAK_REALM}/.well-known/openid-configuration" 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('issuer',''))" 2>/dev/null || true)"
expected="${AUTH_URL}/realms/${KEYCLOAK_REALM}"
if [[ "${issuer}" == "${expected}" ]]; then
  echo "  OK  oidc-issuer ${issuer}"
else
  echo "  FAIL oidc-issuer expected ${expected}, got ${issuer:-<empty>}"
  failures=$((failures + 1))
fi

if ((failures > 0)); then
  echo ""
  echo "${failures} check(s) failed. Ensure /etc/hosts entries exist:"
  print_hosts_hint
  exit 1
fi

# Catch stale frontend bundles still pointing at auth.cortex.local after domain migration.
if kubectl get deployment frontend -n "${NAMESPACE}" >/dev/null 2>&1; then
  baked_auth="$(kubectl exec -n "${NAMESPACE}" deploy/frontend -- sh -c 'grep -oh "auth[^\"]*cortex[^\"]*" /usr/share/nginx/html/assets/*.js 2>/dev/null | head -1' 2>/dev/null || true)"
  if [[ -n "${baked_auth}" && "${baked_auth}" != *"${CORTEX_AUTH_HOST}"* ]]; then
    echo "  FAIL frontend-bundle Keycloak URL is ${baked_auth} but .env expects ${AUTH_URL}"
    echo "       Re-run: ./up.sh --skip-cluster  (rebuild + rollout restart)"
    failures=$((failures + 1))
  elif [[ -n "${baked_auth}" ]]; then
    echo "  OK  frontend-bundle ${baked_auth}"
  fi
fi

if ((failures > 0)); then
  exit 1
fi

echo ""
echo "All checks passed."
