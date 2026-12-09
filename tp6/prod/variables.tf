variable "instance_type" {
  description = "Type de l'instance EC2"
  type        = string
}

variable "key_name" {
  description = "Nom de la paire de clés AWS"
  type        = string
}

variable "private_key_path" {
  description = "Chemin vers la clé privée SSH"
  type        = string
}

variable "sg_name" {
  description = "Nom du Security Group"
  type        = string
}

variable "aws_common_tag" {
  description = "Tags de l'environnement Dev"
  type        = map(string)
}