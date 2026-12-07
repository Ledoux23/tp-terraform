 
# TP5 – Terraform : Remote Management avec AWS

## 1. Présentation du TP

### Objectif

Ce TP a pour objectif de découvrir la gestion distante des ressources AWS avec Terraform (*Remote Management*).

Nous allons déployer une instance EC2 sous Ubuntu 24.04 dans AWS, installer automatiquement le serveur web Nginx à distance et stocker l'état Terraform dans un bucket Amazon S3.

Ce TP permet notamment de découvrir :

- La configuration d'un backend Terraform distant avec Amazon S3.
- La recherche dynamique d'une AMI Ubuntu avec une Data Source.
- La création d'une instance EC2 et d'un Security Group.
- L'utilisation de `remote-exec` pour exécuter des commandes sur une machine distante.
- L'utilisation de `local-exec` pour exécuter des commandes sur la machine locale.
- L'attribution d'une Elastic IP à une instance EC2.
- La gestion de l'état Terraform à distance.

### Environnement utilisé

| Composant | Configuration |
|---|---|
| Système local | Windows + WSL2 Ubuntu |
| Répertoire de travail | `/home/micht/projects/terraform-tp5` |
| Terraform | 1.17.2 |
| AWS Provider | 5.65.0 |
| Cloud Provider | AWS |
| Région AWS | `us-east-1` |
| Système de l'instance | Ubuntu 24.04 |
| Type d'instance | `t3.micro` |
| Key Pair | `devops-michtene` |
| Serveur Web | Nginx |
| Backend | Amazon S3 |

---

## 2. Préparation de l'environnement AWS

### 2.1 Vérifier la configuration AWS CLI

Les identifiants AWS sont configurés localement avec AWS CLI.

Vérifier l'identité utilisée :

```bash
aws sts get-caller-identity
```

Vérifier la région :

```bash
aws configure get region
```

La région utilisée pour ce TP est :

```text
us-east-1
```

Le provider Terraform récupère automatiquement les identifiants configurés par AWS CLI. Il n'est donc pas nécessaire d'inscrire les clés AWS directement dans les fichiers `.tf`.

### 2.2 Autorisations IAM

L'utilisateur IAM `User-Terraform` doit disposer des autorisations nécessaires pour gérer :

- Les ressources EC2.
- Les Security Groups.
- Les Elastic IP.
- Les buckets et objets S3.
- Le fichier de verrouillage Terraform dans S3.

Lors de la création du bucket, une erreur `AccessDenied` a été rencontrée :

```text
is not authorized to perform: s3:CreateBucket
```

La cause était l'absence de permission S3 dans les politiques IAM de l'utilisateur.

La politique `AmazonEC2FullAccess` était déjà attachée, mais elle ne permettait pas de créer un bucket S3.

La politique `AmazonS3FullAccess` a donc été ajoutée pour permettre de poursuivre le TP.

**Remarque :** cette politique est très permissive. Pour un environnement professionnel, il est préférable d'utiliser une politique IAM personnalisée limitée au bucket et aux opérations nécessaires.

---

## 3. Création du backend distant S3

### 3.1 Pourquoi utiliser un backend distant ?

Par défaut, Terraform stocke l'état de l'infrastructure dans un fichier local :

```text
terraform.tfstate
```

Ce fichier contient les informations permettant à Terraform de suivre les ressources créées dans AWS.

Dans ce TP, nous utilisons un backend S3 afin de stocker cet état dans le cloud.

Avantages :

- L'état reste accessible depuis différents postes de travail autorisés.
- Il est centralisé dans AWS.
- Le versioning S3 permet de conserver différentes versions de l'objet.
- Le verrouillage permet d'éviter certaines modifications simultanées de l'état.

### 3.2 Création du bucket S3

Nom du bucket utilisé :

```text
terraform-state-michtene-tp5-485100454949
```

Commande :

```bash
aws s3api create-bucket \
  --bucket terraform-state-michtene-tp5-485100454949 \
  --region us-east-1
```

### 3.3 Bloquer les accès publics

Pour sécuriser le bucket :

```bash
aws s3api put-public-access-block \
  --bucket terraform-state-michtene-tp5-485100454949 \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

### 3.4 Activer le versioning

Le versioning permet de conserver plusieurs versions de l'état Terraform.

```bash
aws s3api put-bucket-versioning \
  --bucket terraform-state-michtene-tp5-485100454949 \
  --versioning-configuration Status=Enabled
```

### 3.5 Activer le chiffrement

```bash
aws s3api put-bucket-encryption \
  --bucket terraform-state-michtene-tp5-485100454949 \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
```

### 3.6 Vérifier le bucket

```bash
aws s3api head-bucket \
  --bucket terraform-state-michtene-tp5-485100454949
