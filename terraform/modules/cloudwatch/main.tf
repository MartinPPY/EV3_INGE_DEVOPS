# Log Groups pre-gestionados por Terraform para garantizar retención corta y eliminación limpia en terraform destroy.
resource "aws_cloudwatch_log_group" "container_insights" {
  for_each = toset(["application", "performance", "host", "dataplane"])

  name              = "/aws/containerinsights/${var.cluster_name}/${each.key}"
  retention_in_days = var.log_retention_days
  skip_destroy      = false
}

# Add-on gestionado de EKS que despliega cloudwatch-agent y fluent-bit en amazon-cloudwatch.
# Sin service_account_role_arn ni pod_identity_association: hereda LabRole del nodo EC2 (AWS Academy).
resource "aws_eks_addon" "cloudwatch_observability" {
  count = var.enable_container_insights_addon ? 1 : 0

  cluster_name                = var.cluster_name
  addon_name                  = "amazon-cloudwatch-observability"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  preserve                    = false

  configuration_values = jsonencode({
    manager = {
      applicationSignals = {
        autoMonitor = {
          monitorAllServices = false
        }
      }
    }
  })

  depends_on = [aws_cloudwatch_log_group.container_insights]

  lifecycle {
    precondition {
      condition     = var.node_group_id != ""
      error_message = "El node group de EKS debe existir antes de instalar amazon-cloudwatch-observability."
    }
  }
}

# --- Alarmas CloudWatch (sin SNS para compatibilidad total con AWS Academy) ---

resource "aws_cloudwatch_metric_alarm" "eks_node_cpu_high" {
  alarm_name          = "${var.name}-eks-node-cpu-high"
  alarm_description   = "Uso promedio de CPU de nodos EKS sobre ${var.cpu_alarm_threshold}%."
  namespace           = "ContainerInsights"
  metric_name         = "node_cpu_utilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.cpu_alarm_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.cluster_name
  }
}

resource "aws_cloudwatch_metric_alarm" "eks_node_memory_high" {
  alarm_name          = "${var.name}-eks-node-memory-high"
  alarm_description   = "Uso promedio de memoria de nodos EKS sobre ${var.memory_alarm_threshold}%."
  namespace           = "ContainerInsights"
  metric_name         = "node_memory_utilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.memory_alarm_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.cluster_name
  }
}

resource "aws_cloudwatch_metric_alarm" "ms_pod_cpu_high" {
  for_each = toset(var.microservices)

  alarm_name          = "${var.name}-${each.key}-pod-cpu-high"
  alarm_description   = "Uso de CPU sobre límite de pod para ${each.key} en ${var.app_namespace} sobre ${var.cpu_alarm_threshold}%."
  namespace           = "ContainerInsights"
  metric_name         = "pod_cpu_utilization_over_pod_limit"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.cpu_alarm_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.cluster_name
    Namespace   = var.app_namespace
    PodName     = each.key
  }
}

resource "aws_cloudwatch_metric_alarm" "ms_pod_memory_high" {
  for_each = toset(var.microservices)

  alarm_name          = "${var.name}-${each.key}-pod-memory-high"
  alarm_description   = "Uso de memoria sobre límite de pod para ${each.key} en ${var.app_namespace} sobre ${var.memory_alarm_threshold}%."
  namespace           = "ContainerInsights"
  metric_name         = "pod_memory_utilization_over_pod_limit"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.memory_alarm_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.cluster_name
    Namespace   = var.app_namespace
    PodName     = each.key
  }
}

resource "aws_cloudwatch_metric_alarm" "ms_container_restarts" {
  for_each = toset(var.microservices)

  alarm_name          = "${var.name}-${each.key}-container-restarts"
  alarm_description   = "Reinicios de contenedores detectados para ${each.key} en ${var.app_namespace}."
  namespace           = "ContainerInsights"
  metric_name         = "pod_number_of_container_restarts"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 2
  datapoints_to_alarm = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.cluster_name
    Namespace   = var.app_namespace
    PodName     = each.key
  }
}

