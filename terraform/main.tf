terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.74"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project = var.project_name
    }
  }
}

# AWS Academy no permite crear roles IAM: cluster y nodos usan LabRole.
data "aws_iam_role" "lab" {
  name = "LabRole"
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = length(var.azs) > 0 ? var.azs : slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source = "./modules/vpc"

  name                = var.project_name
  vpc_cidr            = var.vpc_cidr
  azs                 = local.azs
  public_subnet_cidrs = var.public_subnet_cidrs
  data_subnet_cidr    = var.data_subnet_cidr
  app_subnet_cidr     = var.app_subnet_cidr
}

module "resources" {
  source = "./resources"

  name          = var.project_name
  vpc_id        = module.vpc.vpc_id
  microservices = var.microservices
  observability = var.observability
}

module "eks" {
  source = "./modules/eks"

  cluster_name       = "${var.project_name}-eks"
  kubernetes_version = var.kubernetes_version
  role_arn           = data.aws_iam_role.lab.arn
  cluster_subnet_ids = [module.vpc.data_subnet_id, module.vpc.app_subnet_id]
  node_subnet_ids    = [module.vpc.app_subnet_id]
  node_sg_id         = module.resources.ms_sg_id
  instance_types     = var.node_instance_types
  desired_size       = var.node_desired_size
  min_size           = var.node_min_size
  max_size           = var.node_max_size
}

module "rds" {
  source = "./modules/rds"

  name              = var.project_name
  subnet_ids        = [module.vpc.data_subnet_id, module.vpc.app_subnet_id]
  availability_zone = module.vpc.data_subnet_az
  sg_id             = module.resources.rds_sg_id
  engine_version    = var.postgres_version
  instance_class    = var.db_instance_class
  allocated_storage = var.db_allocated_storage
  db_name           = var.db_name
  db_username       = var.db_username
  db_password       = var.db_password
}

module "alb" {
  source = "./modules/alb"

  name                   = var.project_name
  vpc_id                 = module.vpc.vpc_id
  subnet_ids             = module.vpc.public_subnet_ids
  sg_id                  = module.resources.alb_sg_id
  autoscaling_group_name = module.eks.node_asg_name
  microservices          = var.microservices
  observability          = var.observability
}

module "cloudwatch" {
  source = "./modules/cloudwatch"

  name                                = var.project_name
  region                              = var.region
  cluster_name                        = module.eks.cluster_name
  node_group_id                       = module.eks.node_group_id
  db_identifier                       = module.rds.identifier
  alb_arn_suffix                      = module.alb.arn_suffix
  ms_target_group_arn_suffixes        = module.alb.ms_target_group_arn_suffixes
  obs_target_group_arn_suffixes       = module.alb.obs_target_group_arn_suffixes
  microservices                       = keys(var.microservices)
  log_retention_days                  = var.cloudwatch_log_retention_days
  enable_container_insights_addon     = var.enable_container_insights_addon
  cpu_alarm_threshold                 = var.cloudwatch_cpu_alarm_threshold
  memory_alarm_threshold              = var.cloudwatch_memory_alarm_threshold
  rds_freeable_memory_threshold_bytes = var.cloudwatch_rds_freeable_memory_threshold_bytes
  alb_5xx_threshold                   = var.cloudwatch_alb_5xx_threshold
  alb_p99_latency_threshold_seconds   = var.cloudwatch_alb_p99_latency_threshold_seconds
}
