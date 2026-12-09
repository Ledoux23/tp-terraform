
terraform {
  required_version = ">= 1.17.2, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 5.65.0"
    }
  }

  backend "s3" {
    bucket       = "terraform-state-michtene-tp5-485100454949"
    key          = "tp6/dev/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"
}

# Appel du module EC2
module "ec2" {
  source = "../modules/ec2module"

  instance_type    = "t3.micro"
  key_name         = "devops-michtene"
  private_key_path = "/home/micht/.ssh/devops-michtene.pem"
  sg_name          = "ec2-michtene-dev-sg"

  aws_common_tag = {
    Name        = "ec2-michtene-dev-tp6"
    Project     = "Terraform-TP6"
    Environment = "Dev"
    ManagedBy   = "Terraform"
  }
}

# Outputs de l'environnement Dev
output "instance_id" {
  value = module.ec2.instance_id
}

output "public_ip" {
  value = module.ec2.public_ip
}

output "availability_zone" {
  value = module.ec2.availability_zone
}

output "nginx_url" {
  value = module.ec2.nginx_url
}
