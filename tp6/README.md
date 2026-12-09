# TP6 – Terraform Modules : déploiement d'environnements Dev et Prod sur AWS

## 1. Présentation du projet

Ce TP a pour objectif de découvrir et de mettre en pratique les **modules Terraform** afin de factoriser du code d'infrastructure et de déployer plusieurs environnements AWS à partir d'une configuration réutilisable.

Le projet consiste à créer un module Terraform permettant de déployer une instance EC2 Ubuntu avec Nginx, puis à réutiliser ce module pour construire deux environnements indépendants :

- **DEV** : environnement de développement.
- **PROD** : environnement de production.

Chaque environnement dispose de ses propres paramètres, de ses propres ressources AWS et de son propre fichier d'état Terraform stocké dans un bucket S3.

Ce projet reprend les notions abordées dans les précédents travaux pratiques Terraform et les adapte à un environnement personnel AWS.

## 2. Objectifs pédagogiques

À travers ce TP, les objectifs sont les suivants :

- Comprendre le principe et l'intérêt des modules Terraform.
- Créer un module réutilisable.
- Déclarer et transmettre des variables à un module.
- Utiliser des fichiers `terraform.tfvars` pour séparer les paramètres du code.
- Déployer plusieurs environnements à partir d'un même module.
- Utiliser un backend S3 distant pour stocker les états Terraform.
- Séparer les états des environnements Dev et Prod.
- Utiliser les outputs pour récupérer les informations des ressources déployées.
- Automatiser l'installation d'un serveur web Nginx avec le provisioner `remote-exec`.
- Utiliser `local-exec` pour générer un fichier d'informations local.

## 3. Environnement technique

| Composant | Configuration |
|---|---|
| Système de travail | Windows avec WSL2 / Ubuntu |
| Terraform | 1.17.2 |
| Cloud Provider | AWS |
| Région AWS | us-east-1 |
| Provider Terraform AWS | hashicorp/aws 5.65.0 |
| Système des instances | Ubuntu Server 24.04 LTS |
| Type d'instance | t3.micro |
| Serveur Web | Nginx |
| Authentification AWS | AWS CLI |
| Authentification SSH | Paire de clés EC2 |
| Backend distant | Amazon S3 |
| Gestion de versions | Git / GitHub |

### Prérequis

Avant de commencer, disposer de :

- Un compte AWS.
- AWS CLI installé et configuré.
- Terraform installé.
- Un utilisateur IAM autorisé à gérer les ressources EC2, Security Groups, Elastic IP et le backend S3.
- Une paire de clés EC2 existante.
- La clé privée SSH correspondante disponible localement.

Vérification de Terraform :

```bash
terraform version
```

Vérification de l'identité AWS :

```bash
aws sts get-caller-identity
```

Vérification de la région configurée :

```bash
aws configure get region
```

La région utilisée pour ce TP est `us-east-1`.

## 4. Architecture du projet

La structure du projet est organisée autour d'un module partagé et de deux environnements indépendants.

```text
terraform-tp6/
│
├── dev/
│   ├── main.tf
│   ├── variables.tf
│   ├── terraform.tfvars
│   └── terraform.tfvars.example
│
├── modules/
│   └── ec2module/
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
│
├── prod/
│   ├── main.tf
│   ├── variables.tf
│   ├── terraform.tfvars
│   └── terraform.tfvars.example
│
├── .gitignore
└── README.md
```

Les fichiers `terraform.tfvars` sont créés localement à partir des modèles `.example`. Ils ne sont pas publiés sur GitHub.

### Rôle des différents dossiers

