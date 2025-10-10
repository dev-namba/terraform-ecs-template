# ========================================
# ECS Module - Variables
# ========================================
# ECS Fargate の設定

# --------------------------------------------------
# 基本情報
# --------------------------------------------------

variable "project_name" {
  description = "プロジェクト名"
  type        = string
}

variable "env_name" {
  description = "環境名（stg/prd/dev等）"
  type        = string
}

variable "aws_region" {
  description = "AWSリージョン"
  type        = string
  default     = "ap-northeast-1"
}

# --------------------------------------------------
# ネットワーク設定
# --------------------------------------------------

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnet_ids" {
  description = "ECSタスクを配置するプライベートサブネットのIDリスト"
  type        = list(string)
}

variable "alb_security_group_id" {
  description = "ALBのセキュリティグループID"
  type        = string
}

variable "target_group_arn" {
  description = "ALBターゲットグループのARN"
  type        = string
}

# --------------------------------------------------
# コンテナイメージ
# --------------------------------------------------

variable "container_image" {
  description = "コンテナイメージのURI"
  type        = string
  # 例: "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com/myapp-api-dev:latest"
}

variable "container_name" {
  description = "コンテナ名"
  type        = string
  default     = "app"
}

variable "container_port" {
  description = "コンテナが待ち受けるポート番号"
  type        = number
  default     = 3000
}

# --------------------------------------------------
# タスク定義（CPU・メモリ）
# --------------------------------------------------

variable "task_cpu" {
  description = "タスクのCPUユニット（256, 512, 1024, 2048, 4096）"
  type        = number
  default     = 256
  
  validation {
    condition     = contains([256, 512, 1024, 2048, 4096], var.task_cpu)
    error_message = "task_cpuは 256, 512, 1024, 2048, 4096 のいずれかを指定してください"
  }
  
  # 料金（東京リージョン・Linux・1時間あたり）
  # 256  (0.25vCPU): $0.0124
  # 512  (0.5vCPU):  $0.0248
  # 1024 (1.0vCPU):  $0.0495
  # 2048 (2.0vCPU):  $0.0991
  # 4096 (4.0vCPU):  $0.1982
}

variable "task_memory" {
  description = "タスクのメモリ（MB）"
  type        = number
  default     = 512
  
  validation {
    condition     = var.task_memory >= 512 && var.task_memory <= 30720
    error_message = "task_memoryは512〜30720MBの範囲で指定してください"
  }
  
  # CPU と メモリの組み合わせ制約:
  # CPU 256:  メモリ 512, 1024, 2048
  # CPU 512:  メモリ 1024〜4096 (1GB単位)
  # CPU 1024: メモリ 2048〜8192 (1GB単位)
  # CPU 2048: メモリ 4096〜16384 (1GB単位)
  # CPU 4096: メモリ 8192〜30720 (1GB単位)
}

# --------------------------------------------------
# サービス設定
# --------------------------------------------------

variable "desired_count" {
  description = "起動するタスク数"
  type        = number
  default     = 1
  
  validation {
    condition     = var.desired_count >= 0 && var.desired_count <= 100
    error_message = "desired_countは0〜100の範囲で指定してください"
  }
  
  # 推奨:
  # - 開発環境: 1
  # - ステージング: 1〜2
  # - 本番環境: 2以上（高可用性）
}

variable "enable_execute_command" {
  description = "ECS Execを有効にするか（デバッグ用）"
  type        = bool
  default     = false
  
  # true: コンテナに直接ログインできる
  # aws ecs execute-command でアクセス可能
}

# --------------------------------------------------
# デプロイ設定
# --------------------------------------------------

variable "deployment_minimum_healthy_percent" {
  description = "デプロイ中に維持する最小タスク数の割合"
  type        = number
  default     = 100
  
  validation {
    condition     = var.deployment_minimum_healthy_percent >= 0 && var.deployment_minimum_healthy_percent <= 200
    error_message = "0〜200の範囲で指定してください"
  }
  
  # 100: デプロイ中も全タスク維持（ダウンタイムなし）
  # 50:  半分のタスクは停止可能（コスト削減）
}

variable "deployment_maximum_percent" {
  description = "デプロイ中に起動できる最大タスク数の割合"
  type        = number
  default     = 200
  
  validation {
    condition     = var.deployment_maximum_percent >= 100 && var.deployment_maximum_percent <= 200
    error_message = "100〜200の範囲で指定してください"
  }
  
  # 200: 新旧タスクを同時に動かせる（ローリングアップデート）
  # 100: 古いタスクを停止してから新しいタスク起動
}

# --------------------------------------------------
# オートスケーリング
# --------------------------------------------------

variable "enable_autoscaling" {
  description = "オートスケーリングを有効にするか"
  type        = bool
  default     = false
  
  # true: CPU使用率に応じて自動でタスク数を増減
  # 本番環境では推奨
}

variable "autoscaling_min_capacity" {
  description = "オートスケーリングの最小タスク数"
  type        = number
  default     = 1
}

variable "autoscaling_max_capacity" {
  description = "オートスケーリングの最大タスク数"
  type        = number
  default     = 4
  
  validation {
    condition     = var.autoscaling_max_capacity >= var.autoscaling_min_capacity
    error_message = "最大タスク数は最小タスク数以上である必要があります"
  }
}

variable "autoscaling_cpu_threshold" {
  description = "スケールアウトするCPU使用率の閾値（％）"
  type        = number
  default     = 70
  
  validation {
    condition     = var.autoscaling_cpu_threshold > 0 && var.autoscaling_cpu_threshold <= 100
    error_message = "1〜100の範囲で指定してください"
  }
  
  # 70: CPU使用率が70%を超えたらタスク追加
}

# --------------------------------------------------
# 環境変数
# --------------------------------------------------

variable "environment_variables" {
  description = "コンテナに渡す環境変数のマップ"
  type        = map(string)
  default     = {}
  
  # 例:
  # {
  #   "NODE_ENV" = "production"
  #   "API_URL"  = "https://api.example.com"
  # }
}

variable "secrets" {
  description = "Secrets Managerから取得する環境変数"
  type = list(object({
    name      = string  # 環境変数名
    valueFrom = string  # Secret ARN
  }))
  default = []
  
  # 例:
  # [
  #   {
  #     name      = "DATABASE_URL"
  #     valueFrom = "arn:aws:secretsmanager:ap-northeast-1:123:secret:db-url"
  #   }
  # ]
}

# --------------------------------------------------
# IAMロール
# --------------------------------------------------

variable "task_execution_role_arn" {
  description = "ECS Task Execution RoleのARN"
  type        = string
  # IAMモジュールから受け取る
}

variable "task_role_arn" {
  description = "ECS Task RoleのARN"
  type        = string
  # IAMモジュールから受け取る
}

# --------------------------------------------------
# CloudWatch Logs
# --------------------------------------------------

variable "log_group_name" {
  description = "CloudWatch Logsのロググループ名"
  type        = string
  # IAMモジュールから受け取る
}

variable "log_stream_prefix" {
  description = "ログストリームのプレフィックス"
  type        = string
  default     = "ecs"
}

# --------------------------------------------------
# ヘルスチェック
# --------------------------------------------------

variable "health_check_grace_period" {
  description = "ヘルスチェック開始までの猶予期間（秒）"
  type        = number
  default     = 60
  
  # アプリの起動に時間がかかる場合は増やす
  # 例: データベース接続、初期化処理等
}

# --------------------------------------------------
# タグ設定
# --------------------------------------------------

variable "common_tags" {
  description = "全リソースに付与する共通タグ"
  type        = map(string)
  default     = {}
}
