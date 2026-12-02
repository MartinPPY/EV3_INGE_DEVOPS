variable "name" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "azs" {
  description = "Dos AZs: [0] datos, [1] apps."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  type = list(string)
}

variable "data_subnet_cidr" {
  type = string
}

variable "app_subnet_cidr" {
  type = string
}
