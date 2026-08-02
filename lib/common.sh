#!/usr/bin/env bash
# Shared helpers for portable deploy scripts.

deploy_lib_dir() {
  cd "$(dirname "${BASH_SOURCE[0]}")" && pwd
}

init_deploy_paths() {
  DEPLOY_LIB="$(deploy_lib_dir)"
  DEPLOY_DIR="$(cd "${DEPLOY_LIB}/.." && pwd)"
  REPO_ROOT="$(cd "${DEPLOY_DIR}/.." && pwd)"
  RENDER_DIR="${DEPLOY_DIR}/rendered"
  export DEPLOY_LIB DEPLOY_DIR REPO_ROOT RENDER_DIR
}

load_env() {
  init_deploy_paths
  local env_file="${DEPLOY_DIR}/.env"
  if [[ ! -f "${env_file}" ]]; then
    echo "Missing ${env_file} — copy .env.example to .env and edit domains if needed." >&2
    exit 1
  fi
  # shellcheck disable=SC1090
  set -a
  source "${env_file}"
  set +a

  export CORTEX_BASE_DOMAIN="${CORTEX_BASE_DOMAIN:-cortex.test}"
  export CORTEX_APP_HOST="${CORTEX_APP_HOST:-app.${CORTEX_BASE_DOMAIN}}"
  export CORTEX_AUTH_HOST="${CORTEX_AUTH_HOST:-auth.${CORTEX_BASE_DOMAIN}}"
  export CORTEX_STORAGE_HOST="${CORTEX_STORAGE_HOST:-storage.${CORTEX_BASE_DOMAIN}}"
  export CORTEX_SCHEME="${CORTEX_SCHEME:-http}"
  export RANCHER_HOST="${RANCHER_HOST:-rancher.${CORTEX_BASE_DOMAIN}}"
  export RANCHER_BOOTSTRAP_PASSWORD="${RANCHER_BOOTSTRAP_PASSWORD:-admin}"
  export CLUSTER_NAME="${CLUSTER_NAME:-cortex}"
  export BACKEND_IMAGE="${BACKEND_IMAGE:-cortex-backend:latest}"
  export FRONTEND_IMAGE="${FRONTEND_IMAGE:-cortex-frontend:latest}"

  export APP_URL="${CORTEX_SCHEME}://${CORTEX_APP_HOST}"
  export AUTH_URL="${CORTEX_SCHEME}://${CORTEX_AUTH_HOST}"
  export STORAGE_URL="${CORTEX_SCHEME}://${CORTEX_STORAGE_HOST}"
  export RANCHER_URL="https://${RANCHER_HOST}"

  # Host folder for Postgres + MinIO (survives k3d cluster delete).
  local data_dir="${CORTEX_DATA_DIR:-${DEPLOY_DIR}/data}"
  if [[ "${data_dir}" != /* ]]; then
    data_dir="$(cd "${DEPLOY_DIR}" && cd "${data_dir}" && pwd)"
  fi
  export DATA_DIR="${data_dir}"
  export DATA_POSTGRES_DIR="${DATA_DIR}/postgres"
  export DATA_MINIO_DIR="${DATA_DIR}/minio"

  export NAMESPACE=cortex

  # Rancher Fleet CD — GitRepo watches this repo/branch/path (see fleet/README.md).
  export GIT_REPO_URL="${GIT_REPO_URL:-}"
  export GIT_DEPLOY_BRANCH="${GIT_DEPLOY_BRANCH:-master}"
  export FLEET_BUNDLE_PATH="${FLEET_BUNDLE_PATH:-fleet/bundle}"
  export FLEET_GITREPO_NAME="${FLEET_GITREPO_NAME:-cortex}"
  export FLEET_NAMESPACE="${FLEET_NAMESPACE:-fleet-default}"
  export FLEET_POLLING_INTERVAL="${FLEET_POLLING_INTERVAL:-15s}"
  export FLEET_BUNDLE_DIR="${DEPLOY_DIR}/${FLEET_BUNDLE_PATH}"
}

require_commands() {
  local missing=()
  for cmd in "$@"; do
    command -v "${cmd}" >/dev/null 2>&1 || missing+=("${cmd}")
  done
  if ((${#missing[@]} > 0)); then
    echo "Missing required commands: ${missing[*]}" >&2
    exit 1
  fi
}

print_hosts_hint() {
  cat <<EOF

Add these lines to /etc/hosts (or point real DNS A-records at this machine):

  127.0.0.1  ${CORTEX_APP_HOST}
  127.0.0.1  ${CORTEX_AUTH_HOST}
  127.0.0.1  ${CORTEX_STORAGE_HOST}
  127.0.0.1  ${RANCHER_HOST}

Avoid *.local domains on macOS — mDNS adds ~5s per DNS lookup. Prefer cortex.test (default).

EOF
}

# macOS resolves .local via mDNS first (5s timeout). Warn when deploy uses it.
warn_if_local_domain() {
  if [[ "${CORTEX_BASE_DOMAIN}" == *.local || "${CORTEX_APP_HOST}" == *.local || "${RANCHER_HOST}" == *.local ]]; then
    echo ""
    echo "⚠️  WARNING: ${CORTEX_BASE_DOMAIN} uses the .local TLD."
    echo "    On macOS each browser request to app/auth/storage can stall ~5s (mDNS)."
    echo "    Switch .env to cortex.test and update /etc/hosts, then re-run ./up.sh --skip-cluster"
    echo ""
  fi
}

print_urls() {
  cat <<EOF
Cortex is available at:
  App:      ${APP_URL}
  API:      ${APP_URL}/api
  Keycloak: ${AUTH_URL}
  MinIO:    ${STORAGE_URL}

Default logins (see keycloak realm import):
  owner / password
  worker / password
  sysadmin / admin123
EOF
}

wait_for_pods() {
  local ns="${NAMESPACE}"
  echo "==> Waiting for pods in namespace ${ns}..."
  kubectl wait --for=condition=ready pod -l app=postgres -n "${ns}" --timeout=120s 2>/dev/null || true
  kubectl wait --for=condition=ready pod -l app=keycloak -n "${ns}" --timeout=180s 2>/dev/null || true
  kubectl wait --for=condition=ready pod -l app=backend -n "${ns}" --timeout=180s 2>/dev/null || true
  kubectl wait --for=condition=ready pod -l app=frontend -n "${ns}" --timeout=120s 2>/dev/null || true
}
