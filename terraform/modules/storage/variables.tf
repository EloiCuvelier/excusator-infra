variable "name_prefix" {
  type = string
}

variable "storage_account_name" {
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

variable "replication_type" {
  type = string
}

variable "admin_ips" {
  type = list(string)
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

variable "certificate_retention_days" {
  type = number
}

variable "data_subnet_id" {
  type = string
}

variable "private_dns_zone_ids" {
  type = map(string)
}
