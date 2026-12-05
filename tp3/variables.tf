
# =========================================================
# VARIABLES TERRAFORM - AWS EC2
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

variable "ssh_cidr" {
  type        = string
  description = "Public IP allowed to access SSH"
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
