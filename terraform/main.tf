provider "aws" {
  region = var.aws_region
}

module "network" {
  source = "./modules/network"

  project              = var.project
  vpc_cidr             = var.vpc_cidr
  azs                  = var.azs
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
}
module "app" {
  source = "./modules/app"

  project            = var.project
  aws_region         = var.aws_region
  vpc_id             = module.network.vpc_id
  public_subnet_ids  = module.network.public_subnet_ids
  private_subnet_ids = module.network.private_subnet_ids
  image_uri          = var.image_uri
  db_host            = module.data.db_address
  db_port            = module.data.db_port
  db_name            = module.data.db_name
  db_user            = module.data.db_user
  db_secret_arn      = module.data.secret_arn
  order_queue_url    = module.events.queue_url
}
module "data" {
  source = "./modules/data"

  project                  = var.project
  vpc_id                   = module.network.vpc_id
  private_subnet_ids       = module.network.private_subnet_ids
  tasks_security_group_id  = module.app.tasks_security_group_id
  task_role_name           = module.app.task_role_name
  worker_security_group_id = module.events.worker_security_group_id
}


module "events" {
  source = "./modules/events"

  project              = var.project
  aws_region           = var.aws_region
  vpc_id               = module.network.vpc_id
  private_subnet_ids   = module.network.private_subnet_ids
  db_host              = module.data.db_address
  db_port              = module.data.db_port
  db_name              = module.data.db_name
  db_user              = module.data.db_user
  db_secret_arn        = module.data.secret_arn
  db_security_group_id = module.data.db_security_group_id
  task_role_name       = module.app.task_role_name
  worker_image_uri     = var.worker_image_uri
}

module "monitoring" {
  source = "./modules/monitoring"

  project                 = var.project
  aws_region              = var.aws_region
  alb_arn_suffix          = module.app.alb_arn_suffix
  target_group_arn_suffix = module.app.target_group_arn_suffix
  state_machine_arn       = module.events.state_machine_arn
  alert_email             = var.alert_email
}
