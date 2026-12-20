# Copyright 2026 Automate the Cloud Inc.
# SPDX-License-Identifier: Apache-2.0

# An Aurora PostgreSQL cluster with one Aurora Serverless v2 instance, in private subnets
# you give, reachable from anywhere in the VPC. The instance pauses when nothing has been
# connected for ten minutes, and grows to 4 Aurora capacity units under load.

terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "vpc_id" {
  description = "ID of the VPC to create the cluster in"
  type        = string
}

variable "subnet_ids" {
  description = "IDs of private subnets for the cluster, in at least two Availability Zones"
  type        = list(string)
}

variable "deletion_protection" {
  description = "Refuse to delete the cluster. Set it to false and apply before terraform destroy."
  type        = bool
  default     = true
}

data "aws_vpc" "this" {
  id = var.vpc_id
}

resource "aws_db_subnet_group" "this" {
  name       = "example-serverless"
  subnet_ids = var.subnet_ids
}

module "aurora" {
  source = "../../"

  details = {
    scope       = "Example"
    purpose     = "Reports Database"
    environment = "Development"
  }

  name                 = "example-serverless"
  engine               = "aurora-postgresql"
  vpc_id               = var.vpc_id
  db_subnet_group_name = aws_db_subnet_group.this.name
  database_name        = "reports"
  deletion_protection  = var.deletion_protection

  # The two go together: db.serverless instances, and the limits their capacity moves between.
  instances = {
    instance_class = "db.serverless"
  }

  serverless = {
    min_capacity             = 0
    max_capacity             = 4
    seconds_until_auto_pause = 600
  }

  security_group_ingress = {
    vpc = { cidr_ipv4 = data.aws_vpc.this.cidr_block, description = "Anything in the VPC" }
  }
}

output "cluster" {
  description = "Where to connect, and the Secrets Manager secret that holds the master password"
  value = {
    endpoint        = module.aurora.metadata.rds_cluster.endpoint
    reader_endpoint = module.aurora.metadata.rds_cluster.reader_endpoint
    port            = module.aurora.metadata.rds_cluster.port
    master_username = module.aurora.metadata.rds_cluster.master_username
    secret_arn      = module.aurora.metadata.rds_cluster.master_user_secret[0].secret_arn
  }
}
