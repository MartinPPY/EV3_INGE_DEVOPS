data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# --- Security groups ---

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb-sg"
  description = "ALB publico HTTP"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-alb-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

# Kiali y Prometheus quedan públicos por pedido explícito (sin autenticación).
resource "aws_vpc_security_group_ingress_rule" "alb_obs" {
  for_each = var.observability

  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = each.value.listener_port
  to_port           = each.value.listener_port
  description       = "Publico -> ${each.key}"
}

resource "aws_vpc_security_group_egress_rule" "alb_all" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_security_group" "ms" {
  name        = "${var.name}-ms-sg"
  description = "Nodos EKS que ejecutan los microservicios"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-ms-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "ms_from_alb" {
  for_each = var.microservices

  security_group_id            = aws_security_group.ms.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = each.value.node_port
  to_port                      = each.value.node_port
  description                  = "ALB -> NodePort ${each.key}"
}

resource "aws_vpc_security_group_ingress_rule" "obs_from_alb" {
  for_each = var.observability

  security_group_id            = aws_security_group.ms.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = each.value.node_port
  to_port                      = each.value.node_port
  description                  = "ALB -> NodePort ${each.key}"
}

resource "aws_vpc_security_group_ingress_rule" "ms_self" {
  security_group_id            = aws_security_group.ms.id
  referenced_security_group_id = aws_security_group.ms.id
  ip_protocol                  = "-1"
  description                  = "Trafico entre nodos"
}

resource "aws_vpc_security_group_egress_rule" "ms_all" {
  security_group_id = aws_security_group.ms.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_security_group" "rds" {
  name        = "${var.name}-rds-sg"
  description = "PostgreSQL solo desde los microservicios"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-rds-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_ms" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_security_group.ms.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_egress_rule" "rds_all" {
  security_group_id = aws_security_group.rds.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# --- ECR ---

resource "aws_ecr_repository" "ms" {
  for_each = var.microservices

  name                 = "${var.name}/${each.key}"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
}
