
variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t3.micro"
}

variable "sg_name" {
  type        = string
  description = "Security Group name"
  default     = "ec2-michtene-sg"
}

variable "key_name" {
  type        = string
  description = "AWS EC2 Key Pair name"
  default     = "devops-michtene"
}

variable "private_key_path" {
  type        = string
  description = "Path to the local SSH private key"
}

variable "aws_common_tag" {
  type        = map(string)
  description = "Common AWS tags"

  default = {
    Name        = "ec2-michtene-tp6"
    Project     = "Terraform-TP6"
    Environment = "Dev"
    ManagedBy   = "Terraform"
  }
}
