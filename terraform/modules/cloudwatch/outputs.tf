output "dashboard_name" {
  description = "Nombre del dashboard principal de CloudWatch."
  value       = aws_cloudwatch_dashboard.main.dashboard_name
}

output "dashboard_url" {
  description = "URL directa al dashboard de CloudWatch en la consola AWS."
  value       = "https://${var.region}.console.aws.amazon.com/cloudwatch/home?region=${var.region}#dashboards/dashboard/${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "container_insights_url" {
  description = "URL directa a Container Insights (EKS Cluster) en la consola AWS."
  value       = "https://${var.region}.console.aws.amazon.com/cloudwatch/home?region=${var.region}#container-insights:performance/EKS:Cluster"
}

output "log_group_names" {
  description = "Mapa tipo => nombre de los Log Groups de Container Insights gestionados."
  value       = { for k, lg in aws_cloudwatch_log_group.container_insights : k => lg.name }
}

output "alarm_names" {
  description = "Lista de nombres de todas las alarmas CloudWatch creadas."
  value       = local.all_alarm_names
}

output "addon_arn" {
  description = "ARN del EKS add-on amazon-cloudwatch-observability (null si está deshabilitado)."
  value       = try(aws_eks_addon.cloudwatch_observability[0].arn, null)
}
