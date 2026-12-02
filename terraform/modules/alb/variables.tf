variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  description = "Subredes públicas (2 AZs)."
  type        = list(string)
}

variable "sg_id" {
  type = string
}

variable "autoscaling_group_name" {
  description = "ASG del node group EKS al que se registran los target groups."
  type        = string
}

variable "microservices" {
  type = map(object({
    node_port     = number
    path_patterns = list(string)
    health_path   = string
  }))
}

variable "observability" {
  type = map(object({
    listener_port = number
    node_port     = number
    health_path   = string
  }))
}
