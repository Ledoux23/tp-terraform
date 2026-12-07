# TP4 – Terraform Provisioners : Déploiement EC2 et installation automatique de Nginx

## 1. Présentation du TP

Ce TP a pour objectif de découvrir les **Provisioners Terraform** à travers le déploiement automatisé d'une instance EC2 sur AWS.

Nous allons créer une instance Ubuntu 24.04, installer automatiquement le serveur Web Nginx, puis récupérer les informations de notre infrastructure dans un fichier local.

Nous allons utiliser deux types de Provisioners :

- `remote-exec` : exécuter des commandes directement sur le serveur distant via SSH.
- `local-exec` : exécuter des commandes sur la machine locale qui lance Terraform.

### Objectifs pédagogiques

À la fin de ce TP, nous serons capables de :

- Utiliser les variables Terraform pour rendre une configuration dynamique.
- Rechercher automatiquement une AMI Ubuntu sur AWS.
- Créer une instance EC2 et son Security Group.
- Configurer une connexion SSH entre Terraform et EC2.
- Installer automatiquement Nginx avec `remote-exec`.
- Exécuter une commande locale avec `local-exec`.
- Générer un fichier contenant les informations de l'instance.
- Vérifier le fonctionnement du serveur Web.

## 2. Environnement technique

| Composant | Configuration |
|---|---|
| Machine de travail | Windows avec WSL2 |
| Distribution Linux | Ubuntu |
| Terraform | 1.17.2 |
| AWS Provider | 5.65.0 |
| Cloud Provider | AWS |
| Région AWS | us-east-1 |
| Système EC2 | Ubuntu Server 24.04 LTS |
| Propriétaire de l'AMI | Canonical |
| Type d'instance | t3.micro |
| Key Pair | devops-michtene |
| Utilisateur SSH | ubuntu |
| Serveur Web | Nginx |

## 3. Prérequis

Avant de commencer, nous devons disposer de :

- Un compte AWS actif.
- Terraform installé.
- AWS CLI installé et configuré.
- Un Key Pair EC2 existant.
- La clé privée correspondant au Key Pair.
- Un terminal WSL2 Ubuntu.

### 3.1. Vérifier Terraform

```bash
terraform version
```

Résultat attendu :

```text
Terraform v1.17.2
on linux_amd64
```

### 3.2. Vérifier AWS CLI

```bash
aws --version
```

### 3.3. Vérifier la connexion AWS

```bash
aws sts get-caller-identity
```

Cette commande permet de vérifier que notre utilisateur IAM est correctement authentifié.

### 3.4. Vérifier la région AWS

```bash
aws configure get region
```

Résultat attendu :

```text
us-east-1
```

### 3.5. Vérifier le Key Pair

```bash
aws ec2 describe-key-pairs \
  --key-names devops-michtene \
  --region us-east-1
```

Le Key Pair doit exister dans la région utilisée pour le déploiement.

## 4. Préparation du projet

Créer le répertoire du TP4 :

```bash
mkdir -p ~/projects/terraform-tp4
cd ~/projects/terraform-tp4
```

### Structure du projet

```text
terraform-tp4/
│
├── ec2.tf
├── variables.tf
├── terraform.tfvars
├── .gitignore
├── README.md
└── infos_ec2.txt       # Généré automatiquement
```

Les fichiers Terraform sont organisés de la manière suivante :

| Fichier | Rôle |
|---|---|
| ec2.tf | Configuration du provider et ressources AWS |
| variables.tf | Déclaration des variables |
| terraform.tfvars | Valeurs des variables |
| .gitignore | Exclusion des fichiers sensibles et générés |
| README.md | Documentation du TP |
| infos_ec2.txt | Informations de l'instance générées par local-exec |

## 5. Configuration Terraform

### 5.1. Fichier ec2.tf

Ce fichier contient la configuration principale de notre infrastructure.

Il définit :
- La version de Terraform et du provider AWS.
- Le provider AWS.
- La recherche dynamique de l'AMI Ubuntu 24.04.
- Le Security Group.
- L'instance EC2.
- Le provisioner `remote-exec`.
- L'Elastic IP.
- Le provisioner `local-exec`.

