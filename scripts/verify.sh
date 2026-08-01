#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"
load_env

failures=0
check() {
  local name="$1"
  local url="$2"
  local code
  code="$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "${url}" || echo "000")"
  if [[ "${code}" =~ ^(200|204|302)$ ]]; then
    echo "  OK  ${name} (${code}) ${url}"
  else
    echo "  FAIL ${name} (${code}) ${url}"
    failures=$((failures + 1))
  fi
}

echo "==> Verifying Cortex endpoints"
check "app" "${APP_URL}/"
check "api-health" "${APP_URL}/api/actuator/health"
check "keycloak" "${AUTH_URL}/health/ready"
check "minio" "${STORAGE_URL}/minio/health/live"

issuer="$(curl -s --connect-timeout 5 "${AUTH_URL}/realms/${KEYCLOAK_REALM}/.well-known/openid-configuration" 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('issuer',''))" 2>/dev/null || true)"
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

echo ""
echo "All checks passed."
