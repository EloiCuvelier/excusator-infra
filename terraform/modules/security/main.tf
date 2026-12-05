data "azurerm_client_config" "current" {}

# =============================================================================
# Identités managées (une par composant : moindre privilège)
# =============================================================================

resource "azurerm_user_assigned_identity" "web" {
  name                = "id-${var.name_prefix}-web"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

resource "azurerm_user_assigned_identity" "func" {
  name                = "id-${var.name_prefix}-func"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# =============================================================================
# Key Vault (mode RBAC)
# =============================================================================

resource "azurerm_key_vault" "main" {
  name                = var.key_vault_name
  location            = var.location
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  enable_rbac_authorization  = true
  soft_delete_retention_days = 7
  # Désactivé pour pouvoir détruire et redéployer librement pendant le projet.
  purge_protection_enabled = false

  public_network_access_enabled = true
  network_acls {
    default_action             = "Deny"
    bypass                     = "AzureServices"
    ip_rules                   = [for ip in var.admin_ips : "${ip}/32"]
    virtual_network_subnet_ids = [var.app_subnet_id]
  }

  tags = var.tags
}

# L'identité qui exécute Terraform doit pouvoir écrire les secrets.
resource "azurerm_role_assignment" "deployer_kv_secrets_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Laisse le temps à l'attribution RBAC de se propager.
resource "time_sleep" "wait_rbac" {
  depends_on      = [azurerm_role_assignment.deployer_kv_secrets_officer]
  create_duration = "60s"
}

resource "random_password" "secret_key" {
  length  = 48
  special = false
}

resource "azurerm_key_vault_secret" "secret_key" {
  name         = "flask-secret-key"
  value        = random_password.secret_key.result
  key_vault_id = azurerm_key_vault.main.id
  content_type = "text/plain"
  depends_on   = [time_sleep.wait_rbac]
}

resource "azurerm_key_vault_secret" "appinsights" {
  name         = "appinsights-connection-string"
  value        = var.appinsights_connection_string
  key_vault_id = azurerm_key_vault.main.id
  content_type = "text/plain"
  depends_on   = [time_sleep.wait_rbac]
}

# =============================================================================
# RBAC - identité web
# =============================================================================

resource "azurerm_role_assignment" "web_acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.web.principal_id
}

# Lecture seule, et seulement sur le conteneur des certificats.
resource "azurerm_role_assignment" "web_blob_reader" {
  scope                = var.container_id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.web.principal_id
}

# Envoi de messages uniquement, sur une seule file.
resource "azurerm_role_assignment" "web_queue_sender" {
  scope                = var.queue_id
  role_definition_name = "Storage Queue Data Message Sender"
  principal_id         = azurerm_user_assigned_identity.web.principal_id
}

resource "azurerm_role_assignment" "web_table" {
  scope                = var.table_id
  role_definition_name = "Storage Table Data Contributor"
  principal_id         = azurerm_user_assigned_identity.web.principal_id
}

resource "azurerm_role_assignment" "web_kv_secrets_user" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.web.principal_id
}

# =============================================================================
# RBAC - identité func (worker)
# =============================================================================

resource "azurerm_role_assignment" "func_acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# Requis par le runtime Azure Functions (verrous et état de l'hôte).
resource "azurerm_role_assignment" "func_blob_owner" {
  scope                = var.storage_account_id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# Lecture/suppression des messages + file "poison" créée par le runtime.
resource "azurerm_role_assignment" "func_queue" {
  scope                = var.storage_account_id
  role_definition_name = "Storage Queue Data Contributor"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

resource "azurerm_role_assignment" "func_table" {
  scope                = var.table_id
  role_definition_name = "Storage Table Data Contributor"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

resource "azurerm_role_assignment" "func_kv_secrets_user" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# =============================================================================
# Gouvernance : tags obligatoires imposés par Azure Policy
# =============================================================================

# 1) Modify : copie le tag du groupe de ressources sur les ressources qui ne
#    l'ont pas. Indispensable pour les ressources créées par Azure lui-même
#    (ex. carte réseau d'un private endpoint), que Terraform ne peut pas taguer.
#    Azure évalue les effets Modify avant les effets Deny.
data "azurerm_policy_definition" "inherit_tag" {
  display_name = "Inherit a tag from the resource group if missing"
}

resource "azurerm_resource_group_policy_assignment" "inherit_tag" {
  for_each = toset(var.required_tags)

  name                 = "inherit-tag-${each.key}"
  display_name         = "Héritage du tag ${each.key} depuis le groupe de ressources"
  resource_group_id    = var.resource_group_id
  policy_definition_id = data.azurerm_policy_definition.inherit_tag.id
  location             = var.location

  # Identité exigée par Azure pour toute affectation d'effet Modify.
  identity {
    type = "SystemAssigned"
  }

  parameters = jsonencode({
    tagName = { value = each.key }
  })
}

# 2) Deny : refuse toute ressource qui n'a toujours pas le tag.
data "azurerm_policy_definition" "require_tag" {
  display_name = "Require a tag on resources"
}

resource "azurerm_resource_group_policy_assignment" "require_tag" {
  for_each = toset(var.required_tags)

  name                 = "require-tag-${each.key}"
  display_name         = "Tag obligatoire : ${each.key}"
  description          = "Refuse la création de ressources sans le tag '${each.key}'."
  resource_group_id    = var.resource_group_id
  policy_definition_id = data.azurerm_policy_definition.require_tag.id

  parameters = jsonencode({
    tagName = { value = each.key }
  })

  depends_on = [azurerm_resource_group_policy_assignment.inherit_tag]
}
