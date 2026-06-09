# Auto-Deploy Platform — Azure Container Apps POC

A self-service deployment platform that provisions a fully secured Azure infrastructure using Terraform. It deploys a split **frontend (WAF) + backend (API)** architecture backed by **Azure Cosmos DB** with full **VNet isolation** and a **private registry (ACR)**.

---

## Architecture Overview

```
Internet
   │
   ▼
[ Frontend Container App ]  — public, port 8080
  OWASP ModSecurity WAF (nginx)
  Node.js render server (port 3000, internal)
   │  internal DNS
   ▼
[ Backend Container App ]   — internal only, port 4000
  Node.js Express API
   │  private endpoint (VNet)
   ▼
[ Azure Cosmos DB ]         — no public access
```

| Component | Technology |
|---|---|
| Container hosting | Azure Container Apps |
| Container registry | Azure Container Registry (ACR) |
| Database | Azure Cosmos DB (Free Tier, NoSQL) |
| WAF | OWASP ModSecurity CRS (nginx, frontend only) |
| Network | Azure VNet + Private Endpoints |
| Infrastructure as Code | Terraform (azurerm ~3.0) |
| Remote state | Azure Blob Storage (per-app key) |

---

## Project Structure

```
.
├── frontend/
│   ├── src/index.js          # Node.js server — fetches backend, renders HTML
│   ├── package.json
│   └── Dockerfile            # OWASP ModSecurity WAF base image, exposes 8080
│
├── backend/
│   ├── index.js              # Express server — seeds and queries Cosmos DB
│   ├── src/
│   │   ├── routes/api.js     # GET /api/features, /api/stats, /api/info
│   │   └── data/platform.js  # Seed data (features, stats, platform info)
│   ├── package.json
│   └── Dockerfile            # Plain node:18-alpine, exposes 4000
│
├── terraform/
│   ├── main.tf               # All Azure resources
│   ├── variables.tf          # Input variables
│   ├── outputs.tf            # Frontend URL, ACR login, Cosmos DB endpoint
│   ├── provider.tf           # azurerm provider + remote backend (dynamic key)
│   ├── terraform.tfvars.example  # Template — copy to terraform.tfvars
│   └── terraform.tfvars      # !! GITIGNORED — never commit !!
│
├── config.yml                # App metadata (app_name, port, subdomain)
└── .gitignore
```

---

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/downloads) >= 1.3
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) (logged in with Contributor access)
- [Docker](https://docs.docker.com/get-docker/) (to build and push images)

---

## First-Time Setup

### 1. Create Terraform remote state storage

This only needs to be done once per Azure subscription.

```bash
az group create --name tfstate-rg --location "East US"

az storage account create \
  --name tfstatedeployfw2 \
  --resource-group tfstate-rg \
  --location "East US" \
  --sku Standard_LRS

az storage container create \
  --name tfstate \
  --account-name tfstatedeployfw2
```

### 2. Configure your app variables

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` — set values specific to your deployment:

```hcl
app_name             = "myapp"           # alphanumeric only, no hyphens (used for ACR name)
port                 = 3000
subdomain            = "myapp.poc.xoriant.com"
location             = "East US"
resource_group       = "myapp-rg"
acr_name             = "myappacr"        # globally unique, alphanumeric, 5-50 chars
frontend_image_tag   = "myapp-frontend:latest"
backend_image_tag    = "myapp-backend:latest"
```

> **ACR name rule:** Must be globally unique, alphanumeric only, no hyphens, 5–50 characters.

---

## Deployment Steps

### Step 1 — Initialize Terraform with a per-app state key

```bash
cd terraform
terraform init -backend-config="key=myapp/terraform.tfstate"
```

### Step 2 — Provision ACR first (needed to push images)

```bash
terraform apply \
  -target=azurerm_resource_group.rg \
  -target=azurerm_container_registry.acr \
  -auto-approve
```

### Step 3 — Build and push Docker images to ACR

```bash
# Get ACR login server from Terraform output
ACR=$(terraform output -raw acr_login_server)

# Log in to ACR
az acr login --name <acr_name>

# Build and push backend
docker build -t $ACR/myapp-backend:latest ../backend
docker push $ACR/myapp-backend:latest

# Build and push frontend
docker build -t $ACR/myapp-frontend:latest ../frontend
docker push $ACR/myapp-frontend:latest
```

### Step 4 — Provision remaining infrastructure

```bash
terraform apply -auto-approve
```

### Step 5 — Get the public URL

```bash
terraform output frontend_url
```

Open the URL in a browser — the frontend is served through the WAF on port 8080.

---

## API Endpoints (Backend — internal only)

| Method | Path | Description |
|---|---|---|
| `GET` | `/api/features` | Platform feature cards |
| `GET` | `/api/stats` | Deployment statistics |
| `GET` | `/api/info` | Platform metadata |
| `GET` | `/health` | Health check (used by ACA probes) |

---

## Cosmos DB — Free Tier Note

This project enables **Cosmos DB Free Tier** (`enable_free_tier = true`), which is limited to **one per Azure subscription**.

Before applying, check if free tier is already in use:

```bash
az cosmosdb list --query "[?enableFreeTier==true]" --output table
```

If it is already used, edit `terraform/main.tf` and set `enable_free_tier = false` in the `azurerm_cosmosdb_account` resource.

---

## Teardown

To avoid ongoing charges, destroy all resources when done:

```bash
cd terraform
terraform destroy -auto-approve
```

> Estimated cost for a 10-day POC run: ~$4–5 USD.

---

## Security Notes

- **`.gitignore` enforces:** `terraform.tfvars`, `terraform.tfstate`, `terraform.tfstate.backup`, `.terraform/` are all excluded from git.
- **Cosmos DB** has `public_network_access_enabled = false` — only reachable via private endpoint inside the VNet.
- **Backend Container App** has `external_enabled = false` — not reachable from the internet.
- **WAF** (OWASP ModSecurity CRS, `SecRuleEngine On`) runs only in the frontend container.
- **ACR credentials** are stored as secrets in Container Apps — never in environment variables.
- **Cosmos DB key** is stored as a Container Apps secret and injected as `COSMOS_KEY` env var.

