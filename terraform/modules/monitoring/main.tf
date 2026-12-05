# =============================================================================
# Collecte : Log Analytics + Application Insights
# =============================================================================

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.name_prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 1 # garde-fou de coût
  tags                = var.tags
}

resource "azurerm_application_insights" "main" {
  name                = "appi-${var.name_prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = var.tags
}

# Journaux de plateforme envoyés vers Log Analytics.
resource "azurerm_monitor_diagnostic_setting" "web" {
  name                       = "diag-web"
  target_resource_id         = var.web_app_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AppServiceHTTPLogs"
  }
  enabled_log {
    category = "AppServiceConsoleLogs"
  }
  enabled_log {
    category = "AppServiceAppLogs"
  }
}

resource "azurerm_monitor_diagnostic_setting" "func" {
  name                       = "diag-func"
  target_resource_id         = var.function_app_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "FunctionAppLogs"
  }
}

# =============================================================================
# Alertes
# =============================================================================

resource "azurerm_monitor_action_group" "main" {
  name                = "ag-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  short_name          = "excusator"
  tags                = var.tags

  email_receiver {
    name                    = "equipe"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }
}

# --- Alerte 1 : disponibilité (test HTTP depuis plusieurs régions) ----------
resource "azurerm_application_insights_standard_web_test" "health" {
  name                    = "webtest-${var.name_prefix}-health"
  location                = var.location
  resource_group_name     = var.resource_group_name
  application_insights_id = azurerm_application_insights.main.id
  geo_locations           = ["emea-fr-pra-edge", "emea-nl-ams-azr", "emea-gb-db3-azr"]
  frequency               = 300
  timeout                 = 30
  enabled                 = true

  request {
    url = "https://${var.web_app_hostname}/health"
  }

  validation_rules {
    expected_status_code = 200
    ssl_check_enabled    = true
  }

  tags = merge(var.tags, {
    "hidden-link:${azurerm_application_insights.main.id}" = "Resource"
  })
}

resource "azurerm_monitor_metric_alert" "availability" {
  name                = "alert-${var.name_prefix}-availability"
  resource_group_name = var.resource_group_name
  scopes              = [azurerm_application_insights_standard_web_test.health.id, azurerm_application_insights.main.id]
  description         = "L'application ne répond plus depuis au moins 2 régions de test."
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"
  tags                = var.tags

  application_insights_web_test_location_availability_criteria {
    web_test_id           = azurerm_application_insights_standard_web_test.health.id
    component_id          = azurerm_application_insights.main.id
    failed_location_count = 2
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }
}

# --- Alerte 2 : erreurs HTTP 5xx ---------------------------------------------
resource "azurerm_monitor_metric_alert" "http_5xx" {
  name                = "alert-${var.name_prefix}-http5xx"
  resource_group_name = var.resource_group_name
  scopes              = [var.web_app_id]
  description         = "Plus de 5 erreurs serveur (5xx) en 5 minutes."
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"
  tags                = var.tags

  criteria {
    metric_namespace = "Microsoft.Web/sites"
    metric_name      = "Http5xx"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 5
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }
}

# --- Alerte 3 : latence élevée -----------------------------------------------
resource "azurerm_monitor_metric_alert" "latency" {
  name                = "alert-${var.name_prefix}-latency"
  resource_group_name = var.resource_group_name
  scopes              = [var.web_app_id]
  description         = "Temps de réponse moyen supérieur à 2 secondes."
  severity            = 3
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = var.tags

  criteria {
    metric_namespace = "Microsoft.Web/sites"
    metric_name      = "HttpResponseTime"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 2
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }
}

# --- Alerte 4 : exceptions applicatives (web + worker) ----------------------
resource "azurerm_monitor_metric_alert" "exceptions" {
  name                = "alert-${var.name_prefix}-exceptions"
  resource_group_name = var.resource_group_name
  scopes              = [azurerm_application_insights.main.id]
  description         = "Plus de 10 exceptions en 5 minutes (application ou worker)."
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"
  tags                = var.tags

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "exceptions/count"
    aggregation      = "Count"
    operator         = "GreaterThan"
    threshold        = 10
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }
}

# --- Alerte 5 (optionnelle) : budget -----------------------------------------
resource "azurerm_consumption_budget_resource_group" "main" {
  count = var.enable_budget_alert ? 1 : 0

  name              = "budget-${var.name_prefix}"
  resource_group_id = var.resource_group_id
  amount            = var.budget_amount
  time_grain        = "Monthly"

  time_period {
    start_date = var.budget_start_date
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThan"
    threshold_type = "Forecasted"
    contact_groups = [azurerm_monitor_action_group.main.id]
  }
}

# =============================================================================
# Tableau de bord : Azure Workbook basé sur Application Insights
# =============================================================================

resource "random_uuid" "workbook" {}

resource "azurerm_application_insights_workbook" "dashboard" {
  name                = random_uuid.workbook.result
  location            = var.location
  resource_group_name = var.resource_group_name
  display_name        = "Excusator - Tableau de bord"
  source_id           = lower(azurerm_application_insights.main.id)
  category            = "workbook"
  tags                = var.tags

  data_json = jsonencode({
    version = "Notebook/1.0"
    items = [
      {
        type = 1
        content = {
          json = "# Excusator - supervision\nRequêtes, erreurs, latence et activité du worker sur les dernières 24 h."
        }
        name = "titre"
      },
      {
        type = 3
        content = {
          version       = "KqlItem/1.0"
          query         = "requests\n| where cloud_RoleName !startswith \"func\"\n| summarize Requetes = count(), Erreurs = countif(toint(resultCode) >= 500) by bin(timestamp, 15m)\n| render timechart"
          size          = 0
          title         = "Requêtes HTTP et erreurs 5xx"
          timeContext   = { durationMs = 86400000 }
          queryType     = 0
          resourceType  = "microsoft.insights/components"
          visualization = "timechart"
        }
        name = "requetes"
      },
      {
        type = 3
        content = {
          version       = "KqlItem/1.0"
          query         = "requests\n| summarize P50 = percentile(duration, 50), P95 = percentile(duration, 95) by bin(timestamp, 15m)\n| render timechart"
          size          = 0
          title         = "Latence (ms) - P50 / P95"
          timeContext   = { durationMs = 86400000 }
          queryType     = 0
          resourceType  = "microsoft.insights/components"
          visualization = "timechart"
        }
        name = "latence"
      },
      {
        type = 3
        content = {
          version       = "KqlItem/1.0"
          query         = "requests\n| where operation_Name has \"generate_certificate\"\n| summarize Certificats = count(), Echecs = countif(success == false) by bin(timestamp, 1h)\n| render columnchart"
          size          = 0
          title         = "Certificats générés par le worker"
          timeContext   = { durationMs = 86400000 }
          queryType     = 0
          resourceType  = "microsoft.insights/components"
          visualization = "barchart"
        }
        name = "worker"
      },
      {
        type = 3
        content = {
          version       = "KqlItem/1.0"
          query         = "availabilityResults\n| summarize Disponibilite = round(100.0 * countif(success == 1) / count(), 2) by bin(timestamp, 1h)\n| render timechart"
          size          = 0
          title         = "Disponibilité (%)"
          timeContext   = { durationMs = 86400000 }
          queryType     = 0
          resourceType  = "microsoft.insights/components"
          visualization = "timechart"
        }
        name = "disponibilite"
      }
    ]
    fallbackResourceIds = [lower(azurerm_application_insights.main.id)]
  })
}
