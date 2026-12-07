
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