```hcl
# =========================================================
# TERRAFORM TP4 - AWS EC2 + NGINX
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

# =========================================================
# PROVIDER AWS
# =========================================================

provider "aws" {
  region = var.aws_region
}

# =========================================================
# DATA SOURCE : RECHERCHE DYNAMIQUE AMI UBUNTU 24.04
# =========================================================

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

# =========================================================
# SECURITY GROUP
# =========================================================

resource "aws_security_group" "allow_http_https" {
  name        = "ec2-michtene-tp4"
  description = "Allow SSH, HTTP and HTTPS traffic"

  ingress {
    description = "HTTPS access"
    from_port   = 443
    to_port     = 443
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
    description = "SSH access"
    from_port   = 22
    to_port     = 22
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

# =========================================================
# EC2 INSTANCE + REMOTE EXEC
# =========================================================

resource "aws_instance" "myec2" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type
  key_name      = var.key_name

  associate_public_ip_address = true

  vpc_security_group_ids = [
    aws_security_group.allow_http_https.id
  ]

  tags = var.aws_common_tag

  # INSTALLATION AUTOMATIQUE DE NGINX

  provisioner "remote-exec" {
    inline = [
      "sudo apt-get update -y",
      "sudo apt-get install -y nginx",
      "sudo systemctl enable --now nginx"
    ]

    connection {
      type        = "ssh"
      user        = "ubuntu"
      private_key = file(var.private_key_path)
      host        = self.public_ip
    }
  }
}

# =========================================================
# ELASTIC IP + LOCAL EXEC
# =========================================================

resource "aws_eip" "lb" {
  domain   = "vpc"
  instance = aws_instance.myec2.id

  tags = var.aws_common_tag

  provisioner "local-exec" {
    command = "echo PUBLIC IP: ${self.public_ip} ID: ${aws_instance.myec2.id} AZ: ${aws_instance.myec2.availability_zone} > infos_ec2.txt"
  }
}
```

### Explication des principales parties

**A. Recherche dynamique de l'AMI**

```hcl
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
}
```

Terraform recherche automatiquement la dernière AMI Ubuntu 24.04 correspondant aux filtres définis.

L'identifiant `099720109477` correspond au compte officiel de Canonical.

**B. Security Group**

Le groupe de sécurité autorise les connexions suivantes :

| Port | Utilisation |
|---|---|
| 22 | Connexion SSH |
| 80 | Accès HTTP |
| 443 | Accès HTTPS |

Pour reproduire l'exercice EazyTraining, SSH est ouvert à toutes les adresses IPv4. Dans un environnement réel, il faut restreindre cette règle à une adresse IP de confiance.

**C. Instance EC2**

```hcl
resource "aws_instance" "myec2" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type
  key_name      = var.key_name
}
```

L'instance utilise l'AMI trouvée dynamiquement, le type d'instance défini dans les variables et le Key Pair existant.

### 5.2. Le provisioner remote-exec

```hcl
provisioner "remote-exec" {
  inline = [
    "sudo apt-get update -y",
    "sudo apt-get install -y nginx",
    "sudo systemctl enable --now nginx"
  ]
}
```

Ce provisioner exécute des commandes directement sur notre instance EC2.

Il permet de :

1. Mettre à jour la liste des paquets Ubuntu.
2. Installer Nginx.
3. Activer et démarrer automatiquement le service Nginx.

Contrairement à l'exemple EazyTraining qui utilise Amazon Linux 2, nous utilisons ici les commandes adaptées à Ubuntu 24.04.

### 5.3. Le bloc connection

```hcl
connection {
  type        = "ssh"
  user        = "ubuntu"
  private_key = file(var.private_key_path)
  host        = self.public_ip
}
```

Ce bloc fournit les informations nécessaires pour établir la connexion SSH.

| Paramètre | Signification |
|---|---|
| type | Type de connexion SSH |
| user | Utilisateur distant Ubuntu |
| private_key | Clé privée SSH |
| host | Adresse IP publique de l'instance |

La fonction `file()` permet de lire le contenu de la clé privée présente sur notre machine locale.

