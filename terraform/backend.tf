# Remote state dans Azure Storage (créé par bootstrap/init-backend.sh).
# Le verrouillage est assuré automatiquement par un bail (lease) sur le blob.
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-tfstate-excusator"
    storage_account_name = "sttfexcusator6660"
    container_name       = "tfstate"
    key                  = "prod.terraform.tfstate"
  }
}
