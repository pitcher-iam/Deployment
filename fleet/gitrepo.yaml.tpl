apiVersion: fleet.cattle.io/v1alpha1
kind: GitRepo
metadata:
  name: ${FLEET_GITREPO_NAME}
  namespace: ${FLEET_NAMESPACE}
spec:
  repo: ${GIT_REPO_URL}
  branch: ${GIT_DEPLOY_BRANCH}
  paths:
    - ${FLEET_BUNDLE_PATH}
  pollingInterval: ${FLEET_POLLING_INTERVAL}
  targets:
    - name: local
      clusterGroup: default
  # Private repo: create secret fleet-git-auth and uncomment:
  # clientSecretName: fleet-git-auth
