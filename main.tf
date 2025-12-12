terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"
  
  project_name = var.project_name
  environment  = var.environment
}

# EC2 Module
module "ec2" {
  source = "./modules/ec2"
  
  project_name          = var.project_name
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  public_subnet_ids     = module.vpc.public_subnet_ids
  private_subnet_ids    = module.vpc.private_subnet_ids
  alb_security_group_id = module.alb.alb_security_group_id
  key_pair_name         = var.key_pair_name
}

# ALB Module
module "alb" {
  source = "./modules/alb"
  
  project_name      = var.project_name
  environment       = var.environment
  vpc_id            = module.vpc.vpc_id
  public_subnet_ids = module.vpc.public_subnet_ids
}

# Attach EC2 instances to NGINX target group
# NGINX handles all routing including /docker proxy to port 8080
resource "aws_lb_target_group_attachment" "instance_1_nginx" {
  target_group_arn = module.alb.nginx_target_group_arn
  target_id        = module.ec2.instance_1_id
  port             = 80
}

resource "aws_lb_target_group_attachment" "instance_2_nginx" {
  target_group_arn = module.alb.nginx_target_group_arn
  target_id        = module.ec2.instance_2_id
  port             = 80
}