**modules/ec2module/**

Contient le code Terraform commun aux deux environnements. Il définit les ressources AWS à créer et les paramètres que le module peut recevoir.

**dev/**

Contient la configuration racine de l'environnement de développement. Elle appelle le module `ec2module` avec les paramètres propres à Dev.

**prod/**

Contient la configuration racine de l'environnement de production. Elle appelle le même module, mais avec des paramètres et des tags spécifiques à Prod.

## 5. Comprendre le fonctionnement des modules Terraform

Un module Terraform est un ensemble de fichiers de configuration regroupés dans un répertoire.

Il permet de réutiliser une même configuration sans devoir recopier les ressources dans plusieurs projets ou environnements.

Dans ce TP, le module `ec2module` est défini une seule fois :

```hcl
module "ec2" {
  source = "../modules/ec2module"
}
```

Les deux environnements appellent ce même module.

La différence entre Dev et Prod repose principalement sur les valeurs transmises au module :

- Le nom de l'instance.
- Le nom du Security Group.
- Les tags AWS.
- Le type d'instance, si nécessaire.

Cette organisation facilite la maintenance et l'évolution du code.

## 6. Création du module EC2

### 6.1. Déclaration des variables – modules/ec2module/variables.tf

Les variables définissent les paramètres que le module peut recevoir.

Les principales variables sont :

| Variable | Rôle |
|---|---|
| `instance_type` | Type de l'instance EC2 |
| `sg_name` | Nom du Security Group |
| `key_name` | Nom de la paire de clés AWS |
| `private_key_path` | Chemin local de la clé privée SSH |
| `aws_common_tag` | Tags appliqués aux ressources |

Le module peut ainsi être réutilisé sans modifier son code interne.

### 6.2. Ressources AWS – modules/ec2module/main.tf

Le module réalise plusieurs opérations.

**Recherche dynamique de l'AMI Ubuntu**

Une source de données `aws_ami` recherche la dernière image Ubuntu Server 24.04 publiée par Canonical.

L'identifiant de l'AMI n'a donc pas besoin d'être fixé manuellement dans le code.

**Création du Security Group**

Le Security Group autorise les connexions entrantes suivantes :

| Protocole | Port | Usage |
|---|---:|---|
| SSH | 22 | Administration distante |
| HTTP | 80 | Accès au serveur web |
| HTTPS | 443 | Accès HTTPS |

Le trafic sortant est autorisé.

**Création de l'instance EC2**

La ressource `aws_instance` utilise :

- L'AMI Ubuntu 24.04 recherchée dynamiquement.
- Le type d'instance transmis par variable.
- La paire de clés EC2.
- Le Security Group créé par le module.
- Les tags propres à l'environnement.

**Installation de Nginx avec remote-exec**

Le provisioner `remote-exec` se connecte à l'instance via SSH et exécute les commandes suivantes :

```bash
sudo apt-get update -y
sudo apt-get install -y nginx
sudo systemctl enable --now nginx
```

Le serveur Nginx est ainsi installé et démarré automatiquement.

**Création de l'Elastic IP**

La ressource `aws_eip` attribue une adresse IP publique fixe à l'instance EC2.

**Génération d'un fichier local avec local-exec**

Le provisioner `local-exec` exécute une commande sur la machine WSL2 afin de générer un fichier `infos_ec2.txt`.

Ce fichier contient notamment :

- L'adresse IP publique.
- L'identifiant de l'instance.
- La zone de disponibilité AWS.

Le fichier est généré dans le répertoire de travail Terraform de l'environnement concerné.

### 6.3. Déclaration des outputs – modules/ec2module/outputs.tf

Les outputs exposent les informations utiles produites par le module :

- `instance_id`
- `public_ip`
- `availability_zone`
- `nginx_url`

Les environnements Dev et Prod peuvent récupérer ces valeurs à travers `module.ec2`.

## 7. Configuration des environnements

### 7.1. Environnement DEV

Le fichier `dev/main.tf` contient :

- La version minimale de Terraform.
- La version du provider AWS.
- La configuration du backend S3.
- Le provider AWS.
- L'appel du module EC2.
- Les outputs de l'environnement.

L'appel du module transmet les valeurs déclarées dans les variables de l'environnement :

```hcl
module "ec2" {
  source = "../modules/ec2module"

  instance_type    = var.instance_type
  key_name         = var.key_name
  private_key_path = var.private_key_path
  sg_name          = var.sg_name
  aws_common_tag   = var.aws_common_tag
}
```

Le fichier `dev/variables.tf` déclare les variables utilisées par cette configuration.

Le fichier `dev/terraform.tfvars` contient leurs valeurs réelles.

### 7.2. Environnement PROD

Le fichier `prod/main.tf` reprend la même logique que Dev.

Il appelle le même module :

```hcl
module "ec2" {
  source = "../modules/ec2module"

  instance_type    = var.instance_type
  key_name         = var.key_name
  private_key_path = var.private_key_path
  sg_name          = var.sg_name
  aws_common_tag   = var.aws_common_tag
}
```

Les paramètres de production sont définis séparément dans `prod/variables.tf` et `prod/terraform.tfvars`.

### 7.3. Séparation du code et des paramètres

Le projet distingue trois responsabilités :

| Fichier | Responsabilité |
|---|---|
| `main.tf` | Décrit les ressources et appelle le module |
| `variables.tf` | Déclare les variables et leurs types |
| `terraform.tfvars` | Définit les valeurs propres à l'environnement |

Cette séparation permet de modifier les paramètres sans toucher à la logique de déploiement.

## 8. Utilisation des fichiers terraform.tfvars.example

Les fichiers `terraform.tfvars.example` sont des modèles destinés à documenter les paramètres attendus.

Ils peuvent être versionnés dans Git sans exposer les éventuelles valeurs sensibles des vrais fichiers de variables.

Création des fichiers locaux à partir des modèles :

```bash
cp dev/terraform.tfvars.example dev/terraform.tfvars
cp prod/terraform.tfvars.example prod/terraform.tfvars
```

Adapter ensuite les valeurs, notamment le chemin de la clé privée SSH.

Terraform charge automatiquement le fichier `terraform.tfvars` présent dans le répertoire courant.

Il est important de ne pas versionner les vrais fichiers `terraform.tfvars`.

## 9. Backend distant S3

Les deux environnements utilisent un même bucket S3 pour stocker leurs états Terraform.

Bucket utilisé :

```text
terraform-state-michtene-tp5-485100454949
```

Région :

```text
us-east-1
```

Les clés d'état sont différentes :

| Environnement | Clé S3 |
|---|---|
| Dev | tp6/dev/terraform.tfstate |
| Prod | tp6/prod/terraform.tfstate |

Cette séparation garantit que les deux environnements possèdent des états indépendants.

Configuration du backend :

```hcl
backend "s3" {
  bucket       = "terraform-state-michtene-tp5-485100454949"
  key          = "tp6/dev/terraform.tfstate"
  region       = "us-east-1"
  encrypt      = true
  use_lockfile = true
}
```

Dans Prod, seule la valeur de `key` change :

```hcl
key = "tp6/prod/terraform.tfstate"
```

L'option `use_lockfile = true` active le verrouillage de l'état à l'aide d'un fichier de verrouillage dans S3.

Le bucket doit exister avant l'initialisation du backend. L'utilisateur IAM doit disposer des autorisations nécessaires pour accéder au bucket, lire et écrire les états et gérer le verrouillage.

## 10. Déploiement de l'environnement DEV

Se placer dans le répertoire Dev :

```bash
cd dev
```

### Étape 1 – Initialisation

```bash
terraform init
```

Cette commande initialise le backend S3, télécharge le provider AWS et prépare le module.

### Étape 2 – Formatage

```bash
terraform fmt -recursive
```

Cette commande formate les fichiers Terraform.

### Étape 3 – Validation

```bash
terraform validate
```

Résultat attendu :

```text
Success! The configuration is valid.
```

### Étape 4 – Prévisualisation

```bash
terraform plan
```

Terraform affiche les ressources qui seront créées ou modifiées.

### Étape 5 – Déploiement

```bash
terraform apply
```

Confirmer avec `yes` lorsque Terraform le demande.

### Étape 6 – Vérification des outputs

```bash
terraform output
```

Les informations de l'instance EC2 sont affichées.

L'URL Nginx peut être récupérée avec :

```bash
terraform output -raw nginx_url
```

Tester le serveur web :

```bash
curl -I "$(terraform output -raw nginx_url)"
```

Une réponse HTTP réussie confirme que le serveur web est accessible.

## 11. Déploiement de l'environnement PROD

Après avoir vérifié l'environnement Dev, revenir à la racine du projet :

```bash
cd ..
```

Se placer dans Prod :

```bash
cd prod
```

Exécuter les mêmes étapes :

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
```

Confirmer avec `yes`.

Vérifier les outputs :

```bash
terraform output
```

Récupérer l'URL Nginx :

```bash
terraform output -raw nginx_url
```

Tester le serveur :

```bash
curl -I "$(terraform output -raw nginx_url)"
```

Les deux environnements sont désormais déployés indépendamment à partir du même module.

## 12. Vérification des ressources sur AWS

Dans la console AWS, région `us-east-1`, vérifier la présence de :

- Deux instances EC2 Ubuntu.
- Deux Security Groups distincts.
- Deux Elastic IP associées aux instances.
- Les tags permettant de distinguer Dev et Prod.

Vérifier également le contenu du bucket S3 :

```bash
aws s3 ls s3://terraform-state-michtene-tp5-485100454949/tp6/ --recursive
```

Les deux états Terraform doivent apparaître sous des clés distinctes.

## 13. Gestion des coûts et nettoyage

Les ressources AWS déployées peuvent générer des coûts.

Pour limiter les dépenses, il est recommandé de détruire les ressources lorsque les environnements ne sont plus nécessaires.

**Détruire l'environnement Dev :**

```bash
cd dev
terraform destroy
```

Confirmer avec `yes`.

**Détruire l'environnement Prod :**

```bash
cd ../prod
terraform destroy
```

Confirmer avec `yes`.

Chaque environnement doit être détruit depuis son propre répertoire, car chacun dispose de son état Terraform.

Après destruction, vérifier dans AWS que les instances EC2, les Elastic IP et les Security Groups créés par le projet ont bien été supprimés.

Les fichiers d'état conservés dans S3 ne sont pas automatiquement supprimés par `terraform destroy`. Ils peuvent être utiles pour l'historique et la traçabilité du projet.

Le fichier local `infos_ec2.txt` n'est pas non plus supprimé automatiquement.

## 14. Bonnes pratiques Git

Le fichier `.gitignore` permet d'éviter de publier les fichiers générés, les états Terraform et les informations sensibles.

Exemple :

```gitignore
# Terraform
**/.terraform/*
*.tfstate
*.tfstate.*
*.tfplan
crash.log
crash.*.log

# Variables sensibles
*.tfvars
!*.tfvars.example

# Clés privées
*.pem
*.key

# Fichiers générés localement
**/infos_ec2.txt
```

Le fichier `.terraform.lock.hcl` doit être conservé dans Git afin de verrouiller les versions des providers utilisées par le projet.

Les fichiers `.tf`, `.gitignore`, `README.md` et `terraform.tfvars.example` doivent être versionnés.

Commandes Git :

```bash
git status
git add .
git status
git commit -m "Add Terraform TP6 modules for dev and prod"
git push origin main
```

Pour la version utilisant les fichiers de variables :

```bash
git add .
git commit -m "Refactor TP6 using terraform.tfvars for dev and prod"
git push origin main
```

## 15. Points de vigilance et sécurité

Ce projet est un exercice pédagogique. Quelques choix doivent être renforcés avant toute utilisation en production réelle.

**Accès SSH**

Le Security Group utilisé dans cet exercice autorise SSH depuis `0.0.0.0/0` afin de simplifier les tests.

Dans un environnement réel, il faut limiter l'accès SSH à une adresse IP ou à un réseau d'administration autorisé.

**Clés privées**

Ne jamais publier une clé privée `.pem` dans GitHub.

Le chemin de la clé privée est un paramètre local transmis au module.

**Fichiers d'état**

Les fichiers d'état Terraform peuvent contenir des informations sensibles. Il est donc préférable de les conserver dans un backend distant sécurisé et de ne pas les publier dans un dépôt Git.

**Provisioners**

Les provisioners `remote-exec` et `local-exec` sont utilisés ici pour comprendre leur fonctionnement. Pour des infrastructures plus avancées, il est préférable d'étudier les solutions de configuration et de gestion de machines adaptées, comme cloud-init ou Ansible.

**Coûts AWS**

Deux instances EC2 et deux Elastic IP peuvent générer des coûts. Il faut vérifier les ressources actives et les tarifs AWS de la région utilisée.

## 16. Compétences acquises

À l'issue de ce TP, les compétences suivantes ont été mises en pratique :

- Structuration d'un projet Terraform avec des modules.
- Réutilisation du code Terraform entre plusieurs environnements.
- Déclaration et transmission de variables.
- Utilisation de fichiers `terraform.tfvars`.
- Utilisation de modèles `terraform.tfvars.example`.
- Déploiement d'instances EC2 sur AWS.
- Configuration de Security Groups et d'Elastic IP.
- Installation automatisée de Nginx avec SSH.
- Gestion des outputs Terraform.
- Stockage distant des états dans Amazon S3.
- Séparation des états Dev et Prod.
- Gestion du code source avec Git et GitHub.

## 17. Conclusion

Ce TP a permis de franchir une nouvelle étape dans l'apprentissage de Terraform.

Après avoir découvert la création de ressources AWS, les variables, les provisioners et le backend distant, ce projet introduit une notion essentielle de l'Infrastructure as Code : la modularisation.

Grâce au module `ec2module`, une seule configuration permet de déployer plusieurs environnements AWS indépendants.

Cette approche rend le code plus lisible, plus facile à maintenir et plus évolutif.

**Projet réalisé dans le cadre de mon apprentissage DevOps – Terraform et AWS.**