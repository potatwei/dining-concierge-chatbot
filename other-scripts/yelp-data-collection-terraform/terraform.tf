terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.31"
    }
    null = {
      source = "hashicorp/null"
    }
  }
  required_version = ">= 1.2"
}
