output "acr_id" {
  value = azurerm_container_registry.main.id
}

output "acr_name" {
  value = azurerm_container_registry.main.name
}

output "acr_login_server" {
  value = azurerm_container_registry.main.login_server
}

output "web_app_id" {
  value = azurerm_linux_web_app.web.id
}

output "web_app_name" {
  value = azurerm_linux_web_app.web.name
}

output "web_app_hostname" {
  value = azurerm_linux_web_app.web.default_hostname
}

output "function_app_id" {
  value = azurerm_linux_function_app.worker.id
}

output "function_app_name" {
  value = azurerm_linux_function_app.worker.name
}
