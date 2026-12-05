output "appinsights_connection_string" {
  value     = azurerm_application_insights.main.connection_string
  sensitive = true
}

output "log_analytics_name" {
  value = azurerm_log_analytics_workspace.main.name
}
