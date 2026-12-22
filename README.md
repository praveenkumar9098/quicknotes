# QuickNotes

A tiny notes app, built to practise every DevOps topic from class:
Linux, Git, Docker, Compose, Azure, Terraform, Azure Pipelines, security scans,
Kubernetes (AKS), ArgoCD and monitoring.

```
Browser -> web (nginx, port 8080) -> api (Node.js Express, port 8000) -> PostgreSQL
```

## What is in each folder

| Folder | What it is | Topic |
|---|---|---|
| `api/` | Node.js API, its tests and Dockerfile | Node.js, Docker |
| `web/` | The web page and nginx settings | Docker |
| `compose.yaml` | Runs all 3 parts on your laptop | Docker Compose |
| `infra/terraform/` | Azure resources: 1 module, 3 environments | Terraform, Azure |
| `infra/scripts/` | Helper scripts for Terraform and Kubernetes | Bash |
| `azure-pipelines.yml` | The CI/CD pipeline | Azure Pipelines, scans |
| `k8s/` | Kubernetes files: base + nonprod + prod | Kubernetes, Kustomize |
| `argocd/` | Tells ArgoCD what to deploy | GitOps |
| `monitoring/` | Tells Prometheus to read the API's metrics | Monitoring |

## Run it on your laptop (Stage 2 of the guide)

```bash
cp .env.example .env              # your local settings (never committed)
docker compose up -d --build      # build and start db, api, web
docker compose ps                 # all 3 should be running
```

Open http://localhost:8080 and add a note.

```bash
curl http://localhost:8000/health     # {"status":"ok"}
curl http://localhost:8000/metrics    # numbers Prometheus will read
docker compose down                   # stop (add -v to delete the data too)
```

## Run the tests

```bash
cd api
npm ci        # install the exact library versions from package-lock.json
npm test      # 4 tests, no database needed
```

## Azure (Stages 4 onwards)

Follow the build guide. The short version:

```bash
az login
./infra/scripts/bootstrap-state.sh          # once: makes the Terraform state storage
export TFSTATE_SA=<name it printed>
./infra/scripts/tf.sh shared apply          # ACR
./infra/scripts/tf.sh nonprod apply         # network, Postgres, Key Vault, AKS
```

## Cost warning

AKS and Postgres cost money every hour. Destroy when you finish for the day:

```bash
./infra/scripts/tf.sh prod destroy
./infra/scripts/tf.sh nonprod destroy
./infra/scripts/tf.sh shared destroy
```

## Before you push

Replace `REPLACE_ME` in `azure-pipelines.yml` and the two `argocd/` files with your own values.
(The ones in `k8s/` are filled in by the pipeline, so leave those.)

```bash
grep -rn REPLACE_ME .
```