```

Si aucune erreur n'apparaît, le bucket est accessible.

---

## 4. Structure du projet

Le projet est organisé de la manière suivante :

```text
terraform-tp5/
│
├── ec2.tf
├── variables.tf
├── terraform.tfvars
├── .gitignore
├── .terraform.lock.hcl
└── README.md
```

Description des fichiers :

| Fichier | Rôle |
|---|---|
| `ec2.tf` | Provider, backend, AMI, EC2, Security Group, Elastic IP et provisioners |
| `variables.tf` | Déclaration des variables Terraform |
| `terraform.tfvars` | Valeurs personnalisées des variables |
| `.gitignore` | Fichiers à exclure de Git |
| `.terraform.lock.hcl` | Verrouillage des versions des providers |
| `README.md` | Documentation du projet |

---

## 5. Configuration Terraform

### 5.1 Fichier `ec2.tf`

Ce fichier contient toute la configuration principale de l'infrastructure.

```hcl
# Terraform v1.17.2

terraform {
  required_version = ">= 1.17.2, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 5.65.0"
    }
  }

  # Backend distant S3
  backend "s3" {
    bucket       = "terraform-state-michtene-tp5-485100454949"
    key          = "tp5/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

# Provider AWS
provider "aws" {
  region = var.aws_region
}

# Recherche dynamique de l'AMI Ubuntu 24.04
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

# Security Group
resource "aws_security_group" "allow_http_https" {
  name        = "ec2-michtene-tp5"
  description = "Allow SSH, HTTP and HTTPS traffic"

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH"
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

# Instance EC2
resource "aws_instance" "myec2" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  key_name                    = var.key_name
  associate_public_ip_address = true

  vpc_security_group_ids = [
    aws_security_group.allow_http_https.id
  ]

  tags = var.aws_common_tag

  # Provisioner distant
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

# Elastic IP
resource "aws_eip" "lb" {
  domain   = "vpc"
  instance = aws_instance.myec2.id

  tags = var.aws_common_tag

  # Provisioner local
  provisioner "local-exec" {
    command = "echo PUBLIC IP: ${self.public_ip}; ID: ${aws_instance.myec2.id}; AZ: ${aws_instance.myec2.availability_zone} > infos_ec2.txt"
  }
}
```

### 5.2 Comprendre les principales ressources

**Data Source `aws_ami`**

Elle recherche automatiquement une AMI Ubuntu 24.04 correspondant aux critères définis.

L'identifiant :

```hcl
owners = ["099720109477"]
```

correspond au compte AWS officiel de Canonical, éditeur d'Ubuntu.

L'utilisation d'une Data Source évite de renseigner manuellement un identifiant AMI qui pourrait changer.

**Resource `aws_security_group`**

Elle autorise les connexions entrantes :

- Port 22 : SSH.
- Port 80 : HTTP.
- Port 443 : HTTPS.

Les sorties sont autorisées vers toutes les destinations.

**Resource `aws_instance`**

Elle crée l'instance EC2 avec l'AMI Ubuntu sélectionnée, le type d'instance choisi et la paire de clés SSH.

**Provisioner `remote-exec`**

Il permet d'exécuter des commandes directement sur l'instance distante.

Dans ce TP, les commandes installent Nginx et activent son démarrage automatique :

```bash
sudo apt-get update -y
sudo apt-get install -y nginx
sudo systemctl enable --now nginx
```

La connexion SSH utilise :

```hcl
user        = "ubuntu"
private_key = file(var.private_key_path)
host        = self.public_ip
```

**Resource `aws_eip`**

Elle attribue une adresse IP élastique à l'instance EC2.

**Provisioner `local-exec`**

Il s'exécute sur la machine locale, c'est-à-dire notre environnement WSL2.

Il génère un fichier `infos_ec2.txt` contenant :

- L'adresse IP publique Elastic IP.
- L'identifiant de l'instance.
- La zone de disponibilité.

---

## 6. Fichier `variables.tf`

Ce fichier déclare les variables utilisées dans le projet.

```hcl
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
    Name        = "ec2-michtene-tp5"
    Project     = "Terraform-TP5"
    Environment = "Dev"
    ManagedBy   = "Terraform"
  }
}
```

---

## 7. Fichier `terraform.tfvars`

Ce fichier permet de personnaliser les valeurs des variables.

```hcl
aws_region    = "us-east-1"
instance_type = "t3.micro"
key_name      = "devops-michtene"

private_key_path = "/home/micht/.ssh/devops-michtene.pem"

