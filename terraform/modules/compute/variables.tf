variable "name_prefix" {
  type = string
}

variable "acr_name" {
  type = string
}

variable "suffix" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "tags" {
  type = map(string)
}

variable "app_service_sku" {
  type = string
}

variable "image_tag" {
  type = string
}

variable "web_image_name" {
  type    = string
  default = "excusator-web"
}

variable "func_image_name" {
  type    = string
  default = "excusator-func"
}

variable "app_subnet_id" {
  type = string
}

variable "web_identity_id" {
  type = string
}

variable "web_identity_client_id" {
  type = string
}

variable "func_identity_id" {
  type = string
}

variable "func_identity_client_id" {
  type = string
}

variable "storage_account_name" {
  type = string
}

variable "container_name" {
  type = string
}

variable "queue_name" {
  type = string
}

variable "table_name" {
  type = string
}

variable "secret_key_secret_uri" {
  type = string
}

variable "appinsights_secret_uri" {
  type = string
}
