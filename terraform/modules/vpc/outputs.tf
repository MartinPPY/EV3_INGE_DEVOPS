output "vpc_id" {
  value = aws_vpc.this.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "data_subnet_id" {
  value = aws_subnet.data.id
}

output "data_subnet_az" {
  value = aws_subnet.data.availability_zone
}

output "app_subnet_id" {
  value = aws_subnet.app.id
}
