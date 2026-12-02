output "alb_sg_id" {
  value = aws_security_group.alb.id
}

output "ms_sg_id" {
  value = aws_security_group.ms.id
}

output "rds_sg_id" {
  value = aws_security_group.rds.id
}

output "ecr_repository_urls" {
  value = { for name, repo in aws_ecr_repository.ms : name => repo.repository_url }
}

output "ecr_registry" {
  value = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.region}.amazonaws.com"
}
