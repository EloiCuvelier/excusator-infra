# Configuration de l'environnement prod.
# Aucun secret ici. L'IP d'administration est passée en ligne de commande :
#   -var='admin_ips=["x.x.x.x"]'

project     = "excusator"
environment = "prod"
owner       = "equipe_gen_ex-Cloud" 
location    = "francecentral"

alert_email = "eloi.cuvelier@student.junia.com" 

app_service_sku            = "B1"
storage_replication_type   = "LRS"
certificate_retention_days = 7

enable_budget_alert = false
budget_amount       = 30
