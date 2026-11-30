variable "project" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "tasks_security_group_id" {
  type = string
}

variable "task_role_name" {
  type = string
}
variable "worker_security_group_id" {
  type = string
}
