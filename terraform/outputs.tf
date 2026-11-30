output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.network.private_subnet_ids
}
output "ecr_repository_url" {
  value = module.app.ecr_repository_url
}

output "alb_dns_name" {
  value = module.app.alb_dns_name
}
output "db_endpoint" {
  value = module.data.db_endpoint
}
output "orders_queue_url" {
  value = module.events.queue_url
}

output "orders_dlq_url" {
  value = module.events.dlq_url
}

output "worker_ecr_repository_url" {
  value = module.events.worker_ecr_repository_url
}

output "app_image_uri" {
  value = var.image_uri
}

output "worker_image_uri" {
  value = var.worker_image_uri
}

output "alerts_topic_arn" {
  value = module.monitoring.alerts_topic_arn
}

output "dashboard_name" {
  value = module.monitoring.dashboard_name
}
