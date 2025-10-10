# ========================================
# Production Environment - Main
# ========================================
# 本番環境の構築（全モジュールを組み合わせ）

# --------------------------------------------------
# Terraform Settings
# --------------------------------------------------

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # S3バックエンド（State保存先）
  backend "s3" {
    bucket       = "myapp-terraform-state-prd" # 本番用バケット
    key          = "prd/terraform.tfstate"
    region       = "ap-northeast-1"
    encrypt      = true
    use_lockfile = true # State Lock（Terraform v1.10+）
  }
}

# --------------------------------------------------
# Provider Configuration
# --------------------------------------------------

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = var.env_name
      Project     = var.project_name
      ManagedBy   = "Terraform"
      Critical    = "true" # 本番環境マーク
    }
  }
}

# --------------------------------------------------
# Local Values
# --------------------------------------------------

locals {
  common_tags = merge(
    var.common_tags,
    {
      Environment = var.env_name
      Project     = var.project_name
      Backup      = "required" # バックアップ対象
    }
  )
}

# --------------------------------------------------
# Networking Module
# --------------------------------------------------

module "networking" {
  source = "../../modules/networking"

  project_name         = var.project_name
  env_name             = var.env_name
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  nat_gateway_count    = var.nat_gateway_count # 本番は2個推奨

  common_tags = local.common_tags
}

# --------------------------------------------------
# ECR Module
# --------------------------------------------------

module "ecr" {
  source = "../../modules/ecr"

  project_name                  = var.project_name
  env_name                      = var.env_name
  repositories                  = var.ecr_repositories
  image_retention_count         = var.image_retention_count         # 本番は10個推奨
  enable_scan_on_push           = var.enable_scan_on_push           # 本番はtrue推奨
  enable_image_tag_immutability = var.enable_image_tag_immutability # 本番はtrue推奨

  common_tags = local.common_tags
}

# --------------------------------------------------
# IAM Module
# --------------------------------------------------

module "iam" {
  source = "../../modules/iam"

  project_name   = var.project_name
  env_name       = var.env_name
  aws_account_id = var.aws_account_id
  aws_region     = var.aws_region

  # GitHub OIDC設定
  enable_github_oidc  = var.enable_github_oidc
  github_org          = var.github_org
  github_repositories = var.github_repositories
  github_branches     = var.github_branches # 本番は["main"]のみ推奨

  # ECS設定
  ecr_repository_arns = values(module.ecr.repository_arns)
  secrets_arns        = var.secrets_arns
  enable_ecs_exec     = var.enable_ecs_exec # 本番はfalse推奨

  # Cloudflare R2設定
  enable_r2_access = var.enable_r2_access
  r2_bucket_names  = var.r2_bucket_names

  # CloudWatch Logs
  log_retention_days = var.log_retention_days # 本番は30〜90日推奨

  # 追加ポリシー
  additional_task_policy_statements = var.additional_task_policy_statements

  common_tags = local.common_tags
}

# --------------------------------------------------
# ALB Module
# --------------------------------------------------

module "alb" {
  source = "../../modules/alb"

  project_name      = var.project_name
  env_name          = var.env_name
  vpc_id            = module.networking.vpc_id
  public_subnet_ids = module.networking.public_subnet_ids
  vpc_cidr          = module.networking.vpc_cidr

  # SSL設定（本番環境は必須）
  domain_name           = var.domain_name
  create_route53_record = var.create_route53_record
  route53_zone_id       = var.route53_zone_id
  certificate_arn       = var.certificate_arn

  # ターゲット設定
  target_port     = var.container_port
  target_protocol = "HTTP"
  target_type     = "ip"

  # ヘルスチェック設定（本番は厳密に）
  health_check_path                = var.health_check_path
  health_check_interval            = var.health_check_interval
  health_check_timeout             = var.health_check_timeout
  health_check_healthy_threshold   = var.health_check_healthy_threshold
  health_check_unhealthy_threshold = var.health_check_unhealthy_threshold
  health_check_matcher             = var.health_check_matcher

  # その他設定
  idle_timeout               = var.alb_idle_timeout
  deregistration_delay       = var.deregistration_delay
  enable_deletion_protection = var.enable_alb_deletion_protection # 本番はtrue推奨
  enable_access_logs         = var.enable_alb_access_logs         # 本番はtrue推奨
  access_logs_bucket         = var.alb_access_logs_bucket

  common_tags = local.common_tags
}

# --------------------------------------------------
# ECS Module
# --------------------------------------------------

module "ecs" {
  source = "../../modules/ecs"

  project_name = var.project_name
  env_name     = var.env_name
  aws_region   = var.aws_region

  # ネットワーク設定
  vpc_id                = module.networking.vpc_id
  private_subnet_ids    = module.networking.private_subnet_ids
  alb_security_group_id = module.alb.alb_security_group_id
  target_group_arn      = module.alb.target_group_arn

  # コンテナ設定
  container_image = var.container_image
  container_name  = var.container_name
  container_port  = var.container_port

  # タスク定義（本番スペック）
  task_cpu    = var.task_cpu
  task_memory = var.task_memory

  # サービス設定（本番は最低2タスク推奨）
  desired_count          = var.desired_count
  enable_execute_command = var.enable_ecs_exec # 本番はfalse推奨

  # デプロイ設定（ダウンタイムなし）
  deployment_minimum_healthy_percent = var.deployment_minimum_healthy_percent
  deployment_maximum_percent         = var.deployment_maximum_percent

  # オートスケーリング（本番は有効推奨）
  enable_autoscaling        = var.enable_autoscaling
  autoscaling_min_capacity  = var.autoscaling_min_capacity
  autoscaling_max_capacity  = var.autoscaling_max_capacity
  autoscaling_cpu_threshold = var.autoscaling_cpu_threshold

  # 環境変数
  environment_variables = var.environment_variables
  secrets               = var.secrets

  # IAMロール
  task_execution_role_arn = module.iam.ecs_task_execution_role_arn
  task_role_arn           = module.iam.ecs_task_role_arn

  # CloudWatch Logs
  log_group_name    = module.iam.cloudwatch_log_group_name
  log_stream_prefix = "ecs"

  # ヘルスチェック
  health_check_grace_period = var.health_check_grace_period

  common_tags = local.common_tags

  depends_on = [
    module.alb
  ]
}