`self.public_ip` récupère automatiquement l'adresse IP publique de l'instance EC2.

### 5.4. Le provisioner local-exec

```hcl
provisioner "local-exec" {
  command = "echo PUBLIC IP: ${self.public_ip} ID: ${aws_instance.myec2.id} AZ: ${aws_instance.myec2.availability_zone} > infos_ec2.txt"
}
```

Ce provisioner exécute une commande sur notre machine locale, c'est-à-dire WSL Ubuntu.

Il crée automatiquement le fichier `infos_ec2.txt` contenant :

- L'adresse IP publique de l'Elastic IP.
- L'identifiant de l'instance EC2.
- La zone de disponibilité AWS.

Le symbole `>` permet de créer le fichier ou de remplacer son contenu s'il existe déjà.

### 5.5. Elastic IP

```hcl
resource "aws_eip" "lb" {
  domain   = "vpc"
  instance = aws_instance.myec2.id
}
```

Cette ressource crée une adresse IPv4 publique statique et l'associe à notre instance EC2.

Le provisioner `local-exec` est exécuté après la création de l'Elastic IP.

**Remarque sur l'ordre d'exécution :** Terraform doit d'abord créer l'instance et exécuter son `remote-exec`. Ensuite, il crée et associe l'Elastic IP, puis exécute le `local-exec`. Le SSH utilise donc initialement l'adresse publique temporaire de l'instance.

## 6. Fichier variables.tf

Ce fichier centralise les variables utilisées dans notre configuration.

```hcl
# =========================================================
# VARIABLES TERRAFORM - TP4
# =========================================================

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

variable "private_key_path" {
  type        = string
  description = "Local path to the SSH private key"
}

variable "aws_common_tag" {
  type        = map(string)
  description = "Common tags applied to AWS resources"

  default = {
    Project     = "Terraform-TP4"
    Environment = "Dev"
    ManagedBy   = "Terraform"
  }
}
```

La nouvelle variable par rapport au TP3 est :

```hcl
variable "private_key_path" {
  type        = string
  description = "Local path to the SSH private key"
}
```

Elle permet de définir le chemin de la clé privée utilisée par Terraform pour se connecter en SSH.

## 7. Fichier terraform.tfvars

Ce fichier contient les valeurs concrètes des variables.

```hcl
# =========================================================
# CUSTOM VALUES - TERRAFORM TP4
# =========================================================

aws_region = "us-east-1"

instance_type = "t3.micro"

key_name = "devops-michtene"

private_key_path = "/home/micht/.ssh/devops-michtene.pem"

aws_common_tag = {
  Name        = "ec2-michtene-tp4"
  Project     = "Terraform-TP4"
  Environment = "Dev"
  ManagedBy   = "Terraform"
}
```

**Important :** le chemin de la clé privée doit correspondre à son emplacement réel sur ta machine WSL.

Vérifier sa présence :

```bash
ls -l ~/.ssh/devops-michtene.pem
```

Si le fichier existe, sécuriser ses permissions :

```bash
chmod 400 ~/.ssh/devops-michtene.pem
```

Si la clé porte un autre nom, modifier `private_key_path` dans `terraform.tfvars`.

Ne jamais publier la clé privée sur GitHub.

## 8. Fichier .gitignore

Pour protéger les fichiers locaux et les informations sensibles :

```gitignore
# Terraform
.terraform/
*.tfstate
*.tfstate.*

# Plans Terraform
*.tfplan

# Variables
*.tfvars
!terraform.tfvars.example

# Logs
crash.log
crash.*.log

# Clés privées et secrets
.secrets/
*.pem
*.key

# Fichier généré par local-exec
infos_ec2.txt

# Notes
/Notes/
```

Le fichier `.terraform.lock.hcl` doit être conservé dans Git.

## 9. Initialisation et validation du projet

Une fois les fichiers créés, nous pouvons commencer le déploiement.

Se placer dans le répertoire du projet :

```bash
cd ~/projects/terraform-tp4
```

### Étape 1 : Initialiser Terraform

```bash
terraform init
```

Cette commande initialise le projet et télécharge le provider AWS 5.65.0.

