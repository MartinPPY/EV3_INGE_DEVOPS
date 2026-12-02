variable "name" {
  description = "Prefijo del proyecto para nombrar alarmas, dashboard y consultas."
  type        = string
}

variable "region" {
  description = "Región AWS donde se despliegan el dashboard y los recursos de CloudWatch."
  type        = string
}

variable "cluster_name" {
  description = "Nombre del clúster EKS."
  type        = string
}

variable "node_group_id" {
  description = "ID del node group gestionado de EKS; fuerza el orden de creación antes del add-on."
  type        = string
}

variable "db_identifier" {
  description = "Identificador de la instancia RDS PostgreSQL."
  type        = string
}

variable "alb_arn_suffix" {
  description = "ARN suffix del Application Load Balancer para las dimensiones de CloudWatch."
  type        = string
}

variable "ms_target_group_arn_suffixes" {
  description = "Mapa nombre => arn_suffix de los Target Groups de microservicios."
  type        = map(string)
}

variable "obs_target_group_arn_suffixes" {
  description = "Mapa nombre => arn_suffix de los Target Groups de observabilidad (Kiali, Prometheus)."
  type        = map(string)
}

variable "microservices" {
  description = "Lista de nombres de microservicios monitoreados en Container Insights."
  type        = list(string)
}

variable "app_namespace" {
  description = "Namespace de Kubernetes donde corren los microservicios."
  type        = string
  default     = "ev3"
}

variable "istio_namespace" {
  description = "Namespace de Kubernetes donde corren Istio, Kiali y Prometheus."
  type        = string
  default     = "istio-system"
}

variable "log_retention_days" {
  description = "Días de retención para los Log Groups de Container Insights."
  type        = number
  default     = 7

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days debe ser un valor válido aceptado por CloudWatch Logs."
  }
}

variable "enable_container_insights_addon" {
  description = "Habilita la instalación del EKS add-on amazon-cloudwatch-observability."
  type        = bool
  default     = true
}

variable "cpu_alarm_threshold" {
  description = "Umbral porcentual de CPU para alarmas de nodos EKS, pods y RDS."
  type        = number
  default     = 80

  validation {
    condition     = var.cpu_alarm_threshold > 0 && var.cpu_alarm_threshold <= 100
    error_message = "cpu_alarm_threshold debe ser mayor que 0 y menor o igual a 100."
  }
}

variable "memory_alarm_threshold" {
  description = "Umbral porcentual de memoria para alarmas de nodos EKS y pods."
  type        = number
  default     = 80

  validation {
    condition     = var.memory_alarm_threshold > 0 && var.memory_alarm_threshold <= 100
    error_message = "memory_alarm_threshold debe ser mayor que 0 y menor o igual a 100."
  }
}

variable "rds_freeable_memory_threshold_bytes" {
  description = "Umbral mínimo de memoria libre en RDS (en bytes) antes de disparar alarma."
  type        = number
  default     = 134217728

  validation {
    condition     = var.rds_freeable_memory_threshold_bytes > 0
    error_message = "rds_freeable_memory_threshold_bytes debe ser mayor que 0."
  }
}

variable "alb_5xx_threshold" {
  description = "Número máximo de errores HTTP 5XX de targets en ALB por minuto antes de alarmar."
  type        = number
  default     = 5

  validation {
    condition     = var.alb_5xx_threshold >= 0
    error_message = "alb_5xx_threshold debe ser mayor o igual a 0."
  }
}

variable "alb_p99_latency_threshold_seconds" {
  description = "Umbral de latencia p99 de respuesta de targets en ALB (en segundos)."
  type        = number
  default     = 2

  validation {
    condition     = var.alb_p99_latency_threshold_seconds > 0
    error_message = "alb_p99_latency_threshold_seconds debe ser mayor que 0."
  }
}
