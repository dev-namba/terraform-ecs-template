# ========================================
# Secrets Module - Variables
# ========================================
# AWS Secrets Manager の設定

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
}

# --------------------------------------------------
# シークレット定義
# --------------------------------------------------

variable "secrets" {
  description = "作成するシークレットのリスト"
  type = list(object({
    name        = string  # シークレット名（例: database-url）
    description = string  # 説明
  }))
  default = []
  
  # 例:
  # secrets = [
  #   {
  #     name        = "database-url"
  #     description = "データベース接続URL"
  #   },
  #   {
  #     name        = "api-key"
  #     description = "外部APIキー"
  #   }
  # ]
}

# --------------------------------------------------
# 自動ローテーション設定
# --------------------------------------------------

variable "enable_rotation" {
  description = "自動ローテーションを有効にするか"
  type        = bool
  default     = false
  
  # 本番環境では true を推奨（追加コストあり）
}

variable "rotation_lambda_arn" {
  description = "ローテーション用Lambda関数のARN"
  type        = string
  default     = ""
  
  # enable_rotation = true の場合に必要
}

variable "rotation_days" {
  description = "ローテーション間隔（日数）"
  type        = number
  default     = 30
}

# --------------------------------------------------
# タグ設定
# --------------------------------------------------

variable "common_tags" {
  description = "共通タグ"
  type        = map(string)
  default     = {}
}
