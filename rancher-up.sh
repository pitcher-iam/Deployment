#!/usr/bin/env bash
# Install Rancher Manager + cert-manager on the Cortex k3d cluster.
# Usage: ./rancher-up.sh [--skip-cert-manager]
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
source lib/common.sh

SKIP_CERT_MANAGER=false
for arg in "$@"; do
  case "${arg}" in
    --skip-cert-manager) SKIP_CERT_MANAGER=true ;;
    -h|--help)
      echo "Usage: ./rancher-up.sh [--skip-cert-manager]"
      exit 0
      ;;
  esac
done

if [[ ! -f .env ]]; then
  echo "Missing .env — run: cp .env.example .env" >&2
  exit 1
fi

load_env
require_commands kubectl helm k3d

if ! k3d cluster get "${CLUSTER_NAME}" >/dev/null 2>&1; then
  echo "Cluster '${CLUSTER_NAME}' not found. Run ./up.sh first." >&2
  exit 1
fi

CERT_MANAGER_VERSION="${CERT_MANAGER_VERSION:-v1.14.5}"
RANCHER_CHART_VERSION="${RANCHER_CHART_VERSION:-}"

helm repo add jetstack https://charts.jetstack.io 2>/dev/null || true
helm repo add rancher-latest https://releases.rancher.com/server-charts/latest 2>/dev/null || true
helm repo update

install_cert_manager() {
  echo "==> Installing cert-manager ${CERT_MANAGER_VERSION}"
  kubectl create namespace cert-manager 2>/dev/null || true

  # installCRDs=true is required (crds.enabled is not a valid chart value).
  # startupapicheck often flakes on k3d — core components are enough for Rancher.
  local helm_args=(
    --namespace cert-manager
    --version "${CERT_MANAGER_VERSION}"
    --set installCRDs=true
    --set startupapicheck.enabled=false
    --wait --timeout 10m
  )

  if helm status cert-manager -n cert-manager >/dev/null 2>&1; then
    echo "==> Upgrading existing cert-manager release"
    helm upgrade cert-manager jetstack/cert-manager "${helm_args[@]}"
  else
    helm install cert-manager jetstack/cert-manager "${helm_args[@]}"
  fi

  kubectl -n cert-manager rollout status deploy/cert-manager --timeout=5m
  kubectl -n cert-manager rollout status deploy/cert-manager-webhook --timeout=5m
  local crd_count
  crd_count="$(kubectl get crd 2>/dev/null | grep -c cert-manager.io || true)"
  if [[ "${crd_count}" -lt 1 ]]; then
    echo "cert-manager CRDs missing after install — check: kubectl get crd | grep cert-manager" >&2
    exit 1
  fi
  echo "==> cert-manager ready (${crd_count} CRDs)"
}

if [[ "${SKIP_CERT_MANAGER}" == false ]]; then
  install_cert_manager
fi

mkdir -p "${DEPLOY_DIR}/rendered"
if command -v envsubst >/dev/null 2>&1; then
  envsubst <"${DEPLOY_DIR}/rancher/values.yaml.tpl" >"${RENDER_DIR}/rancher-values.yaml"
else
  python3 "${DEPLOY_LIB}/render.py" "${DEPLOY_DIR}/rancher/values.yaml.tpl" "${RENDER_DIR}/rancher-values.yaml"
fi

if helm status rancher -n cattle-system >/dev/null 2>&1; then
  echo "==> Upgrading Rancher"
  helm upgrade rancher rancher-latest/rancher \
    --namespace cattle-system \
    --values "${RENDER_DIR}/rancher-values.yaml" \
    ${RANCHER_CHART_VERSION:+--version "${RANCHER_CHART_VERSION}"} \
    --wait --timeout 15m
else
  echo "==> Installing Rancher (${RANCHER_HOST})"
  kubectl create namespace cattle-system 2>/dev/null || true
  helm install rancher rancher-latest/rancher \
    --namespace cattle-system \
    --values "${RENDER_DIR}/rancher-values.yaml" \
    ${RANCHER_CHART_VERSION:+--version "${RANCHER_CHART_VERSION}"} \
    --wait --timeout 15m
fi

echo ""
echo "==> Rancher is starting"
kubectl -n cattle-system rollout status deploy/rancher --timeout=10m || true
"${DEPLOY_DIR}/scripts/rancher-login.sh" || true
kubectl get pods -n cattle-system
kubectl get ingress -n cattle-system 2>/dev/null || true

cat <<EOF

Rancher UI:  ${RANCHER_URL}
Bootstrap:   ${RANCHER_BOOTSTRAP_PASSWORD}  (change on first login)

Add to /etc/hosts:
  127.0.0.1  ${RANCHER_HOST}

The browser will warn about the Rancher-generated CA — expected for local dev.
This cluster ("${CLUSTER_NAME}") appears as the **local** cluster in Rancher.
Cortex workloads are in namespace: ${NAMESPACE}

EOF
