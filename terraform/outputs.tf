output "frontend_url" {
  value       = azurerm_container_app.frontend.ingress[0].fqdn
  description = "The URL of the frontend application."
}

output "acr_login_server" {
  value       = azurerm_container_registry.acr.login_server
  description = "The login server for the Azure Container Registry"
}

output "acr_admin_username" {
  value       = azurerm_container_registry.acr.admin_username
  description = "The admin username for the Azure Container Registry"
}

output "acr_admin_password" {
  value       = azurerm_container_registry.acr.admin_password
  description = "The admin password for the Azure Container Registry"
  sensitive   = true
}

# Cosmos DB endpoint — shown after apply so you can verify the private endpoint was created
output "cosmosdb_endpoint" {
  value       = azurerm_cosmosdb_account.cosmos.endpoint
  description = "Cosmos DB endpoint (resolves to private IP inside VNet)"
}

# Cosmos DB database name — useful for seeding scripts or debugging
output "cosmosdb_database" {
  value       = azurerm_cosmosdb_sql_database.db.name
  description = "Cosmos DB SQL database name"
}
