output "db_address" {
  value = aws_db_instance.app.address
}

output "db_port" {
  value = aws_db_instance.app.port
}

output "db_name" {
  value = aws_db_instance.app.db_name
}

output "db_user" {
  value = aws_db_instance.app.username
}

output "db_endpoint" {
  value = aws_db_instance.app.endpoint
}

output "secret_arn" {
  value = aws_secretsmanager_secret.db.arn
}
output "db_security_group_id" {
  value = aws_security_group.db.id
}