### Étape 2 : Formater les fichiers

```bash
terraform fmt
```

### Étape 3 : Valider la configuration

```bash
terraform validate
```

Résultat attendu :

```text
Success! The configuration is valid.
```

### Étape 4 : Examiner le plan

```bash
terraform plan
```

Terraform analyse les ressources à créer.

Nous devons notamment retrouver :

- La recherche de l'AMI Ubuntu.
- La création du Security Group.
- La création de l'instance EC2.
- La création de l'Elastic IP.

Attention : `terraform plan` ne lance pas les commandes d'installation de Nginx. Les provisioners sont exécutés pendant `terraform apply`.

## 10. Déploiement de l'infrastructure

Lorsque le plan est conforme à nos attentes :

```bash
terraform apply
```

Confirmer avec :

```text
yes
```

### Déroulement du déploiement

Terraform procède aux opérations suivantes :

1. Recherche de la dernière AMI Ubuntu 24.04 correspondant aux filtres.
2. Création du Security Group.
3. Création de l'instance EC2.
4. Attribution d'une adresse IP publique temporaire.
5. Connexion SSH à l'instance.
6. Exécution du provisioner `remote-exec`.
7. Installation de Nginx.
8. Création de l'Elastic IP.
9. Association de l'Elastic IP à l'instance.
10. Exécution du provisioner `local-exec`.
11. Création du fichier `infos_ec2.txt`.

Le déploiement peut prendre quelques minutes, notamment à cause de l'installation de Nginx et de la connexion SSH.

## 11. Vérification du déploiement

### 11.1. Vérifier le fichier infos_ec2.txt

Après le déploiement :

```bash
cat infos_ec2.txt
```

Exemple de résultat :

```text
PUBLIC IP: 54.xxx.xxx.xxx ID: i-xxxxxxxxxxxxxxxxx AZ: us-east-1a
```

Les valeurs sont attribuées automatiquement par AWS.

### 11.2. Vérifier les ressources Terraform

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

### 11.3. Vérifier l'instance avec AWS CLI

```bash
aws ec2 describe-instances \
  --region us-east-1 \
  --filters "Name=tag:Name,Values=ec2-michtene-tp4" \
  --query "Reservations[].Instances[].[InstanceId,State.Name,InstanceType,PublicIpAddress]" \
  --output table
```

### 11.4. Vérifier l'Elastic IP

```bash
aws ec2 describe-addresses \
  --region us-east-1 \
  --output table
```

### 11.5. Tester le serveur Web Nginx

Récupérer l'adresse IP dans le fichier :

```bash
cat infos_ec2.txt
```

Puis tester le serveur :

```bash
curl -I http://IP_PUBLIQUE
```

Remplacer `IP_PUBLIQUE` par l'adresse obtenue.

Résultat attendu :

```text
HTTP/1.1 200 OK
Server: nginx
```

On peut également ouvrir l'adresse dans un navigateur :

```text
http://IP_PUBLIQUE
```

La page d'accueil par défaut de Nginx doit s'afficher.

### 11.6. Vérifier Nginx directement sur EC2

Se connecter au serveur :

```bash
ssh -i ~/.ssh/devops-michtene.pem ubuntu@IP_PUBLIQUE
```

Vérifier le service :

```bash
sudo systemctl status nginx
```

Résultat attendu :

```text
Active: active (running)
```

Vérifier également la version :

```bash
nginx -v
```

Quitter le serveur :

```bash
exit
```

## 12. Comprendre les différences entre remote-exec et local-exec

C'est l'un des principaux objectifs pédagogiques de ce TP.

| Critère | remote-exec | local-exec |
|---|---|---|
| Exécution | Serveur distant | Machine locale |
| Connexion SSH | Oui | Non |
| Machine concernée | EC2 Ubuntu | WSL Ubuntu |
| Utilisation | Installation de Nginx | Génération d'un fichier |
| Commande utilisée | apt-get, systemctl | echo |

**À retenir :**

- `remote-exec` intervient sur le serveur distant.
- `local-exec` intervient sur la machine qui exécute Terraform.
- `connection` définit les paramètres de connexion à la machine distante.

