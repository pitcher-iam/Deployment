apiVersion: v1
kind: Service
metadata:
  name: backend
  namespace: cortex
spec:
  selector:
    app: backend
  ports:
    - port: 8081
      targetPort: 8081
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: cortex
spec:
  replicas: 1
  selector:
    matchLabels:
      app: backend
  template:
    metadata:
      labels:
        app: backend
    spec:
      containers:
        - name: backend
          image: ${BACKEND_IMAGE}
          imagePullPolicy: Never
          ports:
            - containerPort: 8081
          env:
            - name: SPRING_DATASOURCE_URL
              value: jdbc:postgresql://postgres:5432/${POSTGRES_DB}
            - name: SPRING_DATASOURCE_USERNAME
              value: "${POSTGRES_USER}"
            - name: SPRING_DATASOURCE_PASSWORD
              value: "${POSTGRES_PASSWORD}"
            - name: SPRING_DATA_REDIS_HOST
              value: redis
            - name: SPRING_LIQUIBASE_ENABLED
              value: "true"
            - name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_JWK_SET_URI
              value: http://keycloak:8080/realms/${KEYCLOAK_REALM}/protocol/openid-connect/certs
            # Must match Keycloak KC_HOSTNAME (browser-facing issuer in JWT), not internal service DNS.
            - name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_URI
              value: "${AUTH_URL}/realms/${KEYCLOAK_REALM}"
            - name: AWS_S3_ENDPOINT
              value: http://minio:9000
            - name: AWS_S3_PUBLIC_ENDPOINT
              value: "${STORAGE_URL}"
            - name: AWS_S3_ACCESS_KEY
              value: "${MINIO_ROOT_USER}"
            - name: AWS_S3_SECRET_KEY
              value: "${MINIO_ROOT_PASSWORD}"
            - name: KEYCLOAK_SERVER_URL
              value: http://keycloak:8080
            - name: KEYCLOAK_REALM
              value: "${KEYCLOAK_REALM}"
            - name: KEYCLOAK_ADMIN_USERNAME
              value: "${KEYCLOAK_ADMIN}"
            - name: KEYCLOAK_ADMIN_PASSWORD
              value: "${KEYCLOAK_ADMIN_PASSWORD}"
            - name: ADMIN_USERNAME
              value: "${ADMIN_USERNAME}"
            - name: ADMIN_PASSWORD
              value: "${ADMIN_PASSWORD}"
            - name: ADMIN_EMAIL
              value: "${ADMIN_EMAIL}"
            - name: ADMIN_NAME
              value: "${ADMIN_NAME}"
            - name: CORTEX_CUSTOMER_PORTAL_BASE_URL
              value: "${APP_URL}"
            - name: CORTEX_SECRETS_KEY
              value: "${CORTEX_SECRETS_KEY}"
            - name: SPRING_JPA_SHOW_SQL
              value: "false"
            - name: JAVA_TOOL_OPTIONS
              value: "-XX:+UseContainerSupport -XX:MaxRAMPercentage=75.0 -XX:InitialRAMPercentage=50.0"
          readinessProbe:
            httpGet:
              path: /actuator/health/readiness
              port: 8081
            initialDelaySeconds: 25
            periodSeconds: 10
          livenessProbe:
            httpGet:
              path: /actuator/health/liveness
              port: 8081
            initialDelaySeconds: 60
            periodSeconds: 15
          resources:
            requests:
              memory: "768Mi"
              cpu: "500m"
            limits:
              memory: "1536Mi"
              cpu: "1500m"
