variable "cluster_name" {
  type = string
}

variable "kubernetes_version" {
  type = string
}

variable "role_arn" {
  description = "ARN de LabRole, usado por el cluster y el node group."
  type        = string
}

variable "cluster_subnet_ids" {
  description = "Subredes del control plane (EKS exige al menos 2 AZs)."
  type        = list(string)
}

variable "node_subnet_ids" {
  type = list(string)
}

variable "node_sg_id" {
  type = string
}

variable "instance_types" {
  type = list(string)
}

variable "desired_size" {
  type = number
}

variable "min_size" {
  type = number
}

variable "max_size" {
  type = number
}
