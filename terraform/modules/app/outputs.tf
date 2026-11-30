output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "alb_dns_name" {
  value = aws_lb.app.dns_name
}

output "cluster_name" {
  value = aws_ecs_cluster.app.name
}
output "tasks_security_group_id" {
  value = aws_security_group.tasks.id
}

output "task_role_name" {
  value = aws_iam_role.task.name
}
