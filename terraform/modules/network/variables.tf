variable "name_prefix" {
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

variable "vnet_cidr" {
  type = string
}

variable "app_subnet_cidr" {
  type = string
}

variable "data_subnet_cidr" {
  type = string
}
