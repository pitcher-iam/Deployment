# Rendered Helm values for Rancher on the Cortex k3d cluster (Traefik ingress).
hostname: ${RANCHER_HOST}
replicas: 1
bootstrapPassword: "${RANCHER_BOOTSTRAP_PASSWORD}"

ingress:
  ingressClassName: traefik
  tls:
    source: rancher

# k3s / local dev — disable legacy PSP hooks.
global:
  cattle:
    psp:
      enabled: false

# Single-node cluster: keep footprint smaller.
resources:
  requests:
    cpu: 250m
    memory: 1Gi
  limits:
    memory: 2Gi
