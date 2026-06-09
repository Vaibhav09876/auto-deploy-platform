# Resource Group
resource "azurerm_resource_group" "rg" {
  name     = var.resource_group
  location = var.location
}

# Virtual Network — private boundary; VNet is free, isolates DB and internal APIs
resource "azurerm_virtual_network" "vnet" {
  name                = "${var.app_name}-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

# Container App Environment Subnet — /23 (512 addresses) is Azure minimum for VNet injection
# This puts all Container Apps (frontend + backend) inside the private VNet
resource "azurerm_subnet" "cae_subnet" {
  name                 = "cae-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.0.0/23"]

  # Delegation required so Azure can inject the Container App Environment infrastructure
  delegation {
    name = "cae-delegation"
    service_delegation {
      name    = "Microsoft.App/environments"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

# Database Subnet — holds the Cosmos DB private endpoint; no public access
resource "azurerm_subnet" "db_subnet" {
  name                 = "db-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.2.0/24"]

  # Required to allow private endpoints to be placed in this subnet
  private_endpoint_network_policies = "Disabled"
}

# Private DNS Zone for Cosmos DB — resolves Cosmos hostname to private IP inside VNet
# Without this, the backend container cannot reach Cosmos DB through the private endpoint
resource "azurerm_private_dns_zone" "cosmos_dns" {
  name                = "privatelink.documents.azure.com"
  resource_group_name = azurerm_resource_group.rg.name
}

# Link DNS zone to VNet — makes the private DNS resolvable from inside the VNet
resource "azurerm_private_dns_zone_virtual_network_link" "cosmos_dns_link" {
  name                  = "${var.app_name}-cosmos-dns-link"
  private_dns_zone_name = azurerm_private_dns_zone.cosmos_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet.id
  resource_group_name   = azurerm_resource_group.rg.name
  registration_enabled  = false
}

# Cosmos DB Account — free tier (1 free account per subscription: 400 RU/s + 5 GB, $0)
# public_network_access_enabled = false means ONLY reachable via private endpoint inside VNet
resource "azurerm_cosmosdb_account" "cosmos" {
  name                          = "${var.app_name}-cosmos"
  resource_group_name           = azurerm_resource_group.rg.name
  location                      = azurerm_resource_group.rg.location
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  enable_free_tier              = true
  public_network_access_enabled = false

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = azurerm_resource_group.rg.location
    failover_priority = 0
  }
}

# Cosmos DB SQL Database — logical container holding all collections
resource "azurerm_cosmosdb_sql_database" "db" {
  name                = "${var.app_name}-db"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
}

# features collection — stores feature card documents shown on the homepage
resource "azurerm_cosmosdb_sql_container" "features" {
  name                = "features"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
  database_name       = azurerm_cosmosdb_sql_database.db.name
  partition_key_path  = "/id"
}

# stats collection — stores platform statistics (deployments, uptime, etc.)
resource "azurerm_cosmosdb_sql_container" "stats" {
  name                = "stats"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
  database_name       = azurerm_cosmosdb_sql_database.db.name
  partition_key_path  = "/id"
}

# info collection — stores platform metadata (name, version, company)
resource "azurerm_cosmosdb_sql_container" "info" {
  name                = "info"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
  database_name       = azurerm_cosmosdb_sql_database.db.name
  partition_key_path  = "/id"
}

# Private Endpoint — places Cosmos DB inside db_subnet, cutting off all public internet access
resource "azurerm_private_endpoint" "cosmos_pe" {
  name                = "${var.app_name}-cosmos-pe"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  subnet_id           = azurerm_subnet.db_subnet.id

  private_service_connection {
    name                           = "${var.app_name}-cosmos-psc"
    private_connection_resource_id = azurerm_cosmosdb_account.cosmos.id
    subresource_names              = ["Sql"]
    is_manual_connection           = false
  }

  # Register the private endpoint IP in the private DNS zone automatically
  private_dns_zone_group {
    name                 = "cosmos-dns-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.cosmos_dns.id]
  }
}

# Log Analytics Workspace for Container Apps Environment
resource "azurerm_log_analytics_workspace" "law" {
  name                = "${var.app_name}-law"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
}

# Azure Container Registry
resource "azurerm_container_registry" "acr" {
  name                = "${var.app_name}acr"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  sku                 = "Basic"
  admin_enabled       = true
}

# Container App Environment — injected into cae_subnet so apps can reach Cosmos DB privately
# Frontend still gets a public FQDN (external_enabled = true); backend remains internal only
resource "azurerm_container_app_environment" "cae" {
  name                       = "${var.app_name}-cae"
  location                   = azurerm_resource_group.rg.location
  resource_group_name        = azurerm_resource_group.rg.name
  log_analytics_workspace_id = azurerm_log_analytics_workspace.law.id

  # Wire CAE into the VNet — fixes the orphaned subnet issue
  infrastructure_subnet_id = azurerm_subnet.cae_subnet.id
}

# Backend Container App
resource "azurerm_container_app" "backend" {
  name                         = "${var.app_name}-backend"
  container_app_environment_id = azurerm_container_app_environment.cae.id
  resource_group_name          = azurerm_resource_group.rg.name
  revision_mode                = "Single"

  # Store Cosmos DB key as a Container App secret — injected as env var, never plain text
  secret {
    name  = "cosmos-key"
    value = azurerm_cosmosdb_account.cosmos.primary_key
  }

  template {
    registry {
      server   = azurerm_container_registry.acr.login_server
      username = azurerm_container_registry.acr.admin_username
      password = azurerm_container_registry.acr.admin_password
    }

    container {
      name   = "backend"
      # CHANGED: Uses var.backend_image_tag instead of the old shared image.
      # Build & push this image with: docker build -t <acr>/myapp-backend:latest ./backend
      image  = "${azurerm_container_registry.acr.login_server}/${var.backend_image_tag}"
      cpu    = 0.5
      memory = "1.0Gi"
      env {
        name  = "APP_NAME"
        value = var.app_name
      }
      env {
        # Cosmos DB HTTPS endpoint — resolves to private IP via VNet DNS
        name  = "COSMOS_ENDPOINT"
        value = azurerm_cosmosdb_account.cosmos.endpoint
      }
      env {
        # Cosmos DB database name passed so backend knows which DB to use
        name  = "COSMOS_DATABASE"
        value = azurerm_cosmosdb_sql_database.db.name
      }
      env {
        # Cosmos DB key referenced from secret block — never stored as plain env var
        name        = "COSMOS_KEY"
        secret_name = "cosmos-key"
      }
    }
  }

  ingress {
    external_enabled = false
    # 4000 is the Express port defined in backend/index.js
    target_port      = 4000
    traffic_weight {
      percentage      = 100
      latest_revision = true
    }
  }
}

# Frontend Container App
resource "azurerm_container_app" "frontend" {
  name                         = "${var.app_name}-frontend"
  container_app_environment_id = azurerm_container_app_environment.cae.id
  resource_group_name          = azurerm_resource_group.rg.name
  revision_mode                = "Single"

  template {
    registry {
      server   = azurerm_container_registry.acr.login_server
      username = azurerm_container_registry.acr.admin_username
      password = azurerm_container_registry.acr.admin_password
    }

    container {
      name   = "frontend"
      # CHANGED: Uses var.frontend_image_tag instead of the old shared image.
      # Build & push this image with: docker build -t <acr>/myapp-frontend:latest ./frontend
      image  = "${azurerm_container_registry.acr.login_server}/${var.frontend_image_tag}"
      cpu    = 0.5
      memory = "1.0Gi"
      env {
        name  = "BACKEND_URL"
        # Internal Container Apps DNS — backend is unreachable from the public internet
        value = "http://${azurerm_container_app.backend.name}"
      }
      env {
        name  = "APP_NAME"
        value = var.app_name
      }
    }
  }

  ingress {
    external_enabled = true
    # CHANGED: 8080 is the nginx (ModSecurity WAF) port exposed by frontend/Dockerfile
    target_port      = 8080
    traffic_weight {
      percentage      = 100
      latest_revision = true
    }
  }
}
