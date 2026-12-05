locals {
  registry_url = "https://${azurerm_container_registry.main.login_server}"
}

# --- Registre d'images Docker ------------------------------------------------
resource "azurerm_container_registry" "main" {
  name                = var.acr_name
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "Basic"
  # Pas de compte admin : les applications tirent les images via identité managée.
  admin_enabled = false
  tags          = var.tags
}

# --- Plan App Service partagé (Linux) ---------------------------------------
resource "azurerm_service_plan" "main" {
  name                = "asp-${var.name_prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  os_type             = "Linux"
  sku_name            = var.app_service_sku
  worker_count        = 1
  tags                = var.tags
}

# --- Calcul n°1 : application web (API + interface) -------------------------
resource "azurerm_linux_web_app" "web" {
  name                = "app-${var.name_prefix}-${var.suffix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = azurerm_service_plan.main.id
  https_only          = true

  virtual_network_subnet_id       = var.app_subnet_id
  key_vault_reference_identity_id = var.web_identity_id

  identity {
    type         = "UserAssigned"
    identity_ids = [var.web_identity_id]
  }

  site_config {
    always_on                                     = true
    vnet_route_all_enabled                        = true
    minimum_tls_version                           = "1.2"
    ftps_state                                    = "Disabled"
    health_check_path                             = "/health"
    health_check_eviction_time_in_min             = 5
    container_registry_use_managed_identity       = true
    container_registry_managed_identity_client_id = var.web_identity_client_id

    application_stack {
      docker_image_name   = "${var.web_image_name}:${var.image_tag}"
      docker_registry_url = local.registry_url
    }
  }

  # Configuration par variables d'environnement (12-Factor), secrets via Key Vault.
  app_settings = {
    WEBSITES_PORT                         = "8000"
    WEBSITES_ENABLE_APP_SERVICE_STORAGE   = "false"
    AZURE_CLIENT_ID                       = var.web_identity_client_id
    STORAGE_ACCOUNT_NAME                  = var.storage_account_name
    BLOB_CONTAINER_NAME                   = var.container_name
    QUEUE_NAME                            = var.queue_name
    TABLE_NAME                            = var.table_name
    SECRET_KEY                            = "@Microsoft.KeyVault(SecretUri=${var.secret_key_secret_uri})"
    APPLICATIONINSIGHTS_CONNECTION_STRING = "@Microsoft.KeyVault(SecretUri=${var.appinsights_secret_uri})"
  }

  tags = var.tags
}

# --- Calcul n°2 : worker événementiel (génération des certificats) ----------
resource "azurerm_linux_function_app" "worker" {
  name                = "func-${var.name_prefix}-${var.suffix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = azurerm_service_plan.main.id
  https_only          = true

  # Déclenchée par la file d'attente : aucun accès entrant public nécessaire.
  public_network_access_enabled   = false
  virtual_network_subnet_id       = var.app_subnet_id
  key_vault_reference_identity_id = var.func_identity_id
  functions_extension_version     = "~4"

  # Stockage de l hote Functions via identite managee (aucune cle).
  storage_account_name          = var.storage_account_name
  storage_uses_managed_identity = true

  identity {
    type         = "UserAssigned"
    identity_ids = [var.func_identity_id]
  }

  site_config {
    always_on                                     = true
    vnet_route_all_enabled                        = true
    minimum_tls_version                           = "1.2"
    ftps_state                                    = "Disabled"
    container_registry_use_managed_identity       = true
    container_registry_managed_identity_client_id = var.func_identity_client_id

    application_stack {
      docker {
        registry_url = local.registry_url
        image_name   = var.func_image_name
        image_tag    = var.image_tag
      }
    }
  }

  app_settings = {
    WEBSITES_ENABLE_APP_SERVICE_STORAGE = "false"
    AZURE_CLIENT_ID                     = var.func_identity_client_id

    # Stockage de l'hôte Functions via identité managée (aucune clé).
    AzureWebJobsStorage__credential = "managedidentity"
    AzureWebJobsStorage__clientId   = var.func_identity_client_id

    # Connexion du déclencheur de file d'attente (nom "QueueStorage" dans le code).
    QueueStorage__queueServiceUri = "https://${var.storage_account_name}.queue.core.windows.net"
    QueueStorage__credential      = "managedidentity"
    QueueStorage__clientId        = var.func_identity_client_id

    STORAGE_ACCOUNT_NAME                  = var.storage_account_name
    BLOB_CONTAINER_NAME                   = var.container_name
    QUEUE_NAME                            = var.queue_name
    TABLE_NAME                            = var.table_name
    APPLICATIONINSIGHTS_CONNECTION_STRING = "@Microsoft.KeyVault(SecretUri=${var.appinsights_secret_uri})"
  }

  tags = var.tags
}
