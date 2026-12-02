# Sin AWS Load Balancer Controller (requiere IRSA/roles IAM, bloqueados en Academy):
# el ALB lo gestiona Terraform y enruta a NodePorts fijos registrando el ASG del node group.
resource "aws_lb" "this" {
  name               = "${var.name}-alb"
  load_balancer_type = "application"
  internal           = false
  subnets            = var.subnet_ids
  security_groups    = [var.sg_id]
}

resource "aws_lb_target_group" "ms" {
  for_each = var.microservices

  # Límite AWS de 32 caracteres.
  name                 = substr("${var.name}-${each.key}", 0, 32)
  target_type          = "instance"
  port                 = each.value.node_port
  protocol             = "HTTP"
  vpc_id               = var.vpc_id
  deregistration_delay = 30

  health_check {
    path                = each.value.health_path
    port                = "traffic-port"
    protocol            = "HTTP"
    matcher             = "200"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    interval            = 15
  }
}

resource "aws_autoscaling_attachment" "ms" {
  for_each = var.microservices

  autoscaling_group_name = var.autoscaling_group_name
  lb_target_group_arn    = aws_lb_target_group.ms[each.key].arn
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "text/plain"
      message_body = "Not Found"
      status_code  = "404"
    }
  }
}

resource "aws_lb_listener_rule" "ms" {
  for_each = var.microservices

  listener_arn = aws_lb_listener.http.arn
  priority     = 100 + index(keys(var.microservices), each.key)

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ms[each.key].arn
  }

  condition {
    path_pattern {
      values = each.value.path_patterns
    }
  }
}

# Dashboards del mesh: un listener por herramienta para no reescribir rutas (Kiali usa web_root /kiali).
resource "aws_lb_target_group" "obs" {
  for_each = var.observability

  name                 = substr("${var.name}-${each.key}", 0, 32)
  target_type          = "instance"
  port                 = each.value.node_port
  protocol             = "HTTP"
  vpc_id               = var.vpc_id
  deregistration_delay = 30

  health_check {
    path                = each.value.health_path
    port                = "traffic-port"
    protocol            = "HTTP"
    matcher             = "200"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    interval            = 15
  }
}

resource "aws_autoscaling_attachment" "obs" {
  for_each = var.observability

  autoscaling_group_name = var.autoscaling_group_name
  lb_target_group_arn    = aws_lb_target_group.obs[each.key].arn
}

resource "aws_lb_listener" "obs" {
  for_each = var.observability

  load_balancer_arn = aws_lb.this.arn
  port              = each.value.listener_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.obs[each.key].arn
  }
}
