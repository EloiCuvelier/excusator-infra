output "app_url" {
  description = "URL publique de l'application."
  value       = "https://${module.compute.web_app_hostname}"
}

output "resource_group_name" {
  description = "Groupe de ressources du projet."
  value       = azurerm_resource_group.main.name
}

output "acr_name" {
  description = "Nom de l'Azure Container Registry (pour az acr build)."
  value       = module.compute.acr_name
}

output "acr_login_server" {
  description = "Serveur de connexion de l'ACR."
  value       = module.compute.acr_login_server
}

output "web_app_name" {
  description = "Nom de l'App Service web."
  value       = module.compute.web_app_name
}

output "function_app_name" {
  description = "Nom de la Function App (worker)."
  value       = module.compute.function_app_name
}

output "storage_account_name" {
  description = "Compte de stockage applicatif."
  value       = module.storage.storage_account_name
}

output "key_vault_name" {
  description = "Nom du Key Vault."
  value       = module.security.key_vault_name
}

output "log_analytics_workspace" {
  description = "Espace Log Analytics."
  value       = module.monitoring.log_analytics_name
}
