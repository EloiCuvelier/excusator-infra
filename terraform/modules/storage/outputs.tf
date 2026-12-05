output "storage_account_id" {
  value = azurerm_storage_account.main.id
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

# IDs ARM des sous-ressources, utilisés pour des attributions RBAC au plus juste.
output "container_id" {
  value = azurerm_storage_container.certificates.id
}

output "queue_id" {
  value = azapi_resource.queue.id
}

output "table_id" {
  value = azapi_resource.table.id
}