aws_common_tag = {
  Name        = "ec2-michtene-tp5"
  Project     = "Terraform-TP5"
  Environment = "Dev"
  ManagedBy   = "Terraform"
}
```

**Important :** le chemin de la clé privée doit correspondre au véritable emplacement de ton fichier `.pem`.

Vérification :

```bash
ls -l ~/.ssh/
```

Si nécessaire, limiter les permissions de la clé :

```bash
chmod 400 ~/.ssh/devops-michtene.pem
```

Ne jamais publier cette clé privée sur GitHub.

---

## 8. Fichier `.gitignore`

Pour éviter de publier des fichiers sensibles ou générés automatiquement :

```gitignore
# Terraform
.terraform/
*.tfstate
*.tfstate.*
*.tfplan
.terraform.tfstate.lock.info

# Variables locales
*.tfvars
!terraform.tfvars.example

# Logs
crash.log
crash.*.log

# Credentials et clés
.secrets/
*.pem
*.key

# Fichier généré localement
infos_ec2.txt

# Documentation personnelle
/Notes/
```

Le fichier `.terraform.lock.hcl` doit être conservé dans Git afin de verrouiller les versions des providers.

---

## 9. Initialisation et déploiement

Se placer dans le répertoire du projet :

```bash
cd ~/projects/terraform-tp5
```

### Étape 1 – Initialiser Terraform

```bash
terraform init
```

Cette commande :

- Télécharge le provider AWS.
- Initialise le backend S3.
- Prépare le stockage distant de l'état Terraform.

Le fichier d'état sera stocké dans :

```text
s3://terraform-state-michtene-tp5-485100454949/tp5/terraform.tfstate
```

Le verrouillage S3 utilise également un objet associé au fichier d'état, avec l'extension `.tflock`.

### Étape 2 – Formater les fichiers

```bash
terraform fmt
```

### Étape 3 – Valider la configuration

```bash
terraform validate
```

Résultat attendu :

```text
Success! The configuration is valid.
```

### Étape 4 – Prévisualiser le déploiement

```bash
terraform plan
```

Cette commande affiche les ressources qui seront créées.

### Étape 5 – Déployer l'infrastructure

```bash
terraform apply
```

Confirmer avec :

```text
yes
```

---

## 10. Comprendre le déroulement du déploiement

Lors de `terraform apply`, Terraform réalise les opérations nécessaires dans l'ordre imposé par les dépendances entre ressources.

1. Recherche de la dernière AMI Ubuntu 24.04.
2. Création du Security Group.
3. Création de l'instance EC2.
4. Attribution d'une adresse IP publique temporaire.
5. Connexion SSH à l'instance.
6. Exécution de `remote-exec` pour installer Nginx.
7. Création et association de l'Elastic IP.
8. Exécution de `local-exec`.
9. Génération du fichier `infos_ec2.txt`.

Le provisioner `remote-exec` s'exécute donc avant la création de l'Elastic IP, en utilisant l'adresse IP publique temporaire de l'instance.

Le provisioner `local-exec`, lui, s'exécute après la création de l'Elastic IP et récupère son adresse publique.

---

## 11. Vérifier le déploiement

### 11.1 Vérifier le fichier local

```bash
cat infos_ec2.txt
```

Exemple de résultat :

```text
PUBLIC IP: x.x.x.x; ID: i-xxxxxxxxxxxxxxxxx; AZ: us-east-1a
```

Les valeurs réelles dépendent du déploiement AWS.

### 11.2 Vérifier les ressources Terraform

```bash
terraform state list
```

On doit notamment retrouver :

```text
data.aws_ami.ubuntu
aws_eip.lb
aws_instance.myec2
aws_security_group.allow_http_https
```

### 11.3 Vérifier l'instance depuis AWS CLI

```bash
aws ec2 describe-instances \
  --region us-east-1 \
  --filters "Name=tag:Name,Values=ec2-michtene-tp5" \
  --query "Reservations[].Instances[].[InstanceId,State.Name,InstanceType,PublicIpAddress]" \
  --output table
```

### 11.4 Vérifier l'Elastic IP

```bash
aws ec2 describe-addresses \
  --region us-east-1 \
  --output table
