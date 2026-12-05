# --- Général -----------------------------------------------------------------

variable "project" {
  description = "Nom court du projet, utilisé dans le nom des ressources."
  type        = string
  default     = "excusator"
}

variable "environment" {
  description = "Environnement déployé (prod, dev...)."
  type        = string
  default     = "prod"
}

variable "owner" {
  description = "Équipe propriétaire (tag obligatoire)."
  type        = string
}

variable "location" {
  description = "Région Azure."
  type        = string
  default     = "francecentral"
}

variable "admin_ips" {
  description = "IP publiques autorisées à administrer Storage et Key Vault (ex. IP de Cloud Shell). Passées en -var, jamais versionnées."
  type        = list(string)
  default     = []
}

# --- Réseau ------------------------------------------------------------------

variable "vnet_cidr" {
  description = "Plage d'adresses du VNet."
  type        = string
  default     = "10.10.0.0/16"
}

variable "app_subnet_cidr" {
  description = "Sous-réseau applicatif (intégration VNet App Service)."
  type        = string
  default     = "10.10.1.0/24"
}

variable "data_subnet_cidr" {
  description = "Sous-réseau données (private endpoints)."
  type        = string
  default     = "10.10.2.0/24"
}

# --- Stockage ----------------------------------------------------------------

variable "storage_replication_type" {
  description = "Réplication du compte de stockage applicatif."
  type        = string
  default     = "LRS"
}

variable "certificate_retention_days" {
  description = "Nombre de jours avant suppression automatique des certificats d'excuse."
  type        = number
  default     = 7
}

# --- Calcul ------------------------------------------------------------------

variable "app_service_sku" {
  description = "SKU du plan App Service (B1 minimum pour l'intégration VNet)."
  type        = string
  default     = "B1"
}

variable "image_tag" {
  description = "Tag des images Docker déployées."
  type        = string
  default     = "latest"
}

# --- Supervision -------------------------------------------------------------

variable "alert_email" {
  description = "Adresse e-mail qui reçoit les alertes."
  type        = string
}

variable "enable_budget_alert" {
  description = "Active l'alerte de budget (peut être indisponible sur Azure for Students)."
  type        = bool
  default     = false
}

variable "budget_amount" {
  description = "Budget mensuel en euros du groupe de ressources."
  type        = number
  default     = 30
}

variable "budget_start_date" {
  description = "Premier jour du mois de début du budget (format RFC3339)."
  type        = string
  default     = "2026-12-01T00:00:00Z"
}
