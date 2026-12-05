# TP3 – Déploiement dynamique d'une instance EC2 AWS avec Terraform

## 1. Présentation du projet

Ce mini-projet a pour objectif de déployer une instance EC2 sur AWS à l'aide de Terraform.

Contrairement à une configuration statique, nous allons utiliser des variables Terraform et une recherche dynamique de l'AMI afin de rendre notre infrastructure plus flexible et facilement modifiable.

### Objectifs

- Configurer Terraform et le provider AWS.
- Rechercher dynamiquement une AMI Ubuntu 24.04.
- Déployer une instance EC2.
- Créer un Security Group pour autoriser SSH, HTTP et HTTPS.
- Associer une Elastic IP à l'instance.
- Utiliser des variables pour rendre la configuration dynamique.
- Vérifier et gérer les ressources avec Terraform.

### Environnement technique

| Composant | Version / Configuration |
|---|---|
| Système de travail | Windows avec WSL2 / Ubuntu |
| Terraform | 1.17.2 |
| AWS Provider | 5.65.0 |
| Cloud Provider | Amazon Web Services |
| Région AWS | us-east-1 (N. Virginia) |
| AMI | Ubuntu Server 24.04 LTS |
| Instance EC2 | t3.micro |
| Key Pair | devops-michtene |

## 2. Prérequis

Avant de commencer, il faut disposer de :

- Un compte AWS actif.
- Terraform installé.
- AWS CLI installé et configuré.
- Un Key Pair EC2 existant.
- Un terminal Linux (WSL2 dans notre cas).

### Vérifier l'installation de Terraform

```bash
terraform version
```

Résultat attendu :

```text
Terraform v1.17.2
on linux_amd64
```

### Vérifier AWS CLI

```bash
aws --version
```

### Configurer les identifiants AWS

Si AWS CLI n'est pas encore configuré :

```bash
aws configure
```

Renseigner les informations demandées :

```text
AWS Access Key ID
AWS Secret Access Key
Default region name: us-east-1
Default output format: json
```

Les identifiants sont enregistrés dans la configuration AWS locale et ne doivent pas être inscrits directement dans les fichiers Terraform.

### Vérifier l'identité AWS

```bash
aws sts get-caller-identity
```

Cette commande permet de vérifier que l'authentification AWS fonctionne et d'identifier le compte utilisé.

## 3. Préparation du projet

Créer le répertoire du projet :

```bash
mkdir -p ~/projects/terraform-tp3
cd ~/projects/terraform-tp3
```

### Structure du projet

```text
terraform-tp3/
│
├── ec2.tf
├── variables.tf
├── terraform.tfvars
├── .gitignore
└── README.md
```

Les fichiers ont les responsabilités suivantes :

| Fichier | Description |
|---|---|
| ec2.tf | Configuration du provider, AMI et ressources AWS |
| variables.tf | Déclaration des variables Terraform |
| terraform.tfvars | Valeurs personnalisées des variables |
| .gitignore | Fichiers à exclure de Git |
| README.md | Documentation du projet |

## 4. Configuration Terraform

### 4.1. Fichier ec2.tf

Ce fichier contient la configuration principale de notre infrastructure.

Il comprend :

- La version de Terraform et du provider AWS.
- Le provider AWS.
- Une recherche dynamique de l'AMI Ubuntu 24.04.
- La création du Security Group.
- Le déploiement de l'instance EC2.
- L'association d'une Elastic IP.

```hcl
# =========================================================
# Terraform TP2 - AWS EC2
# Terraform v1.17.2
# AWS Provider v5.65.0
# =========================================================

terraform {
  required_version = ">= 1.17.2, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 5.65.0"
    }
  }
}

# PROVIDER AWS

provider "aws" {
  region = var.aws_region
}

# RECHERCHE DYNAMIQUE DE L'AMI UBUNTU 24.04

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# SECURITY GROUP

resource "aws_security_group" "allow_http_https" {
  name        = "ec2-michtene-tp3"
  description = "Allow SSH, HTTP and HTTPS traffic"

  ingress {
    description = "SSH access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP access"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS access"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.aws_common_tag
}

# EC2 INSTANCE

resource "aws_instance" "myec2" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type
  key_name      = var.key_name

  vpc_security_group_ids = [
    aws_security_group.allow_http_https.id
  ]

  tags = var.aws_common_tag
}

# ELASTIC IP

resource "aws_eip" "lb" {
  domain   = "vpc"
  instance = aws_instance.myec2.id

  tags = var.aws_common_tag
}
```

