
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
