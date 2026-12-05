
# Terraform v1.17.2
# Compatible avec Terraform 1.x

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
