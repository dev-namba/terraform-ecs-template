# ========================================
# ECR Module - Variables
# ========================================
# コンテナイメージを保存するレジストリの設定

# --------------------------------------------------
# 基本情報
# --------------------------------------------------

variable "project_name" {
  description = "プロジェクト名（リポジトリ名のプレフィックスに使用）"
  type        = string
}

variable "env_name" {
  description = "環境名（stg/prd/dev等）"
  type        = string
}

# --------------------------------------------------
# リポジトリ設定
# --------------------------------------------------

variable "repositories" {
  description = "作成するECRリポジトリのリスト"
  type = list(object({
    name        = string  # リポジトリ名（例: api, worker, batch）
    description = string  # 説明
  }))
  
  default = [
    {
      name        = "api"
      description = "APIサーバー用コンテナイメージ"
    }
  ]
  
  # 使用例：
  # repositories = [
  #   {
  #     name        = "api"
  #     description = "メインAPIサーバー"
  #   },
  #   {
  #     name        = "worker"
  #     description = "バックグラウンドジョブ処理"
  #   },
  #   {
  #     name        = "batch"
  #     description = "バッチ処理用"
  #   }
  # ]
}

# --------------------------------------------------
# イメージ保持設定
# --------------------------------------------------

variable "image_retention_count" {
  description = "保持するイメージの数（古いものから自動削除）"
  type        = number
  default     = 5
  
  validation {
    condition     = var.image_retention_count >= 1 && var.image_retention_count <= 100
    error_message = "イメージ保持数は1〜100の範囲で指定してください"
  }
  
  # 推奨値：
  # - 開発環境: 3個（ディスク容量節約）
  # - ステージング: 5個（ロールバック用）
  # - 本番環境: 10個（安全性重視）
}

# --------------------------------------------------
# セキュリティ設定
# --------------------------------------------------

variable "enable_scan_on_push" {
  description = "プッシュ時にイメージの脆弱性スキャンを実行するか"
  type        = bool
  default     = false
  
  # 注意：スキャンは有料（基本スキャン: $0.09/イメージ）
  # 本番環境では有効化を推奨
}

variable "enable_image_tag_immutability" {
  description = "イメージタグの上書きを禁止するか"
  type        = bool
  default     = false
  
  # true の場合：
  #   - 同じタグ名でpushできない（:latest を毎回上書きできない）
  #   - セキュリティは高いが運用が面倒
  # false の場合：
  #   - 同じタグ名で上書き可能（:latest を更新できる）
  #   - 運用しやすいが事故のリスクあり
  
  # 推奨：
  #   - 開発環境: false（柔軟性重視）
  #   - 本番環境: true（安全性重視、SHA256タグ運用）
}

# --------------------------------------------------
# アクセス制御
# --------------------------------------------------

variable "allowed_principals" {
  description = "ECRへのアクセスを許可するAWSアカウント/ロールのARNリスト"
  type        = list(string)
  default     = []
  
  # 例：他のAWSアカウントにpull権限を与える
  # allowed_principals = [
  #   "arn:aws:iam::123456789012:root",  # 別アカウント
  #   "arn:aws:iam::123456789012:role/ECSTaskRole"  # 特定ロール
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
