apiVersion: v1
kind: ConfigMap
metadata:
  name: keycloak-realm-config
  namespace: cortex
data:
  cortex-realm.json: |
    {
      "id": "cortex",
      "realm": "cortex",
      "enabled": true,
      "users": [
        {
          "username": "owner",
          "enabled": true,
          "email": "owner@cortex.com",
          "firstName": "Business",
          "lastName": "Owner",
          "credentials": [
            {
              "type": "password",
              "value": "password",
              "temporary": false
            }
          ],
          "clientRoles": {
            "cortex-backend": ["OWNER"]
          }
        },
        {
          "username": "worker",
          "enabled": true,
          "email": "worker@cortex.com",
          "firstName": "Production",
          "lastName": "Worker",
          "credentials": [
            {
              "type": "password",
              "value": "password",
              "temporary": false
            }
          ],
          "clientRoles": {
            "cortex-backend": ["WORKER"]
          }
        },
        {
          "username": "sysadmin",
          "enabled": true,
          "email": "admin@cortex.com",
          "firstName": "System",
          "lastName": "Admin",
          "credentials": [
            {
              "type": "password",
              "value": "admin123",
              "temporary": false
            }
          ],
          "clientRoles": {
            "cortex-backend": ["SYSTEM_ADMIN"]
          }
        }
      ],
      "clients": [
        {
          "clientId": "cortex-backend",
          "enabled": true,
          "bearerOnly": false,
          "publicClient": false,
          "secret": "${KEYCLOAK_BACKEND_CLIENT_SECRET}",
          "redirectUris": [],
          "webOrigins": [],
          "standardFlowEnabled": false,
          "serviceAccountsEnabled": true
        },
        {
          "clientId": "cortex-frontend",
          "enabled": true,
          "publicClient": true,
          "redirectUris": [
            "${APP_URL}/*",
            "http://localhost:3000/*",
            "http://localhost:5173/*"
          ],
          "webOrigins": [
            "${APP_URL}",
            "http://localhost:3000",
            "http://localhost:5173"
          ],
          "standardFlowEnabled": true,
          "directAccessGrantsEnabled": true
        }
      ],
      "roles": {
        "client": {
          "cortex-backend": [
            { "name": "OWNER", "description": "Business Owner" },
            { "name": "MANAGER", "description": "Production Manager" },
            { "name": "WORKER", "description": "Production Worker" },
            { "name": "CUSTOMER", "description": "Customer Role" },
            { "name": "SYSTEM_ADMIN", "description": "Platform administrator" }
          ]
        }
      }
    }
