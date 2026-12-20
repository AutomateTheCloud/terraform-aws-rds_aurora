# Copyright 2026 Automate the Cloud Inc.
# SPDX-License-Identifier: Apache-2.0

mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { region = "us-east-1", description = "US East (N. Virginia)" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_resource "aws_security_group" {
    defaults = { id = "sg-0123456789abcdef0", arn = "arn:aws:ec2:us-east-1:111111111111:security-group/sg-0123456789abcdef0" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111111111111:role/orders-rds-monitoring-1" }
  }
  mock_resource "aws_rds_cluster" {
    defaults = { arn = "arn:aws:rds:us-east-1:111111111111:cluster:orders", id = "orders" }
  }
}

variables {
  details              = { scope = "Test", purpose = "Orders Database", environment = "test" }
  name                 = "orders"
  engine               = "aurora-postgresql"
  vpc_id               = "vpc-0123456789abcdef0"
  db_subnet_group_name = "private"
  instances            = { instance_class = "db.serverless" }
}

# Found in AWS: after the minimum was raised from 0, the provider kept the old pause delay
# in its state and read 0 back, so the next plan showed metadata changing.
run "metadata_has_no_pause_delay_without_pausing" {
  command = apply
  variables {
    serverless = { min_capacity = 0.5, max_capacity = 2 }
  }
  override_resource {
    target = aws_rds_cluster.this
    values = {
      # The value for each block: only the computed attribute needs one.
      serverlessv2_scaling_configuration = { seconds_until_auto_pause = 900 }
    }
  }
  assert {
    condition     = length(output.metadata.rds_cluster.serverlessv2_scaling_configuration) == 1 && output.metadata.rds_cluster.serverlessv2_scaling_configuration[0].min_capacity == 0.5 && output.metadata.rds_cluster.serverlessv2_scaling_configuration[0].max_capacity == 2 && output.metadata.rds_cluster.serverlessv2_scaling_configuration[0].seconds_until_auto_pause == null
    error_message = "With a minimum above 0, metadata must show no pause delay, whatever the provider saved."
  }
}

run "metadata_keeps_the_pause_delay_when_pausing" {
  command = apply
  variables {
    serverless = { min_capacity = 0, max_capacity = 2, seconds_until_auto_pause = 900 }
  }
  assert {
    condition     = output.metadata.rds_cluster.serverlessv2_scaling_configuration[0].seconds_until_auto_pause == 900 && output.metadata.rds_cluster.serverlessv2_scaling_configuration[0].min_capacity == 0
    error_message = "With a minimum of 0, metadata shows the pause delay."
  }
}
