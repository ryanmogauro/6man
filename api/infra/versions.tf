terraform {
  # 1.10 is the floor because the S3 backend below uses native state locking
  # (use_lockfile), which replaced the separate DynamoDB lock table.
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state, so the stack is not tied to one laptop. Create the bucket
  # before the first `terraform init` — see README.md, step 1. To run with local
  # state instead, delete this block.
  backend "s3" {
    bucket       = "bird-terraform-state-115568633905"
    key          = "bird-api/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "bird"
      Component = "api"
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}
