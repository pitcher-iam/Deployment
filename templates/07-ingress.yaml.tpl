apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: cortex
  namespace: cortex
spec:
  rules:
    - host: ${CORTEX_APP_HOST}
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: frontend
                port:
                  number: 80
    - host: ${CORTEX_AUTH_HOST}
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: keycloak
                port:
                  number: 8080
    - host: ${CORTEX_STORAGE_HOST}
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: minio
                port:
                  number: 9000
