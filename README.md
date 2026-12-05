# README – Déploiement d'une instance EC2 AWS avec Terraform
Projet Terraform / AWS
 Déploiement EC2

1. Objectif du projet
L'objectif est d'utiliser Terraform pour automatiser la création d'une instance EC2 sur Amazon Web Services (AWS).

Au lieu de créer manuellement le serveur depuis la console AWS, nous décrivons l'infrastructure dans un fichier Terraform.

Les grandes étapes sont :
1. Préparer l'environnement de travail.
2. Configurer AWS CLI et les accès IAM.
3. Écrire le fichier de configuration Terraform.
4. Initialiser Terraform.
5. Vérifier la configuration.
6. Prévisualiser les changements.
7. Déployer l'instance EC2.
2. Environnement utilisé
Élément	Configuration
Cloud provider	AWS
Région AWS	us-east-1
Outil IaC	Terraform
Version Terraform	1.17.2
AWS Provider	5.65.0
Type d'instance	t3.micro
Ressource Terraform	aws_instance.myec2
Clé SSH AWS	devops-michtene

3. Préparation et configuration AWS
3.1. Configuration d'AWS CLI
AWS CLI a été configuré avec les identifiants IAM de l'utilisateur User-Terraform.

Vérification de l'identité AWS :
aws sts get-caller-identity


Cette commande permet de vérifier que les identifiants AWS fonctionnent et que le compte utilisé est bien celui attendu.
3.2. Vérification des instances EC2
Avant le déploiement, nous avons vérifié les instances existantes :
aws ec2 describe-instances


Aucune instance EC2 n'était initialement recensée.
3.3. Préparation de la clé SSH
Une paire de clés RSA a été créée et vérifiée dans AWS.

Le nom de la paire de clés utilisée dans le projet est :
devops-michtene


Cette clé sera associée à l'instance EC2 pour permettre les connexions SSH.
4. Création du projet Terraform
Le fichier principal créé est :
tp2-deploy-aws-ec2-ressource-with-terraform.tf


