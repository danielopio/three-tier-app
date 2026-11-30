terraform {
  backend "s3" {
    bucket       = "danielopio-tfstate-330907588959"
    key          = "week2/three-tier-app/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
