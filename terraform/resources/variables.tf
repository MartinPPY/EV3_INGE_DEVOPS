variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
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
