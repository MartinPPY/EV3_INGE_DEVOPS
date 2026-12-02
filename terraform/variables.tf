variable "region" {
  type    = string
  default = "us-east-1"
}

variable "project_name" {
  type    = string
  default = "ev3"
}

variable "azs" {
  description = "Dos AZs; vacío = las dos primeras disponibles de la región."
  type        = list(string)
  default     = []

  validation {
    condition     = length(var.azs) == 0 || length(var.azs) == 2
    error_message = "azs debe estar vacío o tener exactamente 2 elementos."
  }
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "data_subnet_cidr" {
  description = "Subred privada AZ-a para RDS."
  type        = string
  default     = "10.0.11.0/24"
}

variable "app_subnet_cidr" {
  description = "Subred privada AZ-b para los nodos EKS."
  type        = string
  default     = "10.0.12.0/24"
}

variable "kubernetes_version" {
  type    = string
  default = "1.36"
}

variable "node_instance_types" {
  type    = list(string)
  default = ["t3.large"]
}

variable "node_desired_size" {
  type    = number
  default = 3
}

variable "node_min_size" {
  type    = number
  default = 1
}

variable "node_max_size" {
  type    = number
  default = 4
}

variable "postgres_version" {
  type    = string
  default = "18"
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "db_allocated_storage" {
  type    = number
  default = 20
}

variable "db_name" {
  type    = string
  default = "appdb"
}

variable "db_username" {
  type      = string
  sensitive = true
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "microservices" {
  description = "Microservicios expuestos por el ALB vía NodePort. La clave nombra repo ECR, target group y reglas."
  type = map(object({
    node_port     = number
    path_patterns = list(string)
    health_path   = string
  }))

  validation {
    condition     = alltrue([for k, v in var.microservices : v.node_port >= 30000 && v.node_port <= 32767])
    error_message = "node_port debe estar en el rango NodePort de Kubernetes (30000-32767)."
  }

  validation {
    condition     = alltrue([for k in keys(var.microservices) : can(regex("^[a-z0-9-]{1,24}$", k))])
    error_message = "Las claves deben ser [a-z0-9-] de hasta 24 caracteres (límite de 32 del nombre del target group)."
  }
}

variable "observability" {
  description = "Dashboards del mesh (addons de Istio) publicados en un listener propio del ALB vía NodePort. Separado de microservices para no crear repos ECR."
  type = map(object({
    listener_port = number
    node_port     = number
    health_path   = string
  }))

  validation {
    condition     = alltrue([for k, v in var.observability : v.node_port >= 30000 && v.node_port <= 32767])
    error_message = "node_port debe estar en el rango NodePort de Kubernetes (30000-32767)."
  }

  validation {
    condition     = alltrue([for k, v in var.observability : v.listener_port >= 1 && v.listener_port <= 65535 && v.listener_port != 80])
    error_message = "listener_port debe estar entre 1 y 65535 y distinto de 80 (usado por los microservicios)."
  }

  validation {
    condition     = length(distinct([for v in values(var.observability) : v.listener_port])) == length(var.observability)
    error_message = "Cada herramienta debe usar un listener_port distinto."
  }

  validation {
    condition     = alltrue([for k in keys(var.observability) : can(regex("^[a-z0-9-]{1,24}$", k))])
    error_message = "Las claves deben ser [a-z0-9-] de hasta 24 caracteres (límite de 32 del nombre del target group)."
  }
}

variable "enable_container_insights_addon" {
  description = "Instala el EKS add-on amazon-cloudwatch-observability (cloudwatch-agent y fluent-bit) para Container Insights."
  type        = bool
  default     = true
}

variable "cloudwatch_log_retention_days" {
  description = "Días de retención para los Log Groups de Container Insights en CloudWatch Logs."
  type        = number
  default     = 7
}

variable "cloudwatch_cpu_alarm_threshold" {
  description = "Umbral porcentual de CPU para las alarmas de nodos EKS, pods y RDS."
  type        = number
  default     = 80
}

variable "cloudwatch_memory_alarm_threshold" {
  description = "Umbral porcentual de memoria para las alarmas de nodos EKS y pods."
  type        = number
  default     = 80
}

variable "cloudwatch_rds_freeable_memory_threshold_bytes" {
  description = "Umbral mínimo de memoria libre en RDS (en bytes) para la alarma de CloudWatch."
  type        = number
  default     = 134217728
}

variable "cloudwatch_alb_5xx_threshold" {
  description = "Umbral de errores HTTP 5XX de targets en el ALB por minuto."
  type        = number
  default     = 5
}

variable "cloudwatch_alb_p99_latency_threshold_seconds" {
  description = "Umbral de latencia p99 de respuesta de targets en el ALB (en segundos)."
  type        = number
  default     = 2
}