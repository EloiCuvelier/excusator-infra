# Excusator — Infrastructure

Infrastructure Azure du projet **Excusator** (générateur d'excuses avec certificats officiels), décrite entièrement en Terraform.

- Dépôt de l'application : https://github.com/EloiCuvelier/excusator-app
- Rapport : [`docs/`](docs/)

## Architecture

| Domaine | Ressources |
|---|---|
| Réseau | VNet `10.10.0.0/16`, `snet-app` (10.10.1.0/24, intégration App Service), `snet-data` (10.10.2.0/24, private endpoints), 2 NSG, zones DNS privées |
| Stockage | Compte StorageV2 LRS : Blob `certificates` (cycle de vie : Cool à J+2, suppression à J+7), Queue `certificate-requests`, Table `excuses` ; private endpoints blob/queue/table |
| Calcul | Plan App Service Linux B1 : Web App (container `excusator-web`) + Function App (container `excusator-func`, déclencheur Queue) ; ACR Basic |
| Sécurité | 2 identités managées (web, func), Key Vault en mode RBAC, rôles au plus juste, 6 Policy Assignments (héritage + obligation des tags owner, project, environment) |
| Supervision | Log Analytics, Application Insights, test de disponibilité, 4 alertes (+ budget optionnel), Workbook « tableau de bord » |

## Organisation

```
bootstrap/init-backend.sh     # création manuelle unique du stockage du state
terraform/
  backend.tf providers.tf     # remote state + providers
  main.tf variables.tf outputs.tf
  env/prod.tfvars             # configuration prod (aucun secret)
  modules/
    network/  storage/  compute/  security/  monitoring/
.github/workflows/terraform-ci.yml   # fmt, validate, détection de secrets
docs/                         # rapport + captures
```

## Déployer depuis zéro

Toutes les commandes se lancent depuis **Azure Cloud Shell (Bash)**, où `az` et `terraform` sont déjà installés.

### 0. Initialisation (une seule fois)

```bash
./bootstrap/init-backend.sh francecentral
```

Reporter le nom du compte de stockage affiché dans `terraform/backend.tf`.

### 1. Infrastructure

```bash
cd terraform
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
MY_IP=$(curl -s https://ifconfig.me)

terraform init
terraform plan  -var-file=env/prod.tfvars -var="admin_ips=[\"$MY_IP\"]" -out=prod.tfplan
terraform apply prod.tfplan
```

`admin_ips` autorise l'IP de la machine qui déploie à accéder au Storage et au Key Vault (pare-feu en `Deny` par défaut). Elle n'est jamais versionnée.

À ce stade, les applications n'ont pas encore d'image : c'est normal qu'elles soient en erreur.

### 2. Images Docker (depuis le dépôt de l'application)

```bash
ACR=$(terraform output -raw acr_name)
cd ~/excusator-app
az acr build -r $ACR -t excusator-web:latest ./web
az acr build -r $ACR -t excusator-func:latest ./func
```

### 3. Redémarrage des applications

```bash
cd ~/excusator-infra/terraform
RG=$(terraform output -raw resource_group_name)
az webapp restart -g $RG -n $(terraform output -raw web_app_name)
az functionapp restart -g $RG -n $(terraform output -raw function_app_name)
terraform output app_url
```

## Détruire l'infrastructure

```bash
cd terraform
MY_IP=$(curl -s https://ifconfig.me)
terraform destroy -var-file=env/prod.tfvars -var="admin_ips=[\"$MY_IP\"]"
```

Le stockage du state (`rg-tfstate-excusator`) n'est pas géré par Terraform. Pour le supprimer en dernier :

```bash
az group delete -n rg-tfstate-excusator --yes
```

## Dépannage

| Symptôme | Cause probable / solution |
|---|---|
| `403 ForbiddenByFirewall` sur le Key Vault ou le Storage | L'IP de Cloud Shell change à chaque session : `az keyvault network-rule add -n <kv> --ip-address "$MY_IP/32"` et `az storage account network-rule add -g rg-excusator-prod --account-name <st> --ip-address "$MY_IP"`, puis relancer le plan |
| `403 AuthorizationFailure` sur le Storage ou le Key Vault | L'IP de Cloud Shell a changé : relancer avec `MY_IP=$(curl -s https://ifconfig.me)` |
| `RequestDisallowedByPolicy` | Une ressource n'a pas les tags `owner`, `project`, `environment` |
| `RequestDisallowedByAzure` | Région non autorisée par Azure for Students. Seule `norwayeast` accepte un plan B1 sur notre abonnement |
| Application « Application Error » après le build | Vérifier les journaux : `az webapp log tail -g $RG -n <web_app_name>` |
| Le worker ne traite pas la file | Le NSG bloque peut-être un flux sortant : désactiver temporairement la règle `Deny-Out-Internet` pour tester |

## Branches et contributions

- `main` est protégée : passage obligatoire par une Pull Request et CI verte.
- Une branche par fonctionnalité : `feat/network`, `fix/kv-access`…
- Commits au format [Conventional Commits](https://www.conventionalcommits.org/) : `feat(storage): add lifecycle policy`.
