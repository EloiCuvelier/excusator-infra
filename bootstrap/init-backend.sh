#!/bin/bash
# Excusator - création du stockage du Terraform remote state.
# Étape manuelle unique (Terraform ne peut pas créer le stockage de son propre état).
# À lancer depuis Azure Cloud Shell : ./init-backend.sh [region]
set -e

PROJECT="excusator"
OWNER="equipe_gen_ex-Cloud"
RG="rg-tfstate-$PROJECT"
LOCATION="${1:-francecentral}"
SA="sttfexcusator$RANDOM"
TAGS="owner=$OWNER project=$PROJECT environment=prod"

az group create -n "$RG" -l "$LOCATION" --tags $TAGS

az storage account create -n "$SA" -g "$RG" -l "$LOCATION" \
  --sku Standard_LRS \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false \
  --tags $TAGS

az storage container-rm create --storage-account "$SA" -g "$RG" -n tfstate

echo "Backend créé : resource_group=$RG storage_account=$SA container=tfstate"
echo "Reporter storage_account_name dans terraform/backend.tf"