**Explications importantes :**

**Recherche dynamique de l'AMI**

Au lieu d'utiliser un identifiant AMI fixe, Terraform recherche automatiquement la dernière image Ubuntu 24.04 correspondant aux filtres définis.

Le numéro `099720109477` correspond au compte AWS officiel de Canonical, éditeur d'Ubuntu. Il ne s'agit pas de notre numéro de compte AWS.

**Security Group**

Les règles entrantes autorisent :

| Port | Protocole | Utilisation |
|---|---|---|
| 22 | TCP | SSH |
| 80 | TCP | HTTP |
| 443 | TCP | HTTPS |

La règle SSH autorise ici toutes les adresses IPv4, conformément à l'exemple pédagogique EazyTraining. Pour un environnement réel, il est préférable de limiter cet accès à son adresse IP publique.

**Elastic IP**

Une adresse IP publique statique est associée à notre instance EC2 grâce à la ressource `aws_eip`.

Attention : les adresses IPv4 publiques AWS sont facturables.

### 4.2. Fichier variables.tf

Ce fichier centralise les variables utilisées dans notre configuration.

```hcl
# VARIABLES TERRAFORM - AWS EC2

variable "aws_region" {
  type        = string
  description = "AWS deployment region"
  default     = "us-east-1"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t3.micro"
}

variable "key_name" {
  type        = string
  description = "AWS EC2 Key Pair name"
  default     = "devops-michtene"
}

variable "aws_common_tag" {
  type        = map(string)
  description = "Common tags applied to AWS resources"

  default = {
    Project     = "Terraform-TP3"
    Environment = "Dev"
    ManagedBy   = "Terraform"
  }
}
```

Les variables permettent de modifier les caractéristiques de notre infrastructure sans intervenir directement dans `ec2.tf`.

### 4.3. Fichier terraform.tfvars

Ce fichier contient les valeurs personnalisées utilisées par Terraform.

```hcl
# CUSTOM VALUES - TERRAFORM TP3

aws_region = "us-east-1"

instance_type = "t3.micro"

key_name = "devops-michtene"

aws_common_tag = {
  Name        = "ec2-michtene-tp3"
  Project     = "Terraform-TP3"
  Environment = "Dev"
  ManagedBy   = "Terraform"
}
```

L'intérêt est de pouvoir modifier facilement le type d'instance, la région ou les tags sans toucher au fichier principal.

Exemple : pour utiliser une instance `t3.small`, il suffit de modifier :

```hcl
instance_type = "t3.small"
```

## 5. Initialisation et validation du projet

Une fois les trois fichiers créés, nous pouvons passer aux vérifications.

### Étape 1 : Initialiser Terraform

```bash
terraform init
```

Cette commande initialise le répertoire de travail et télécharge le provider AWS correspondant à la version demandée.

### Étape 2 : Formater les fichiers

```bash
terraform fmt
```

Cette commande harmonise automatiquement la présentation des fichiers Terraform.

### Étape 3 : Valider la configuration

```bash
terraform validate
```

Résultat attendu :

```text
Success! The configuration is valid.
```

Cette commande vérifie la syntaxe et la cohérence de la configuration.

### Étape 4 : Examiner le plan de déploiement

```bash
terraform plan
```

Terraform analyse les ressources à créer, modifier ou supprimer.

Nous devons notamment retrouver :

- La recherche de l'AMI Ubuntu.
- La création du Security Group.
- La création de l'instance EC2.
- La création de l'Elastic IP.

**Important :** toujours vérifier le plan avant de déployer. Une modification de l'AMI peut provoquer le remplacement d'une instance EC2 existante.

## 6. Déploiement de l'infrastructure

Lorsque le plan est conforme à nos attentes, nous pouvons lancer :

```bash
terraform apply
```

Terraform affiche le plan puis demande une confirmation.

Saisir :

```text
yes
```

Terraform procède alors au déploiement des ressources sur AWS.

