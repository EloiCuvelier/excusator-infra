# Excusator — Infrastructure

Infrastructure Azure du projet **Excusator** (générateur d'excuses avec certificats officiels), décrite entièrement en Terraform.

- Application en ligne : https://app-excusator-prod-mmxjk.azurewebsites.net
- Dépôt de l'application : https://github.com/EloiCuvelier/excusator-app
- Rapport : [`docs/`](docs/)

## Architecture

Région : **Norway East** (`norwayeast`). Sur notre abonnement Azure for Students, c'est la seule région autorisée disposant d'un quota App Service B1 (quota à 0 en France Central). Le state Terraform reste en France Central.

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

## Opérations manuelles (initialisation uniquement)

Toutes les ressources du projet sont créées par Terraform, sauf :

1. **Le stockage du state Terraform** (`rg-tfstate-excusator`, compte `sttfexcusator6660`, conteneur `tfstate`), créé par `bootstrap/init-backend.sh` : Terraform ne peut pas créer le stockage de son propre état.
2. **Les droits de l'équipe** : rôle *Owner* sur l'abonnement pour chaque membre, avec une condition ABAC interdisant d'attribuer les rôles privilégiés. Ajouté dans le portail (Abonnement → Contrôle d'accès (IAM)).
3. **L'IP d'administration** sur le pare-feu du Key Vault et du Storage, ajoutée avec `az … network-rule add` lorsque l'IP de Cloud Shell change (voir Dépannage). Le `terraform apply` suivant remet le pare-feu conforme au code.

## Déployer depuis zéro

Toutes les commandes se lancent depuis **Azure Cloud Shell (Bash)**, où `az`, `git`, `gh` et `terraform` sont déjà installés.

### 0. Initialisation (une seule fois)

```bash
git clone https://github.com/EloiCuvelier/excusator-infra.git
cd excusator-infra
./bootstrap/init-backend.sh francecentral
```

Reporter le nom du compte de stockage affiché dans `terraform/backend.tf`.

### 1. Infrastructure

```bash
cd ~/excusator-infra/terraform
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
MY_IP=$(curl -s https://ifconfig.me)
TFV=(-var-file=env/prod.tfvars "-var=admin_ips=[\"$MY_IP\"]")

terraform init
terraform plan "${TFV[@]}" -out=prod.tfplan
terraform apply prod.tfplan
```

`admin_ips` autorise l'IP de la machine qui déploie à accéder au Storage et au Key Vault (pare-feu en `Deny` par défaut). Elle n'est jamais versionnée.

À ce stade, les applications n'ont pas encore d'image : c'est normal qu'elles soient en erreur.

### 2. Images Docker (depuis le dépôt de l'application)

```bash
ACR=$(terraform output -raw acr_name)
cd ~ && git clone https://github.com/EloiCuvelier/excusator-app.git
cd ~/excusator-app
az acr build -r $ACR -t excusator-web:latest  ./web
az acr build -r $ACR -t excusator-func:latest ./func
```

### 3. Redémarrage des applications

```bash
cd ~/excusator-infra/terraform
RG=$(terraform output -raw resource_group_name)
az webapp restart      -g $RG -n $(terraform output -raw web_app_name)
az functionapp restart -g $RG -n $(terraform output -raw function_app_name)
terraform output app_url
```

Attendre 2 à 3 minutes, puis ouvrir l'URL affichée.

### 4. Vérification

```bash
terraform plan "${TFV[@]}"
```

Doit afficher `No changes. Your infrastructure matches the configuration.`

## Détruire l'infrastructure

Dans une nouvelle session Cloud Shell, autoriser d'abord l'IP courante (sinon le `destroy` échoue en 403 sur le Key Vault) :

```bash
cd ~/excusator-infra/terraform
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
MY_IP=$(curl -s https://ifconfig.me)
TFV=(-var-file=env/prod.tfvars "-var=admin_ips=[\"$MY_IP\"]")
terraform init

az keyvault network-rule add -n $(terraform output -raw key_vault_name) --ip-address "$MY_IP/32" -o none
az storage account network-rule add -g $(terraform output -raw resource_group_name) \
  --account-name $(terraform output -raw storage_account_name) --ip-address "$MY_IP" -o none

terraform destroy "${TFV[@]}"
```

Le stockage du state (`rg-tfstate-excusator`) n'est pas géré par Terraform. Pour le supprimer en dernier :

```bash
az group delete -n rg-tfstate-excusator --yes
```

## Dépannage

| Symptôme | Cause probable / solution |
|---|---|
| `403 ForbiddenByFirewall` sur le Key Vault ou le Storage | L'IP de Cloud Shell change à chaque session : `az keyvault network-rule add -n <kv> --ip-address "$MY_IP/32"` et `az storage account network-rule add -g rg-excusator-prod --account-name <st> --ip-address "$MY_IP"`, puis relancer le plan |
| `404 Not Found` ou `Root object was present, but now absent` pendant l'`apply` | Délai de propagation d'Azure Resource Manager en Norway East : la ressource existe mais n'est pas encore lisible. Attendre 1 minute, puis `terraform import <adresse> <id>` pour chaque ressource concernée, `terraform untaint <adresse>` pour celles marquées *tainted*, et relancer le plan |
| `RequestDisallowedByPolicy` | Une ressource n'a pas les tags `owner`, `project`, `environment` |
| `RequestDisallowedByAzure` | Région non autorisée par Azure for Students. Seule `norwayeast` accepte un plan B1 sur notre abonnement |
| `Operation cannot be completed without additional quota` | Quota App Service à 0 dans la région : changer `location` dans `env/prod.tfvars` |
| Application « Application Error » après le build | Vérifier les journaux : `az webapp log tail -g $RG -n <web_app_name>` |
| Le worker ne traite pas la file | Le NSG bloque peut-être un flux sortant : désactiver temporairement la règle `Deny-Out-Internet` pour tester |

## Branches et contributions

- `main` est protégée par un ruleset : Pull Request obligatoire avec 1 approbation, checks `fmt + validate` et `Recherche de secrets` verts, pas de force push ni de suppression.
- Une branche par fonctionnalité : `feat/network`, `fix/kv-access`…
- Commits au format [Conventional Commits](https://www.conventionalcommits.org/) : `feat(storage): add lifecycle policy`.