resource "aws_cloudwatch_metric_alarm" "rds_cpu_high" {
  alarm_name          = "${var.name}-rds-cpu-high"
  alarm_description   = "Uso promedio de CPU de RDS ${var.db_identifier} sobre ${var.cpu_alarm_threshold}%."
  namespace           = "AWS/RDS"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.cpu_alarm_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    DBInstanceIdentifier = var.db_identifier
  }
}

resource "aws_cloudwatch_metric_alarm" "rds_low_freeable_memory" {
  alarm_name          = "${var.name}-rds-low-freeable-memory"
  alarm_description   = "Memoria libre de RDS ${var.db_identifier} por debajo de ${var.rds_freeable_memory_threshold_bytes} bytes."
  namespace           = "AWS/RDS"
  metric_name         = "FreeableMemory"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "LessThanThreshold"
  threshold           = var.rds_freeable_memory_threshold_bytes
  treat_missing_data  = "notBreaching"

  dimensions = {
    DBInstanceIdentifier = var.db_identifier
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_target_5xx" {
  alarm_name          = "${var.name}-alb-target-5xx"
  alarm_description   = "Errores HTTP 5XX de targets en ALB superiores a ${var.alb_5xx_threshold} por minuto."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.alb_5xx_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_p99_latency" {
  alarm_name          = "${var.name}-alb-p99-latency"
  alarm_description   = "Latencia p99 de respuesta de targets en ALB superior a ${var.alb_p99_latency_threshold_seconds}s."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  extended_statistic  = "p99"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.alb_p99_latency_threshold_seconds
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_ms_unhealthy_hosts" {
  for_each = var.ms_target_group_arn_suffixes

  alarm_name          = "${var.name}-${each.key}-unhealthy-hosts"
  alarm_description   = "Targets no saludables detectados para ${each.key} en el ALB."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
    TargetGroup  = each.value
  }
}

# --- Consultas guardadas de CloudWatch Logs Insights ---

resource "aws_cloudwatch_query_definition" "microservices_logs" {
  name            = "${var.name}/microservices-logs"
  log_group_names = [aws_cloudwatch_log_group.container_insights["application"].name]
  query_string    = <<-EOT
    fields @timestamp, kubernetes.pod_name, kubernetes.container_name, log
    | filter kubernetes.namespace_name = "${var.app_namespace}"
    | sort @timestamp desc
    | limit 100
  EOT
}

resource "aws_cloudwatch_query_definition" "microservices_errors" {
  name            = "${var.name}/microservices-errors"
  log_group_names = [aws_cloudwatch_log_group.container_insights["application"].name]
  query_string    = <<-EOT
    fields @timestamp, kubernetes.pod_name, kubernetes.container_name, log
    | filter kubernetes.namespace_name = "${var.app_namespace}"
    | filter log =~ /(?i)(error|exception|traceback|critical|5\d\d)/
    | sort @timestamp desc
    | limit 100
  EOT
}

resource "aws_cloudwatch_query_definition" "container_cpu_memory_top" {
  name            = "${var.name}/container-cpu-memory-top"
  log_group_names = [aws_cloudwatch_log_group.container_insights["performance"].name]
  query_string    = <<-EOT
    filter Type = "Pod" and Namespace = "${var.app_namespace}"
    | stats avg(pod_cpu_utilization) as avg_cpu_pct, max(pod_cpu_utilization) as max_cpu_pct, avg(pod_memory_utilization) as avg_mem_pct, max(pod_memory_working_set) as max_mem_working_set_bytes by PodName
    | sort max_cpu_pct desc
  EOT
}

resource "aws_cloudwatch_query_definition" "istio_kiali_logs" {
  name            = "${var.name}/istio-kiali-logs"
  log_group_names = [aws_cloudwatch_log_group.container_insights["application"].name]
  query_string    = <<-EOT
    fields @timestamp, kubernetes.pod_name, kubernetes.container_name, log
    | filter kubernetes.namespace_name = "${var.istio_namespace}"
    | sort @timestamp desc
    | limit 100
  EOT
}

