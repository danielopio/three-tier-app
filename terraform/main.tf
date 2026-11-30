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
}
module "data" {
  source = "./modules/data"

  project                 = var.project
  vpc_id                  = module.network.vpc_id
  private_subnet_ids      = module.network.private_subnet_ids
  tasks_security_group_id = module.app.tasks_security_group_id
  task_role_name          = module.app.task_role_name
}

