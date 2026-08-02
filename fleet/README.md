# Rancher Fleet — Cortex app bundle (CD)

Fleet continuously deploys the Cortex stack from this Git repository. No GitHub Actions or local CI runner — Rancher polls Git and applies the bundle.

## Layout

```
fleet/
├── install.sh              # Register GitRepo in the cluster (run once)
├── gitrepo.yaml.tpl        # GitRepo CR (rendered from .env)
└── bundle/                 # Fleet app bundle (this path is watched by Git)
    ├── fleet.yaml          # Bundle metadata (namespace, labels)
    ├── 00-namespace.yaml   # Rendered manifests (flat — Fleet requirement)
    └── …
```

## Configure `.env`

```sh
# Git remote Fleet watches (this deploy repo or monorepo URL)
GIT_REPO_URL=https://github.com/YOUR_ORG/Deployment.git
GIT_DEPLOY_BRANCH=master
FLEET_BUNDLE_PATH=fleet/bundle
FLEET_GITREPO_NAME=cortex
```

## One-time setup

```sh
./rancher-up.sh                    # Rancher + Fleet controller
./scripts/render-fleet.sh          # templates → fleet/bundle/*.yaml
git add fleet/bundle && git commit -m "fleet: initial bundle"
git push origin master             # required — Fleet reads from GitHub, not your laptop
./fleet/install.sh                 # register GitRepo in Rancher
```

> **Stalled / no resource found at fleet/bundle** — the bundle is not on GitHub yet. Run `git push` after `render-fleet.sh`.

## Continuous deployment workflow

1. Change app code or `.env` / templates
2. `./scripts/build.sh` (if images changed) and `./up.sh --skip-cluster` for local test, **or** build in your existing CI
3. `./scripts/render-fleet.sh`
4. `git commit` + `git push` to `GIT_DEPLOY_BRANCH`
5. Fleet detects the push and deploys to the `cortex` namespace

Check sync in Rancher: **Continuous Delivery → Git Repos → cortex**  
Or: `kubectl get gitrepo,bundles,bundledeployments -n fleet-default`

## Private GitHub repo

```sh
kubectl create secret generic fleet-git-auth -n fleet-default \
  --from-literal=username=git \
  --from-literal=password=YOUR_GITHUB_PAT
```

Uncomment `clientSecretName: fleet-git-auth` in `gitrepo.yaml.tpl`, then `./fleet/install.sh`.

## Imperative vs Fleet

| Command | Use when |
|---------|----------|
| `./up.sh` | Fast local iteration (kubectl apply) |
| `./scripts/render-fleet.sh` + git push | Fleet CD (Git is source of truth) |

Once Fleet owns the namespace, prefer the Fleet workflow for deploys.