# --- Dashboard unificado de CloudWatch ---

locals {
  all_alarm_arns = concat(
    [
      aws_cloudwatch_metric_alarm.eks_node_cpu_high.arn,
      aws_cloudwatch_metric_alarm.eks_node_memory_high.arn,
      aws_cloudwatch_metric_alarm.rds_cpu_high.arn,
      aws_cloudwatch_metric_alarm.rds_low_freeable_memory.arn,
      aws_cloudwatch_metric_alarm.alb_target_5xx.arn,
      aws_cloudwatch_metric_alarm.alb_p99_latency.arn,
    ],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.ms_pod_cpu_high)) : aws_cloudwatch_metric_alarm.ms_pod_cpu_high[k].arn],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.ms_pod_memory_high)) : aws_cloudwatch_metric_alarm.ms_pod_memory_high[k].arn],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.ms_container_restarts)) : aws_cloudwatch_metric_alarm.ms_container_restarts[k].arn],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.alb_ms_unhealthy_hosts)) : aws_cloudwatch_metric_alarm.alb_ms_unhealthy_hosts[k].arn],
  )

  all_alarm_names = concat(
    [
      aws_cloudwatch_metric_alarm.eks_node_cpu_high.alarm_name,
      aws_cloudwatch_metric_alarm.eks_node_memory_high.alarm_name,
      aws_cloudwatch_metric_alarm.rds_cpu_high.alarm_name,
      aws_cloudwatch_metric_alarm.rds_low_freeable_memory.alarm_name,
      aws_cloudwatch_metric_alarm.alb_target_5xx.alarm_name,
      aws_cloudwatch_metric_alarm.alb_p99_latency.alarm_name,
    ],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.ms_pod_cpu_high)) : aws_cloudwatch_metric_alarm.ms_pod_cpu_high[k].alarm_name],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.ms_pod_memory_high)) : aws_cloudwatch_metric_alarm.ms_pod_memory_high[k].alarm_name],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.ms_container_restarts)) : aws_cloudwatch_metric_alarm.ms_container_restarts[k].alarm_name],
    [for k in sort(keys(aws_cloudwatch_metric_alarm.alb_ms_unhealthy_hosts)) : aws_cloudwatch_metric_alarm.alb_ms_unhealthy_hosts[k].alarm_name],
  )

  alb_target_health_metrics = concat(
    [
      for name in sort(keys(var.ms_target_group_arn_suffixes)) : [
        "AWS/ApplicationELB",
        "HealthyHostCount",
        "TargetGroup",
        var.ms_target_group_arn_suffixes[name],
        "LoadBalancer",
        var.alb_arn_suffix,
        { label = "${name} Healthy", stat = "Minimum" },
      ]
    ],
    [
      for name in sort(keys(var.ms_target_group_arn_suffixes)) : [
        "AWS/ApplicationELB",
        "UnHealthyHostCount",
        "TargetGroup",
        var.ms_target_group_arn_suffixes[name],
        "LoadBalancer",
        var.alb_arn_suffix,
        { label = "${name} UnHealthy", stat = "Maximum" },
      ]
    ],
    [
      for name in sort(keys(var.obs_target_group_arn_suffixes)) : [
        "AWS/ApplicationELB",
        "HealthyHostCount",
        "TargetGroup",
        var.obs_target_group_arn_suffixes[name],
        "LoadBalancer",
        var.alb_arn_suffix,
        { label = "${name} Healthy", stat = "Minimum" },
      ]
    ],
    [
      for name in sort(keys(var.obs_target_group_arn_suffixes)) : [
        "AWS/ApplicationELB",
        "UnHealthyHostCount",
        "TargetGroup",
        var.obs_target_group_arn_suffixes[name],
        "LoadBalancer",
        var.alb_arn_suffix,
        { label = "${name} UnHealthy", stat = "Maximum" },
      ]
    ],
  )
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.name}-observability"

  dashboard_body = jsonencode({
    start          = "-PT8H"
    periodOverride = "inherit"
    widgets = [
      {
        type   = "text"
        x      = 0
        y      = 0
        width  = 24
        height = 1
        properties = {
          markdown = "# Observabilidad ${var.name} — Clúster EKS `${var.cluster_name}` (Container Insights, RDS y ALB)"
        }
      },
      {
        type   = "alarm"
        x      = 0
        y      = 1
        width  = 24
        height = 4
        properties = {
          title  = "Estado de Alarmas (${var.name})"
          alarms = local.all_alarm_arns
        }
      },
      {
        type   = "text"
        x      = 0
        y      = 5
        width  = 24
        height = 1
        properties = {
          markdown = "## EKS Nodos — Container Insights (CPU y Memoria)"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "CPU de Nodos EKS (%)"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          yAxis = {
            left = {
              min   = 0
              max   = 100
              label = "%"
            }
          }
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,InstanceId,NodeName} ClusterName=\"${var.cluster_name}\" MetricName=\"node_cpu_utilization\"', 'Average', 60)", id = "e_node_cpu", label = "Nodo $${PROP('Dim.NodeName')}" }],
            ["ContainerInsights", "node_cpu_utilization", "ClusterName", var.cluster_name, { label = "Promedio Clúster", stat = "Average", period = 60 }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "Memoria de Nodos EKS (%)"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          yAxis = {
            left = {
              min   = 0
              max   = 100
              label = "%"
            }
          }
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,InstanceId,NodeName} ClusterName=\"${var.cluster_name}\" MetricName=\"node_memory_utilization\"', 'Average', 60)", id = "e_node_mem", label = "Nodo $${PROP('Dim.NodeName')}" }],
            ["ContainerInsights", "node_memory_utilization", "ClusterName", var.cluster_name, { label = "Promedio Clúster", stat = "Average", period = 60 }],
          ]
        }
      },
      {
        type   = "text"
        x      = 0
        y      = 12
        width  = 24
        height = 1
        properties = {
          markdown = "## Microservicios (${var.app_namespace}) e Istio/Kiali (${var.istio_namespace}) — CPU, Memoria y Reinicios"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 13
        width  = 12
        height = 6
        properties = {
          title   = "Pods ${var.app_namespace} — CPU % y % sobre límite"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          yAxis = {
            left = {
              min   = 0
              label = "%"
            }
          }
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.app_namespace}\" MetricName=\"pod_cpu_utilization\"', 'Average', 60)", id = "e_pod_cpu", label = "$${PROP('Dim.PodName')} CPU %" }],
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.app_namespace}\" MetricName=\"pod_cpu_utilization_over_pod_limit\"', 'Average', 60)", id = "e_pod_cpu_lim", label = "$${PROP('Dim.PodName')} CPU % límite" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 13
        width  = 12
        height = 6
        properties = {
          title   = "Pods ${var.app_namespace} — Memoria % y % sobre límite"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          yAxis = {
            left = {
              min   = 0
              label = "%"
            }
          }
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.app_namespace}\" MetricName=\"pod_memory_utilization\"', 'Average', 60)", id = "e_pod_mem", label = "$${PROP('Dim.PodName')} Mem %" }],
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.app_namespace}\" MetricName=\"pod_memory_utilization_over_pod_limit\"', 'Average', 60)", id = "e_pod_mem_lim", label = "$${PROP('Dim.PodName')} Mem % límite" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 19
        width  = 8
        height = 6
        properties = {
          title   = "Pods ${var.app_namespace} — Memoria Working Set (Bytes)"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.app_namespace}\" MetricName=\"pod_memory_working_set\"', 'Average', 60)", id = "e_pod_mem_ws", label = "$${PROP('Dim.PodName')}" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 8
        y      = 19
        width  = 8
        height = 6
        properties = {
          title   = "Pods ${var.app_namespace} — Reinicios de Contenedores"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.app_namespace}\" MetricName=\"pod_number_of_container_restarts\"', 'Sum', 60)", id = "e_pod_restarts", label = "$${PROP('Dim.PodName')}" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 16
        y      = 19
        width  = 8
        height = 6
        properties = {
          title   = "Pods ${var.istio_namespace} — CPU % y Memoria %"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          yAxis = {
            left = {
              min   = 0
              label = "%"
            }
          }
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.istio_namespace}\" MetricName=\"pod_cpu_utilization\"', 'Average', 60)", id = "e_istio_cpu", label = "$${PROP('Dim.PodName')} CPU %" }],
            [{ expression = "SEARCH('{ContainerInsights,ClusterName,Namespace,PodName} ClusterName=\"${var.cluster_name}\" Namespace=\"${var.istio_namespace}\" MetricName=\"pod_memory_utilization\"', 'Average', 60)", id = "e_istio_mem", label = "$${PROP('Dim.PodName')} Mem %" }],
          ]
        }
      },
      {
        type   = "text"
        x      = 0
        y      = 25
        width  = 24
        height = 1
        properties = {
          markdown = "## RDS PostgreSQL (${var.db_identifier}) y Application Load Balancer"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 26
        width  = 12
        height = 6
        properties = {
          title   = "RDS — CPU (%) y Conexiones"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          yAxis = {
            left = {
              min   = 0
              max   = 100
              label = "CPU %"
            }
            right = {
              min   = 0
              label = "Conexiones"
            }
          }
          metrics = [
            ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", var.db_identifier, { label = "CPU (%)", stat = "Average", yAxis = "left" }],
            ["AWS/RDS", "DatabaseConnections", "DBInstanceIdentifier", var.db_identifier, { label = "Conexiones", stat = "Average", yAxis = "right" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 26
        width  = 12
        height = 6
        properties = {
          title   = "RDS — Memoria Libre y Almacenamiento Libre (Bytes)"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          metrics = [
            ["AWS/RDS", "FreeableMemory", "DBInstanceIdentifier", var.db_identifier, { label = "Memoria Libre (Bytes)", stat = "Average" }],
            ["AWS/RDS", "FreeStorageSpace", "DBInstanceIdentifier", var.db_identifier, { label = "Almacenamiento Libre (Bytes)", stat = "Average" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 32
        width  = 8
        height = 6
        properties = {
          title   = "ALB — Requests y Errores 4XX/5XX"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { label = "Requests", stat = "Sum" }],
            ["AWS/ApplicationELB", "HTTPCode_Target_4XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "Target 4XX", stat = "Sum" }],
            ["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "Target 5XX", stat = "Sum" }],
            ["AWS/ApplicationELB", "HTTPCode_ELB_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "ELB 5XX", stat = "Sum" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 8
        y      = 32
        width  = 8
        height = 6
        properties = {
          title   = "ALB — Latencia de Respuesta (p99 y p90)"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          yAxis = {
            left = {
              min   = 0
              label = "Segundos"
            }
          }
          metrics = [
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { label = "Latencia p99 (s)", stat = "p99" }],
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { label = "Latencia p90 (s)", stat = "p90" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 16
        y      = 32
        width  = 8
        height = 6
        properties = {
          title   = "ALB — Salud de Target Groups"
          region  = var.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          metrics = local.alb_target_health_metrics
        }
      },
      {
        type   = "text"
        x      = 0
        y      = 38
        width  = 24
        height = 1
        properties = {
          markdown = "## Logs de Contenedores — Microservicios (${var.app_namespace})"
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 39
        width  = 24
        height = 7
        properties = {
          title  = "Logs Recientes — Microservicios (${var.app_namespace})"
          region = var.region
          view   = "table"
          query  = "SOURCE '/aws/containerinsights/${var.cluster_name}/application' | fields @timestamp, kubernetes.pod_name, kubernetes.container_name, log\n| filter kubernetes.namespace_name = '${var.app_namespace}'\n| sort @timestamp desc\n| limit 50"
        }
      },
    ]
  })
}
