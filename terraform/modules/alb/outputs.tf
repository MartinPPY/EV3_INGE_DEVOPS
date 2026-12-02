output "dns_name" {
  value = aws_lb.this.dns_name
}

output "target_group_arns" {
  value = { for name, tg in aws_lb_target_group.ms : name => tg.arn }
}

output "arn_suffix" {
  value = aws_lb.this.arn_suffix
}

output "ms_target_group_arn_suffixes" {
  value = { for name, tg in aws_lb_target_group.ms : name => tg.arn_suffix }
}

output "obs_target_group_arn_suffixes" {
  value = { for name, tg in aws_lb_target_group.obs : name => tg.arn_suffix }
}
