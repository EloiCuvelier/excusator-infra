resource "azurerm_storage_account" "main" {
  name                     = var.storage_account_name
  location                 = var.location
  resource_group_name      = var.resource_group_name
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = var.replication_type
  access_tier              = "Hot"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false

  # L'accès public est filtré : seuls les services Azure de confiance et les
  # IP d'administration passent. L'application passe par les private endpoints.
  public_network_access_enabled = true
  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices", "Logging", "Metrics"]
    ip_rules       = var.admin_ips
  }

  blob_properties {
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }

  tags = var.tags
}

# --- Stockage objet : certificats d'excuse (images PNG) ---------------------
# Créé via l'API de gestion (storage_account_id) : pas besoin d'accès réseau
# au plan de données.
resource "azurerm_storage_container" "certificates" {
  name                  = var.container_name
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# --- File d'attente : demandes de génération de certificat ------------------
resource "azapi_resource" "queue" {
  type      = "Microsoft.Storage/storageAccounts/queueServices/queues@2023-05-01"
  name      = var.queue_name
  parent_id = "${azurerm_storage_account.main.id}/queueServices/default"
  body = {
    properties = {}
  }
}

# --- Table : excuses générées et votes --------------------------------------
resource "azapi_resource" "table" {
  type      = "Microsoft.Storage/storageAccounts/tableServices/tables@2023-05-01"
  name      = var.table_name
  parent_id = "${azurerm_storage_account.main.id}/tableServices/default"
  body = {
    properties = {}
  }
}

# --- Cycle de vie : une excuse ne sert qu'une fois ---------------------------
resource "azurerm_storage_management_policy" "lifecycle" {
  storage_account_id = azurerm_storage_account.main.id

  rule {
    name    = "certificates-lifecycle"
    enabled = true

    filters {
      prefix_match = ["${var.container_name}/"]
      blob_types   = ["blockBlob"]
    }

    actions {
      base_blob {
        tier_to_cool_after_days_since_modification_greater_than = 2
        delete_after_days_since_modification_greater_than       = var.certificate_retention_days
      }
    }
  }
}

# --- Private endpoints dans le sous-réseau données --------------------------
resource "azurerm_private_endpoint" "storage" {
  for_each = toset(["blob", "queue", "table"])

  name                = "pe-${var.name_prefix}-${each.key}"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.data_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-${each.key}"
    private_connection_resource_id = azurerm_storage_account.main.id
    subresource_names              = [each.key]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [var.private_dns_zone_ids[each.key]]
  }
}
