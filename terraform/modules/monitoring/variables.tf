variable "project" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "alb_arn_suffix" {
  type = string
}

variable "target_group_arn_suffix" {
  type = string
}

variable "state_machine_arn" {
  type = string
}

variable "alert_email" {
  type = string
}
