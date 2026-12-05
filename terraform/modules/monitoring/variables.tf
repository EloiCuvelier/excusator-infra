variable "name_prefix" {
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

variable "alert_email" {
  type = string
}

variable "web_app_id" {
  type = string
}

variable "web_app_hostname" {
  type = string
}

variable "function_app_id" {
  type = string
}

variable "enable_budget_alert" {
  type = bool
}

variable "budget_amount" {
  type = number
}

variable "budget_start_date" {
  type = string
}
