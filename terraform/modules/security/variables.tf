variable "name_prefix" {
  type = string
}

variable "key_vault_name" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "resource_group_id" {
  type = string
}

variable "tags" {
  type = map(string)
}

variable "required_tags" {
  type = list(string)
}

variable "admin_ips" {
  type = list(string)
}

variable "app_subnet_id" {
  type = string
}

variable "acr_id" {
  type = string
}

variable "storage_account_id" {
  type = string
}

variable "container_id" {
  type = string
}

variable "queue_id" {
  type = string
}

variable "table_id" {
  type = string
}

variable "appinsights_connection_string" {
  type      = string
  sensitive = true
}