## 13. Gestion du cycle de vie Terraform

### Afficher l'état des ressources

```bash
terraform show
```

### Lister les ressources

```bash
terraform state list
```

### Vérifier les changements éventuels

```bash
terraform plan
```

### Appliquer les changements

```bash
terraform apply
```

### Détruire l'infrastructure

Lorsque le TP est terminé :

```bash
terraform destroy
```

Confirmer avec :

```text
yes
```

Cette commande supprime les ressources gérées par Terraform :

- Instance EC2.
- Security Group.
- Elastic IP.

Attention : les ressources AWS peuvent générer des frais pendant leur utilisation. Vérifier également qu'aucune Elastic IP ne reste allouée après la destruction.

Le fichier local `infos_ec2.txt` n'est pas automatiquement supprimé par Terraform. Il faudra le supprimer manuellement si nécessaire :

```bash
rm -f infos_ec2.txt
```

## 14. Points d'attention et dépannage

### Problème 1 : clé privée introuvable

Erreur possible :

```text
Invalid function argument
```

Vérifier le chemin :

```bash
ls -l ~/.ssh/devops-michtene.pem
```

Corriger `private_key_path` dans `terraform.tfvars` si nécessaire.

### Problème 2 : permissions SSH incorrectes

Erreur possible :

```text
WARNING: UNPROTECTED PRIVATE KEY FILE!
```

Corriger avec :

```bash
chmod 400 ~/.ssh/devops-michtene.pem
```

### Problème 3 : connexion SSH impossible

Vérifier :

- Que l'instance est bien démarrée.
- Que le port 22 est autorisé dans le Security Group.
- Que l'adresse IP publique est accessible.
- Que le Key Pair correspond à celui utilisé lors du déploiement.

### Problème 4 : installation Nginx impossible

Se connecter à l'instance si SSH fonctionne :

```bash
sudo apt-get update
sudo apt-get install nginx -y
sudo systemctl status nginx
```

Vérifier également que les règles sortantes du Security Group et l'accès Internet de l'instance sont fonctionnels.

### Problème 5 : échec d'un provisioner

Les provisioners sont exécutés à la création des ressources. Si un provisioner échoue, Terraform peut marquer l'instance comme nécessitant un remplacement lors de la prochaine opération.

Avant toute nouvelle tentative :

```bash
terraform plan
```

Examiner attentivement les éventuelles opérations de remplacement ou de destruction.

Ne pas supprimer manuellement les fichiers d'état Terraform pour résoudre ce type de problème.

## 15. Comparaison TP3 et TP4

| Fonctionnalité | TP3 | TP4 |
|---|---|---|
| Recherche dynamique AMI | Oui | Oui |
| Variables Terraform | Oui | Oui |
| Instance EC2 | Oui | Oui |
| Security Group | Oui | Oui |
| Elastic IP | Oui | Oui |
| Connexion SSH automatisée | Non | Oui |
| remote-exec | Non | Oui |
| Installation automatique Nginx | Non | Oui |
| local-exec | Non | Oui |
| Génération infos_ec2.txt | Non | Oui |

## 16. Conclusion

Ce TP4 nous a permis d'approfondir l'utilisation de Terraform et de découvrir les Provisioners.

Nous avons réalisé une infrastructure AWS capable de :

- Déployer automatiquement une instance Ubuntu 24.04.
- Configurer une connexion SSH.
- Installer et démarrer Nginx sans intervention manuelle.
- Générer un fichier local contenant les informations de l'instance.
- Vérifier le fonctionnement du serveur Web.

Nous avons ainsi découvert comment Terraform peut non seulement créer des ressources Cloud, mais également déclencher des opérations sur ces ressources et sur notre machine locale.

**Notions Terraform acquises :**

- `data`
- `variable`
- `resource`
- `provisioner`
- `remote-exec`
- `local-exec`
- `connection`
- `file()`
- `self.public_ip`

**Projet : TP4 – Terraform Provisioners**

**Infrastructure : AWS EC2 – Ubuntu 24.04 – Nginx**

**Région AWS : us-east-1**