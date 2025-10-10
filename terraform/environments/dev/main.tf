# ========================================
# Development Environment - Main
# ========================================
# 開発環境の構築（全モジュールを組み合わせ）

# --------------------------------------------------
# Terraform Settings
# --------------------------------------------------

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # S3バックエンド（State保存先）
  backend "s3" {
    bucket       = "myapp-terraform-state-dev"  # 事前に作成が必要
    key          = "dev/terraform.tfstate"
    region       = "ap-northeast-1"
    encrypt      = true         # 暗号化推奨
    use_lockfile = true         # Terraform v1.10+ の新機能（DynamoDB不要）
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
    }
  }
}

# --------------------------------------------------
# Local Values
# --------------------------------------------------
# 複数箇所で使う値を定義

locals {
  common_tags = merge(
    var.common_tags,
    {
      Environment = var.env_name
      Project     = var.project_name
    }
  )
}

# --------------------------------------------------
# Secrets Module
# --------------------------------------------------
# AWS Secrets Manager でシークレットを管理

module "secrets" {
  source = "../../modules/secrets"

  project_name = var.project_name
  env_name     = var.env_name
  secrets      = var.secret_definitions

  common_tags = local.common_tags
}

# --------------------------------------------------
# Networking Module
# --------------------------------------------------
# VPC、サブネット、NAT Gateway等を作成

module "networking" {
  source = "../../modules/networking"

  project_name         = var.project_name
  env_name             = var.env_name
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  nat_gateway_count    = var.nat_gateway_count

  common_tags = local.common_tags
}

# --------------------------------------------------
# ECR Module
# --------------------------------------------------
# Dockerイメージを保存するレジストリを作成

module "ecr" {
  source = "../../modules/ecr"

  project_name              = var.project_name
  env_name                  = var.env_name
  repositories              = var.ecr_repositories
  image_retention_count     = var.image_retention_count
  enable_scan_on_push       = var.enable_scan_on_push
  enable_image_tag_immutability = var.enable_image_tag_immutability

  common_tags = local.common_tags
}

# --------------------------------------------------
# IAM Module
# --------------------------------------------------
# GitHub Actions、ECS用のIAMロールを作成

module "iam" {
  source = "../../modules/iam"

  project_name       = var.project_name
  env_name           = var.env_name
  aws_account_id     = var.aws_account_id
  aws_region         = var.aws_region

  # GitHub OIDC設定
  enable_github_oidc  = var.enable_github_oidc
  github_org          = var.github_org
  github_repositories = var.github_repositories
  github_branches     = var.github_branches

  # ECS設定
  ecr_repository_arns = values(module.ecr.repository_arns)
  secrets_arns        = module.secrets.secret_arns_list  # Secretsモジュールから自動取得
  enable_ecs_exec     = var.enable_ecs_exec

  # Cloudflare R2設定
  enable_r2_access = var.enable_r2_access
  r2_bucket_names  = var.r2_bucket_names

  # CloudWatch Logs
  log_retention_days = var.log_retention_days

  # 追加ポリシー
  additional_task_policy_statements = var.additional_task_policy_statements

  common_tags = local.common_tags
}

# --------------------------------------------------
# ALB Module
# --------------------------------------------------
# Application Load Balancerを作成

module "alb" {
  source = "../../modules/alb"

  project_name          = var.project_name
  env_name              = var.env_name
  vpc_id                = module.networking.vpc_id
  public_subnet_ids     = module.networking.public_subnet_ids
  vpc_cidr              = module.networking.vpc_cidr

  # SSL設定
  domain_name           = var.domain_name
  create_route53_record = var.create_route53_record
  route53_zone_id       = var.route53_zone_id
  certificate_arn       = var.certificate_arn

  # ターゲット設定
  target_port           = var.container_port
  target_protocol       = "HTTP"
  target_type           = "ip"

  # ヘルスチェック設定
  health_check_path                = var.health_check_path
  health_check_interval            = var.health_check_interval
  health_check_timeout             = var.health_check_timeout
  health_check_healthy_threshold   = var.health_check_healthy_threshold
  health_check_unhealthy_threshold = var.health_check_unhealthy_threshold
  health_check_matcher             = var.health_check_matcher

  # その他設定
  idle_timeout               = var.alb_idle_timeout
  deregistration_delay       = var.deregistration_delay
  enable_deletion_protection = var.enable_alb_deletion_protection
  enable_access_logs         = var.enable_alb_access_logs
  access_logs_bucket         = var.alb_access_logs_bucket

  common_tags = local.common_tags
}

# --------------------------------------------------
# ECS Module
# --------------------------------------------------
# ECS Fargateクラスター、サービス、タスク定義を作成

module "ecs" {
  source = "../../modules/ecs"

  project_name = var.project_name
  env_name     = var.env_name
  aws_region   = var.aws_region

  # ネットワーク設定（他モジュールから取得）
  vpc_id                   = module.networking.vpc_id
  private_subnet_ids       = module.networking.private_subnet_ids
  alb_security_group_id    = module.alb.alb_security_group_id
  target_group_arn         = module.alb.target_group_arn

  # コンテナ設定
  container_image = var.container_image
  container_name  = var.container_name
  container_port  = var.container_port

  # タスク定義
  task_cpu    = var.task_cpu
  task_memory = var.task_memory

  # サービス設定
  desired_count       = var.desired_count
  enable_execute_command = var.enable_ecs_exec

  # デプロイ設定
  deployment_minimum_healthy_percent = var.deployment_minimum_healthy_percent
  deployment_maximum_percent         = var.deployment_maximum_percent

  # オートスケーリング
  enable_autoscaling        = var.enable_autoscaling
  autoscaling_min_capacity  = var.autoscaling_min_capacity
  autoscaling_max_capacity  = var.autoscaling_max_capacity
  autoscaling_cpu_threshold = var.autoscaling_cpu_threshold

  # 環境変数
  environment_variables = var.environment_variables
  secrets              = var.secrets

  # IAMロール（IAMモジュールから取得）
  task_execution_role_arn = module.iam.ecs_task_execution_role_arn
  task_role_arn           = module.iam.ecs_task_role_arn

  # CloudWatch Logs（IAMモジュールから取得）
  log_group_name   = module.iam.cloudwatch_log_group_name
  log_stream_prefix = "ecs"

  # ヘルスチェック
  health_check_grace_period = var.health_check_grace_period

  common_tags = local.common_tags

  # 依存関係を明示（ALBが先に作成される必要がある）
  depends_on = [
    module.alb
  ]
}
