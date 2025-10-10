# ========================================
# IAM Module - Variables
# ========================================
# IAMロール・ポリシーの設定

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

variable "aws_account_id" {
  description = "AWSアカウントID"
  type        = string
}

variable "aws_region" {
  description = "AWSリージョン"
  type        = string
  default     = "ap-northeast-1"
}

# --------------------------------------------------
# GitHub Actions OIDC設定
# --------------------------------------------------

variable "enable_github_oidc" {
  description = "GitHub Actions用のOIDCプロバイダーを作成するか"
  type        = bool
  default     = true
  
  # OIDC = パスワード不要でGitHub ActionsがAWSにアクセスできる仕組み
  # セキュリティのため、本番環境では必須
}

variable "github_org" {
  description = "GitHubの組織名またはユーザー名"
  type        = string
  default     = ""
  
  # 例: "your-org" または "your-username"
}

variable "github_repositories" {
  description = "アクセスを許可するGitHubリポジトリのリスト"
  type        = list(string)
  default     = []
  
  # 例: ["your-org/backend", "your-org/infrastructure"]
  # このリポジトリからのみAWSへのデプロイを許可
}

variable "github_branches" {
  description = "アクセスを許可するブランチのリスト"
  type        = list(string)
  default     = ["main", "develop"]
  
  # セキュリティのため、特定ブランチからのみデプロイを許可
  # 例: ["main"] → mainブランチからのみ本番デプロイ可能
}

# --------------------------------------------------
# ECS Task Execution Role設定
# --------------------------------------------------

variable "ecr_repository_arns" {
  description = "ECSタスクがアクセスするECRリポジトリのARNリスト"
  type        = list(string)
  default     = []
  
  # ECRモジュールから受け取る
  # このARNのイメージのみpull可能（セキュリティ）
}

variable "secrets_arns" {
  description = "ECSタスクがアクセスするSecrets ManagerのARNリスト"
  type        = list(string)
  default     = []
  
  # 環境変数として渡すシークレット
  # 例: データベースパスワード、APIキー等
}

variable "enable_ecs_exec" {
  description = "ECS Execを有効にするか（コンテナに直接ログイン）"
  type        = bool
  default     = false
  
  # true の場合: aws ecs execute-command でコンテナ内に入れる
  # デバッグに便利だが、セキュリティリスクあり
  # 推奨: 開発環境のみtrue、本番環境はfalse
}

# --------------------------------------------------
# Cloudflare R2アクセス設定
# --------------------------------------------------

variable "enable_r2_access" {
  description = "Cloudflare R2へのアクセス権限を付与するか"
  type        = bool
  default     = true
  
  # 画像アップロード等でR2を使う場合はtrue
}

variable "r2_bucket_names" {
  description = "アクセスを許可するR2バケット名のリスト"
  type        = list(string)
  default     = []
  
  # R2はS3互換APIなので、IAMポリシーで制御可能
}

# --------------------------------------------------
# CloudWatch Logs設定
# --------------------------------------------------

variable "log_retention_days" {
  description = "CloudWatch Logsの保持期間（日数）"
  type        = number
  default     = 7
  
  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653], var.log_retention_days)
    error_message = "保持期間は1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653のいずれかを指定してください"
  }
  
  # コストと運用のバランス:
  # - 開発: 3〜7日（コスト重視）
  # - ステージング: 14〜30日
  # - 本番: 30〜90日（コンプライアンス要件次第）
}

# --------------------------------------------------
# 追加のIAMポリシー
# --------------------------------------------------

variable "additional_task_policy_arns" {
  description = "ECSタスクに追加で付与するIAMポリシーのARNリスト"
  type        = list(string)
  default     = []
  
  # 例: SES送信権限、SNS通知権限等
  # カスタムポリシーを別途作成して追加する場合に使用
}

variable "additional_task_policy_statements" {
  description = "ECSタスクに追加するIAMポリシーステートメント"
  type = list(object({
    effect    = string
    actions   = list(string)
    resources = list(string)
  }))
  default = []
  
  # 例:
  # [
  #   {
  #     effect    = "Allow"
  #     actions   = ["ses:SendEmail"]
  #     resources = ["*"]
  #   }
  # ]
}

# --------------------------------------------------
# タグ設定
# --------------------------------------------------

variable "common_tags" {
  description = "全リソースに付与する共通タグ"
  type        = map(string)
  default     = {}
}
