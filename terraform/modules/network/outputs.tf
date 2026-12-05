output "vnet_id" {
  value = azurerm_virtual_network.main.id
}

output "app_subnet_id" {
  value = azurerm_subnet.app.id
}

output "data_subnet_id" {
  value = azurerm_subnet.data.id
}

output "private_dns_zone_ids" {
  description = "IDs des zones DNS privées, indexés par sous-ressource (blob, queue, table)."
  value       = { for k, z in azurerm_private_dns_zone.storage : k => z.id }
}
