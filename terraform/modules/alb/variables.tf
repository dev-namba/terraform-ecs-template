# ========================================
# ALB Module - Variables
# ========================================
# Application Load Balancer の設定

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

# --------------------------------------------------
# ネットワーク設定（networkingモジュールから受け取る）
# --------------------------------------------------

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "public_subnet_ids" {
  description = "ALBを配置するパブリックサブネットのIDリスト（最低2つ必要）"
  type        = list(string)
  
  validation {
    condition     = length(var.public_subnet_ids) >= 2
    error_message = "ALBは高可用性のため、最低2つのサブネットが必要です"
  }
}

variable "vpc_cidr" {
  description = "VPCのCIDRブロック（セキュリティグループで使用）"
  type        = string
}

# --------------------------------------------------
# ドメイン・SSL設定
# --------------------------------------------------

variable "domain_name" {
  description = "ドメイン名（例: example.com）"
  type        = string
  default     = ""
  
  # 空の場合、SSL証明書は作成されず、HTTPのみ動作
}

variable "create_route53_record" {
  description = "Route53レコードを自動作成するか"
  type        = bool
  default     = false
  
  # true: Terraformでドメイン設定も管理
  # false: 手動でDNS設定（Cloudflare等を使う場合）
}

variable "route53_zone_id" {
  description = "Route53ホストゾーンID（create_route53_record=trueの場合に必要）"
  type        = string
  default     = ""
}

variable "certificate_arn" {
  description = "既存のACM証明書ARN（指定した場合は証明書を新規作成しない）"
  type        = string
  default     = ""
  
  # 既にACM証明書がある場合はこれを指定
}

# --------------------------------------------------
# ターゲット設定
# --------------------------------------------------

variable "target_port" {
  description = "ターゲット（ECSタスク）が待ち受けるポート番号"
  type        = number
  default     = 3000
  
  # ECSコンテナが3000番ポートでLISTENしている場合
}

variable "target_protocol" {
  description = "ターゲットへの通信プロトコル"
  type        = string
  default     = "HTTP"
  
  validation {
    condition     = contains(["HTTP", "HTTPS"], var.target_protocol)
    error_message = "target_protocolはHTTPまたはHTTPSを指定してください"
  }
}

variable "target_type" {
  description = "ターゲットのタイプ"
  type        = string
  default     = "ip"
  
  validation {
    condition     = contains(["ip", "instance", "lambda"], var.target_type)
    error_message = "target_typeはip、instance、lambdaのいずれかを指定してください"
  }
  
  # ECS Fargateの場合は "ip" を使用
}

# --------------------------------------------------
# ヘルスチェック設定
# --------------------------------------------------

variable "health_check_path" {
  description = "ヘルスチェックのパス"
  type        = string
  default     = "/health"
  
  # アプリケーションで /health エンドポイントを実装する必要あり
  # 例: Express.js
  # app.get('/health', (req, res) => res.json({ status: 'ok' }));
}

variable "health_check_interval" {
  description = "ヘルスチェックの間隔（秒）"
  type        = number
  default     = 30
  
  validation {
    condition     = var.health_check_interval >= 5 && var.health_check_interval <= 300
    error_message = "ヘルスチェック間隔は5〜300秒の範囲で指定してください"
  }
}

variable "health_check_timeout" {
  description = "ヘルスチェックのタイムアウト（秒）"
  type        = number
  default     = 5
  
  validation {
    condition     = var.health_check_timeout >= 2 && var.health_check_timeout <= 120
    error_message = "タイムアウトは2〜120秒の範囲で指定してください"
  }
}

variable "health_check_healthy_threshold" {
  description = "正常と判定するまでの連続成功回数"
  type        = number
  default     = 2
  
  validation {
    condition     = var.health_check_healthy_threshold >= 2 && var.health_check_healthy_threshold <= 10
    error_message = "正常閾値は2〜10の範囲で指定してください"
  }
}

variable "health_check_unhealthy_threshold" {
  description = "異常と判定するまでの連続失敗回数"
  type        = number
  default     = 3
  
  validation {
    condition     = var.health_check_unhealthy_threshold >= 2 && var.health_check_unhealthy_threshold <= 10
    error_message = "異常閾値は2〜10の範囲で指定してください"
  }
}

variable "health_check_matcher" {
  description = "正常と判定するHTTPステータスコード"
  type        = string
  default     = "200"
  
  # 例: "200" または "200-299" または "200,301"
}

# --------------------------------------------------
# タイムアウト設定
# --------------------------------------------------

variable "idle_timeout" {
  description = "アイドルタイムアウト（秒）"
  type        = number
  default     = 60
  
  validation {
    condition     = var.idle_timeout >= 1 && var.idle_timeout <= 4000
    error_message = "アイドルタイムアウトは1〜4000秒の範囲で指定してください"
  }
  
  # 長時間のリクエスト（ファイルアップロード等）がある場合は増やす
}

variable "deregistration_delay" {
  description = "ターゲット登録解除の遅延時間（秒）"
  type        = number
  default     = 30
  
  validation {
    condition     = var.deregistration_delay >= 0 && var.deregistration_delay <= 3600
    error_message = "登録解除遅延は0〜3600秒の範囲で指定してください"
  }
  
  # ECSタスク終了時、進行中のリクエストを完了させる猶予時間
  # デプロイ時の503エラーを防ぐ
}

# --------------------------------------------------
# アクセス制御
# --------------------------------------------------

variable "enable_deletion_protection" {
  description = "削除保護を有効にするか"
  type        = bool
  default     = false
  
  # 本番環境では true を推奨
  # true の場合、terraform destroy 前に手動で無効化が必要
}

variable "allowed_cidr_blocks" {
  description = "ALBへのアクセスを許可するCIDRブロックのリスト"
  type        = list(string)
  default     = ["0.0.0.0/0"]
  
  # デフォルトは全て許可
  # セキュリティ要件に応じて制限可能
  # 例: ["1.2.3.4/32", "10.0.0.0/8"]
}

# --------------------------------------------------
# アクセスログ
# --------------------------------------------------

variable "enable_access_logs" {
  description = "アクセスログをS3に保存するか"
  type        = bool
  default     = false
  
  # true の場合、s3_bucket_name が必要
  # 月額コスト: $0.008/GB程度
}

variable "access_logs_bucket" {
  description = "アクセスログ保存先のS3バケット名"
  type        = string
  default     = ""
  
  # enable_access_logs = true の場合に指定
}

variable "access_logs_prefix" {
  description = "アクセスログのS3プレフィックス"
  type        = string
  default     = "alb-logs"
}

# --------------------------------------------------
# タグ設定
# --------------------------------------------------

variable "common_tags" {
  description = "全リソースに付与する共通タグ"
  type        = map(string)
  default     = {}
}
