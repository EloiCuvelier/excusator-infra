locals {
  name_prefix = "${var.project}-${var.environment}"

  # Tags obligatoires appliqués à toutes les ressources (contrôlés par Azure Policy).
  tags = {
    owner       = var.owner
    project     = var.project
    environment = var.environment
    managed_by  = "terraform"
  }

  queue_name     = "certificate-requests"
  table_name     = "excuses"
  container_name = "certificates"
}

# Suffixe aléatoire pour les noms qui doivent être uniques au niveau mondial.
resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
  numeric = true
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = local.tags
}

module "network" {
  source = "./modules/network"

  name_prefix         = local.name_prefix
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  vnet_cidr        = var.vnet_cidr
  app_subnet_cidr  = var.app_subnet_cidr
  data_subnet_cidr = var.data_subnet_cidr
}

module "storage" {
  source = "./modules/storage"

  name_prefix          = local.name_prefix
  storage_account_name = "st${var.project}${random_string.suffix.result}"
  location             = var.location
  resource_group_name  = azurerm_resource_group.main.name
  tags                 = local.tags

  replication_type           = var.storage_replication_type
  admin_ips                  = var.admin_ips
  container_name             = local.container_name
  queue_name                 = local.queue_name
  table_name                 = local.table_name
  certificate_retention_days = var.certificate_retention_days

  data_subnet_id       = module.network.data_subnet_id
  private_dns_zone_ids = module.network.private_dns_zone_ids
}

module "monitoring" {
  source = "./modules/monitoring"

  name_prefix         = local.name_prefix
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  resource_group_id   = azurerm_resource_group.main.id
  tags                = local.tags

  alert_email         = var.alert_email
  web_app_id          = module.compute.web_app_id
  web_app_hostname    = module.compute.web_app_hostname
  function_app_id     = module.compute.function_app_id
  enable_budget_alert = var.enable_budget_alert
  budget_amount       = var.budget_amount
  budget_start_date   = var.budget_start_date
}

module "security" {
  source = "./modules/security"

  name_prefix         = local.name_prefix
  key_vault_name      = "kv-${var.project}-${random_string.suffix.result}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  resource_group_id   = azurerm_resource_group.main.id
  tags                = local.tags
  required_tags       = ["owner", "project", "environment"]

  admin_ips     = var.admin_ips
  app_subnet_id = module.network.app_subnet_id

  acr_id             = module.compute.acr_id
  storage_account_id = module.storage.storage_account_id
  container_id       = module.storage.container_id
  queue_id           = module.storage.queue_id
  table_id           = module.storage.table_id

  appinsights_connection_string = module.monitoring.appinsights_connection_string
}

module "compute" {
  source = "./modules/compute"

  name_prefix         = local.name_prefix
  acr_name            = "acr${var.project}${random_string.suffix.result}"
  suffix              = random_string.suffix.result
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  app_service_sku = var.app_service_sku
  image_tag       = var.image_tag
  app_subnet_id   = module.network.app_subnet_id

  web_identity_id         = module.security.web_identity_id
  web_identity_client_id  = module.security.web_identity_client_id
  func_identity_id        = module.security.func_identity_id
  func_identity_client_id = module.security.func_identity_client_id

  storage_account_name = module.storage.storage_account_name
  container_name       = local.container_name
  queue_name           = local.queue_name
  table_name           = local.table_name

  secret_key_secret_uri  = module.security.secret_key_secret_uri
  appinsights_secret_uri = module.security.appinsights_secret_uri
}
