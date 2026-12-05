output "key_vault_name" {
  value = azurerm_key_vault.main.name
}

output "web_identity_id" {
  value = azurerm_user_assigned_identity.web.id
}

output "web_identity_client_id" {
  value = azurerm_user_assigned_identity.web.client_id
}

output "func_identity_id" {
  value = azurerm_user_assigned_identity.func.id
}

output "func_identity_client_id" {
  value = azurerm_user_assigned_identity.func.client_id
}

# URI sans version : l'application suit automatiquement la dernière version.
output "secret_key_secret_uri" {
  value = azurerm_key_vault_secret.secret_key.versionless_id
}

output "appinsights_secret_uri" {
  value = azurerm_key_vault_secret.appinsights.versionless_id
}
