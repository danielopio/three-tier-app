output "queue_url" {
  value = aws_sqs_queue.orders.url
}

output "queue_arn" {
  value = aws_sqs_queue.orders.arn
}

output "dlq_url" {
  value = aws_sqs_queue.orders_dlq.url
}

output "worker_ecr_repository_url" {
  value = aws_ecr_repository.worker.repository_url
}

output "state_machine_arn" {
  value = aws_sfn_state_machine.orders.arn
}
output "worker_security_group_id" {
  value = aws_security_group.worker.id
}