```

### 11.5 Tester Nginx depuis WSL2

Récupérer l'adresse IP publique dans `infos_ec2.txt`, puis :

```bash
curl -I http://IP_PUBLIQUE
```

Résultat attendu :

```text
HTTP/1.1 200 OK
Server: nginx
```

### 11.6 Se connecter à l'instance

```bash
ssh -i ~/.ssh/devops-michtene.pem ubuntu@IP_PUBLIQUE
```

Vérifier Nginx :

```bash
sudo systemctl status nginx
```

Vérifier sa version :

```bash
nginx -v
```

Quitter la connexion :

```bash
exit
```

### 11.7 Vérifier le backend S3

Dans AWS CLI :

```bash
aws s3 ls s3://terraform-state-michtene-tp5-485100454949/tp5/
```

On doit retrouver l'objet `terraform.tfstate`.

---

## 12. Comprendre les deux provisioners

Ce TP permet de bien distinguer les deux mécanismes.

| Critère | remote-exec | local-exec |
|---|---|---|
| Exécution | Machine distante | Machine locale |
| Connexion SSH | Oui | Non |
| Machine concernée | EC2 Ubuntu | WSL2 |
| Utilisation | Installer Nginx | Générer un fichier |
| Commande | `apt-get install nginx` | `echo ... > infos_ec2.txt` |

### remote-exec

Il permet de configurer une machine distante après sa création.

Dans notre cas, il installe Nginx sur l'instance EC2.

### local-exec

Il permet d'exécuter une commande sur la machine qui lance Terraform.

Dans notre cas, il écrit les informations de l'instance dans un fichier local.

**À retenir :** les provisioners sont exécutés lors de la création de la ressource concernée. Ils ne constituent pas un mécanisme de configuration continue. En cas d'échec, Terraform peut marquer une ressource comme nécessitant un remplacement.

Pour des infrastructures professionnelles, des solutions comme cloud-init, `user_data` ou Ansible sont généralement préférables pour configurer les machines.

---

## 13. Détruire l'infrastructure

À la fin du TP, il est important de supprimer les ressources AWS afin d'éviter des coûts inutiles.

Exécuter :

```bash
terraform destroy
```

Confirmer avec :

```text
yes
```

Terraform supprimera :

- L'instance EC2.
- Le Security Group.
- L'Elastic IP.

**Attention :** l'Elastic IP peut générer des frais lorsqu'elle est allouée mais non utilisée. Vérifier qu'elle a bien été libérée après la destruction.

Le bucket S3 et son contenu ne sont pas supprimés par `terraform destroy`, car le bucket est géré séparément du projet Terraform.

Le fichier local peut être supprimé manuellement :

```bash
rm -f infos_ec2.txt
```

Le backend S3 peut être conservé pour d'autres exercices.

---

## 14. Difficultés rencontrées et solutions

### Erreur `AccessDenied` lors de la création du bucket

Message :

```text
is not authorized to perform: s3:CreateBucket
```

Cause :

L'utilisateur IAM disposait de `AmazonEC2FullAccess`, mais pas des autorisations S3 nécessaires.

Solution appliquée :

Ajout de la politique `AmazonS3FullAccess` à l'utilisateur `User-Terraform`.

### Erreur de connexion SSH

Causes possibles :

- Mauvais chemin vers la clé privée.
- Permissions trop ouvertes sur le fichier `.pem`.
- Mauvais utilisateur SSH.
- Port 22 non autorisé dans le Security Group.
- Instance pas encore prête à accepter les connexions.

Vérifications :

```bash
ls -l ~/.ssh/
chmod 400 ~/.ssh/devops-michtene.pem
```

L'utilisateur SSH Ubuntu est `ubuntu`.

### Erreur de configuration du backend S3

Vérifier :

- Que le bucket existe.
- Que le nom du bucket dans `ec2.tf` est correct.
- Que la région est `us-east-1`.
- Que les permissions S3 sont suffisantes.

Après une modification du bloc backend, relancer :

```bash
terraform init -reconfigure
```

Si le backend contient déjà un état et qu'il faut migrer cet état vers une nouvelle configuration, utiliser plutôt :

```bash
terraform init -migrate-state
```

Ne pas supprimer manuellement le fichier d'état distant.

---

## 15. Sécurité et bonnes pratiques

Quelques points importants :

- Ne jamais publier les clés privées `.pem`.
- Ne jamais inscrire les clés AWS directement dans les fichiers Terraform.
- Conserver `.terraform.lock.hcl` dans Git.
- Protéger le bucket S3 contre les accès publics.
- Activer le versioning et le chiffrement.
- Limiter les permissions IAM au strict nécessaire.
- Restreindre le port SSH 22 à son adresse IP publique plutôt que de laisser `0.0.0.0/0`.
- Protéger l'accès au fichier d'état Terraform : il peut contenir des informations sensibles.

---

## 16. Bilan du TP5

À travers ce TP, nous avons appris à gérer une infrastructure AWS avec Terraform en utilisant un backend distant S3.

Nous avons également mis en pratique les provisioners Terraform :

- `remote-exec` pour installer Nginx sur une instance EC2 Ubuntu.
- `local-exec` pour générer un fichier d'informations sur notre machine locale.

Nous avons enfin découvert l'importance du stockage distant de l'état Terraform, du versioning S3 et du verrouillage de l'état.

**Résultat attendu :** une instance EC2 Ubuntu 24.04 déployée dans AWS, accessible en SSH, avec Nginx opérationnel et son état Terraform stocké dans un bucket S3.

---

**Fin du TP5 – Terraform Remote Management**

Environnement : WSL2 Ubuntu / Terraform 1.17.2 / AWS / Amazon S3 / EC2 / Ubuntu 24.04 / Nginx.