## 7. Vérification du déploiement

### Vérifier les ressources Terraform

```bash
terraform state list
```

Résultat attendu :

```text
data.aws_ami.ubuntu
aws_eip.lb
aws_instance.myec2
aws_security_group.allow_http_https
```

### Vérifier l'instance depuis AWS CLI

```bash
aws ec2 describe-instances \
  --region us-east-1 \
  --filters "Name=tag:Name,Values=ec2-michtene-tp3" \
  --query "Reservations[].Instances[].[InstanceId,State.Name,InstanceType,PublicIpAddress]" \
  --output table
```

Cette commande permet de récupérer :

- L'identifiant de l'instance.
- Son état.
- Son type.
- Son adresse IPv4 publique.

### Vérifier l'Elastic IP

```bash
aws ec2 describe-addresses \
  --region us-east-1 \
  --output table
```

### Tester la connexion SSH

Récupérer l'adresse IP publique de l'instance, puis exécuter :

```bash
ssh -i ~/.ssh/devops-michtene.pem ubuntu@IP_PUBLIQUE
```

Remplacer `IP_PUBLIQUE` par l'adresse obtenue précédemment et adapter le chemin du fichier PEM à son emplacement réel.

La première connexion peut demander de confirmer l'empreinte SSH du serveur.

## 8. Gestion du cycle de vie Terraform

Terraform permet de gérer les ressources après leur création.

### Afficher l'état actuel

```bash
terraform show
```

### Lister les ressources

```bash
terraform state list
```

### Vérifier les modifications éventuelles

```bash
terraform plan
```

### Appliquer les modifications

```bash
terraform apply
```

### Détruire l'infrastructure

Lorsque le TP est terminé et que l'on souhaite supprimer les ressources créées :

```bash
terraform destroy
```

Confirmer avec :

```text
yes
```

Cette commande supprime les ressources gérées par la configuration Terraform, notamment l'instance EC2, le Security Group et l'Elastic IP.

Attention : la suppression d'une instance peut entraîner la perte de données stockées sur ses volumes non conservés.

## 9. Fichier .gitignore

Pour éviter de publier des fichiers locaux ou sensibles sur GitHub, ajouter un fichier `.gitignore` :

```gitignore
# Terraform
.terraform/
*.tfstate
*.tfstate.*

# Plans Terraform
*.tfplan

# Fichiers de variables
*.tfvars
!terraform.tfvars.example

# Logs
crash.log
crash.*.log

# Secrets et clés privées
.secrets/
*.pem
*.key
```

Le fichier `.terraform.lock.hcl` doit être conservé dans Git afin de garantir la cohérence des versions des providers utilisées.

Ne jamais publier les identifiants AWS, les clés privées ou les fichiers d'état Terraform.

## 10. Résumé des principales commandes

| Commande | Fonction |
|---|---|
| `terraform version` | Vérifier la version de Terraform |
| `aws --version` | Vérifier AWS CLI |
| `aws sts get-caller-identity` | Vérifier l'identité AWS |
| `terraform init` | Initialiser le projet |
| `terraform fmt` | Formater les fichiers |
| `terraform validate` | Valider la configuration |
| `terraform plan` | Prévisualiser les changements |
| `terraform apply` | Déployer l'infrastructure |
| `terraform show` | Afficher l'état détaillé |
| `terraform state list` | Lister les ressources |
| `terraform destroy` | Détruire l'infrastructure |

## 11. Conclusion

Ce mini-projet a permis de découvrir les principales fonctionnalités de Terraform pour automatiser le déploiement d'une infrastructure AWS.

Nous sommes passés d'une configuration statique avec un identifiant AMI fixe à une configuration plus dynamique reposant sur :

- Les variables Terraform.
- Les fichiers `.tfvars`.
- Les Data Sources pour rechercher dynamiquement une AMI.
- Les ressources AWS EC2.
- Les Security Groups.
- Les Elastic IP.

Cette organisation constitue une première approche de l'Infrastructure as Code (IaC) et une bonne base pour des projets DevOps plus avancés.

**Projet : TP3 – Déploiement dynamique AWS EC2 avec Terraform**

**Région :** us-east-1

**Instance :** t3.micro

**AMI :** Ubuntu Server 24.04 LTS