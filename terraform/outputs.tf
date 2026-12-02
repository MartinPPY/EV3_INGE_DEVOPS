output "alb_dns_name" {
  value = "http://${module.alb.dns_name}"
}

output "kiali_url" {
  value = "http://${module.alb.dns_name}:${var.observability["kiali"].listener_port}/kiali"
}

output "prometheus_url" {
  value = "http://${module.alb.dns_name}:${var.observability["prometheus"].listener_port}"
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "ecr_repository_urls" {
  value = module.resources.ecr_repository_urls
}

output "ecr_login_command" {
  value = "aws ecr get-login-password --region ${var.region} | docker login --username AWS --password-stdin ${module.resources.ecr_registry}"
}

output "docker_push_commands" {
  value = {
    for name, url in module.resources.ecr_repository_urls : name => join(" && ", [
      "docker build -t ${name}:latest <ruta-${name}>",
      "docker tag ${name}:latest ${url}:latest",
      "docker push ${url}:latest",
    ])
  }
}

output "rds_endpoint" {
  value = module.rds.address
}

output "rds_port" {
  value = module.rds.port
}

output "db_name" {
  value = module.rds.db_name
}

output "microservice_node_ports" {
  description = "nodePort fijo que debe declarar cada Service (type: NodePort)."
  value       = { for name, ms in var.microservices : name => ms.node_port }
}

output "cloudwatch_dashboard_name" {
  description = "Nombre del dashboard de observabilidad en CloudWatch."
  value       = module.cloudwatch.dashboard_name
}

output "cloudwatch_dashboard_url" {
  description = "URL directa del dashboard de observabilidad en CloudWatch."
  value       = module.cloudwatch.dashboard_url
}

output "cloudwatch_container_insights_url" {
  description = "URL directa de Container Insights para EKS en CloudWatch."
  value       = module.cloudwatch.container_insights_url
}

output "cloudwatch_log_groups" {
  description = "Mapa tipo => nombre de los Log Groups de Container Insights gestionados por Terraform."
  value       = module.cloudwatch.log_group_names
}

output "cloudwatch_alarm_names" {
  description = "Nombres de todas las alarmas CloudWatch creadas para EKS, microservicios, RDS y ALB."
  value       = module.cloudwatch.alarm_names
}
