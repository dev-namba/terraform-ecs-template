# ========================================
# Development Environment - Variables
# ========================================
# terraform.tfvars で実際の値を設定

# --------------------------------------------------
# 基本情報
# --------------------------------------------------

variable "project_name" {
  description = "プロジェクト名"
  type        = string
}

variable "env_name" {
  description = "環境名"
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "AWSリージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "aws_account_id" {
  description = "AWSアカウントID"
  type        = string
}

# --------------------------------------------------
# ネットワーク設定
# --------------------------------------------------

variable "vpc_cidr" {
  description = "VPCのCIDRブロック"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "使用するアベイラビリティゾーン"
  type        = list(string)
  default     = ["ap-northeast-1a", "ap-northeast-1c"]
}

variable "public_subnet_cidrs" {
  description = "パブリックサブネットのCIDRブロック"
  type        = list(string)
  default     = ["10.0.0.0/24", "10.0.1.0/24"]
}

variable "private_subnet_cidrs" {
  description = "プライベートサブネットのCIDRブロック"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
}

variable "nat_gateway_count" {
  description = "NAT Gatewayの数"
  type        = number
  default     = 1
}

# --------------------------------------------------
# Secrets Manager設定
# --------------------------------------------------

variable "secret_definitions" {
  description = "作成するシークレットの定義"
  type = list(object({
    name        = string
    description = string
  }))
  default = []
}

# --------------------------------------------------
# ECR設定
# --------------------------------------------------

variable "ecr_repositories" {
  description = "ECRリポジトリのリスト"
  type = list(object({
    name        = string
    description = string
  }))
  default = [
    {
      name        = "api"
      description = "APIサーバー用コンテナイメージ"
    }
  ]
}

variable "image_retention_count" {
  description = "保持するイメージ数"
  type        = number
  default     = 3
}

variable "enable_scan_on_push" {
  description = "プッシュ時の脆弱性スキャン"
  type        = bool
  default     = false
}

variable "enable_image_tag_immutability" {
  description = "イメージタグの不変性"
  type        = bool
  default     = false
}

# --------------------------------------------------
# IAM設定
# --------------------------------------------------

variable "enable_github_oidc" {
  description = "GitHub OIDC を有効にするか"
  type        = bool
  default     = true
}

variable "github_org" {
  description = "GitHub組織名またはユーザー名"
  type        = string
  default     = ""
}

variable "github_repositories" {
  description = "アクセスを許可するGitHubリポジトリ"
  type        = list(string)
  default     = []
}

variable "github_branches" {
  description = "アクセスを許可するブランチ"
  type        = list(string)
  default     = ["main", "develop"]
}

variable "secrets_arns" {
  description = "Secrets ManagerのARNリスト"
  type        = list(string)
  default     = []
}

variable "enable_ecs_exec" {
  description = "ECS Exec を有効にするか"
  type        = bool
  default     = true
}

variable "enable_r2_access" {
  description = "Cloudflare R2 アクセスを有効にするか"
  type        = bool
  default     = true
}

variable "r2_bucket_names" {
  description = "R2バケット名のリスト"
  type        = list(string)
  default     = []
}

variable "log_retention_days" {
  description = "CloudWatch Logsの保持期間"
  type        = number
  default     = 3
}

variable "additional_task_policy_statements" {
  description = "追加のIAMポリシー"
  type = list(object({
    effect    = string
    actions   = list(string)
    resources = list(string)
  }))
  default = []
}

# --------------------------------------------------
# ALB設定
# --------------------------------------------------

variable "domain_name" {
  description = "ドメイン名"
  type        = string
  default     = ""
}

variable "create_route53_record" {
  description = "Route53レコードを作成するか"
  type        = bool
  default     = false
}

variable "route53_zone_id" {
  description = "Route53ホストゾーンID"
  type        = string
  default     = ""
}

variable "certificate_arn" {
  description = "ACM証明書ARN"
  type        = string
  default     = ""
}

variable "health_check_path" {
  description = "ヘルスチェックパス"
  type        = string
  default     = "/health"
}

variable "health_check_interval" {
  description = "ヘルスチェック間隔（秒）"
  type        = number
  default     = 30
}

variable "health_check_timeout" {
  description = "ヘルスチェックタイムアウト（秒）"
  type        = number
  default     = 5
}

variable "health_check_healthy_threshold" {
  description = "正常判定の閾値"
  type        = number
  default     = 2
}

variable "health_check_unhealthy_threshold" {
  description = "異常判定の閾値"
  type        = number
  default     = 3
}

variable "health_check_matcher" {
  description = "正常と判定するHTTPステータスコード"
  type        = string
  default     = "200"
}

variable "alb_idle_timeout" {
  description = "ALBアイドルタイムアウト（秒）"
  type        = number
  default     = 60
}

variable "deregistration_delay" {
  description = "登録解除の遅延時間（秒）"
  type        = number
  default     = 30
}

variable "enable_alb_deletion_protection" {
  description = "ALB削除保護"
  type        = bool
  default     = false
}

variable "enable_alb_access_logs" {
  description = "ALBアクセスログ"
  type        = bool
  default     = false
}

variable "alb_access_logs_bucket" {
  description = "ALBアクセスログ保存先バケット"
  type        = string
  default     = ""
}

# --------------------------------------------------
# ECS設定
# --------------------------------------------------

variable "container_image" {
  description = "コンテナイメージURI"
  type        = string
}

variable "container_name" {
  description = "コンテナ名"
  type        = string
  default     = "app"
}

variable "container_port" {
  description = "コンテナポート"
  type        = number
  default     = 3000
}

variable "task_cpu" {
  description = "タスクCPU"
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "タスクメモリ（MB）"
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "起動するタスク数"
  type        = number
  default     = 1
}

variable "deployment_minimum_healthy_percent" {
  description = "デプロイ中の最小ヘルシー率"
  type        = number
  default     = 100
}

variable "deployment_maximum_percent" {
  description = "デプロイ中の最大タスク率"
  type        = number
  default     = 200
}

variable "enable_autoscaling" {
  description = "オートスケーリングを有効にするか"
  type        = bool
  default     = false
}

variable "autoscaling_min_capacity" {
  description = "最小タスク数"
  type        = number
  default     = 1
}

variable "autoscaling_max_capacity" {
  description = "最大タスク数"
  type        = number
  default     = 4
}

variable "autoscaling_cpu_threshold" {
  description = "スケールアウトするCPU閾値"
  type        = number
  default     = 70
}

variable "environment_variables" {
  description = "環境変数"
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Secrets Manager環境変数"
  type = list(object({
    name      = string
    valueFrom = string
  }))
  default = []
}

variable "health_check_grace_period" {
  description = "ヘルスチェック猶予期間（秒）"
  type        = number
  default     = 60
}

# --------------------------------------------------
# 共通タグ
# --------------------------------------------------

variable "common_tags" {
  description = "共通タグ"
  type        = map(string)
  default     = {}
}