Il contient la déclaration du provider AWS et de la ressource EC2.
4.1. Contenu du fichier Terraform
Voici la structure de la configuration utilisée :
terraform {
  required_version = ">= 1.17.2, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 5.65.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_instance" "myec2" {
  ami           = "ami-0b9493369813fed42"
  instance_type = "t3.micro"
  key_name      = "devops-michtene"

  tags = {
    Name = "ec2-michtene-tp2"
  }
}


Explication des principaux paramètres :
Paramètre	Rôle
required_version	Définit la version de Terraform requise
required_providers	Déclare le provider AWS
region	Région AWS de déploiement
ami	Image système utilisée pour créer l'instance
instance_type	Puissance de l'instance EC2
key_name	Paire de clés SSH associée
tags	Identifie l'instance dans AWS

5. Initialisation de Terraform
Dans le répertoire du projet, nous avons initialisé Terraform :
terraform init


Cette commande permet notamment :
- d'initialiser le répertoire de travail ;
- de télécharger le provider AWS ;
- de préparer les fichiers nécessaires à Terraform.
Le provider AWS utilisé est la version 5.65.0.
6. Validation de la configuration
Nous avons ensuite vérifié la syntaxe et la cohérence du fichier :
terraform validate


Validation réussie
Résultat obtenu :
Success! The configuration is valid.


Cela confirme que Terraform accepte la configuration.
7. Prévisualisation du déploiement
Avant de créer l'instance, nous avons exécuté :
terraform plan


Cette commande permet de visualiser les ressources qui seront créées, modifiées ou supprimées, sans appliquer les changements.

Résultat essentiel :
Plan: 1 to add, 0 to change, 0 to destroy.


Terraform prévoyait donc :
- la création d'une instance EC2 ;
- aucune modification de ressource existante ;
- aucune suppression.
La ressource concernée était :
aws_instance.myec2


Les paramètres prévus étaient :
- AMI : ami-0b9493369813fed42
- Type : t3.micro
- Clé SSH : devops-michtene
- Nom : ec2-michtene-tp2
8. Déploiement de l'instance EC2
Après validation du plan, nous avons procédé au déploiement avec :
terraform apply


Terraform présente alors le plan et demande une confirmation.

Il faut saisir :
yes


Terraform exécute ensuite les opérations nécessaires auprès d'AWS pour créer l'instance.
Instance EC2 déployée avec succès
9. Vérification dans AWS
Pour vérifier que l'instance a bien été créée, nous pouvons utiliser AWS CLI :
aws ec2 describe-instances \
  --region us-east-1 \
  --filters "Name=tag:Name,Values=ec2-michtene-tp2" \
  --query "Reservations[].Instances[].[InstanceId,State.Name,PublicIpAddress,InstanceType]" \
  --output table


Cette commande permet de récupérer :
- l'identifiant de l'instance ;
- son état (running, stopped, etc.) ;
- son adresse IP publique ;
- son type d'instance.
Nous pouvons également retrouver l'instance depuis la console AWS :

AWS Console → EC2 → Instances
10. Commandes essentielles à retenir
Voici le cycle de travail Terraform utilisé dans ce projet :
Commande	Utilité
terraform init	Initialiser le projet
terraform validate	Vérifier la configuration
terraform plan	Prévisualiser les changements
terraform apply	Déployer l'infrastructure
terraform show	Afficher l'état détaillé de l'infrastructure
terraform state list	Lister les ressources gérées
terraform destroy	Détruire l'infrastructure gérée par Terraform

Attention : terraform destroy supprime les ressources concernées sur AWS. Il ne faut l'utiliser que lorsque leur suppression est souhaitée.
11. Structure du projet
Le projet peut être organisé ainsi :
terraform-aws-ec2/
│
├── tp2-deploy-aws-ec2-ressource-with-terraform.tf
├── .terraform/
├── .terraform.lock.hcl
└── terraform.tfstate


- Le fichier .tf contient la configuration de l'infrastructure.
- .terraform/ contient les éléments d'initialisation.
- .terraform.lock.hcl verrouille les versions des providers.
- terraform.tfstate conserve l'état de l'infrastructure gérée par Terraform.
Important : le fichier terraform.tfstate peut contenir des informations sensibles. Il ne faut pas le publier sur GitHub.

12. Bilan du mini-projet
À travers ce TP, nous avons mis en pratique les principes fondamentaux de l'Infrastructure as Code (IaC).

Les principales compétences travaillées sont :
- Configurer AWS CLI et les accès IAM.
- Utiliser Terraform avec AWS.
- Déclarer un provider et une ressource EC2.
- Comprendre le fonctionnement de init, validate, plan et apply.
- Automatiser la création d'une infrastructure cloud.
- Vérifier les ressources déployées avec AWS CLI.
Conclusion : nous avons utilisé Terraform pour décrire et déployer une instance EC2 sur AWS, plutôt que de réaliser manuellement sa création depuis la console AWS.

Note : ce README reprend les paramètres et les résultats effectivement retrouvés dans nos échanges. L'identifiant EC2 et l'adresse IP publique ne sont pas renseignés ici, car leurs valeurs exactes ne sont pas disponibles dans l'historique récupéré.


## .gitignore

    # Terraform providers et cache
    .terraform/
    
    # Terraform state
    *.tfstate
    *.tfstate.*
    
    # Terraform plans
    *.tfplan
    
    # Variables sensibles
    *.tfvars
    *.tfvars.json
    
    # Logs
    crash.log
    crash.*.log
    
    # Configuration locale
    .terraformrc
    terraform.rc

Pourquoi ?
- .terraform/ contient les providers téléchargés automatiquement.
- *.tfstate contient l'état de ton infrastructure et peut contenir des informations sensibles.
- *.tfvars peut contenir des identifiants ou des données confidentielles.
Le fichier .terraform.lock.hcl, en revanche, doit être conservé dans Git.
