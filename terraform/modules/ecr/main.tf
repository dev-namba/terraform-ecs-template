# ========================================
# ECR Module - Main
# ========================================
# Dockerイメージを保存するレジストリを作成

# --------------------------------------------------
# ECR Repository
# --------------------------------------------------
# コンテナイメージを保存する場所
# 各アプリケーション（api, worker等）ごとに1つ作成

resource "aws_ecr_repository" "main" {
  # repositoriesの数だけループ
  for_each = { for repo in var.repositories : repo.name => repo }

  name                 = "${var.project_name}-${each.value.name}-${var.env_name}"
  image_tag_mutability = var.enable_image_tag_immutability ? "IMMUTABLE" : "MUTABLE"

  # 脆弱性スキャン設定
  image_scanning_configuration {
    scan_on_push = var.enable_scan_on_push
  }

  # 暗号化設定（デフォルトのAES256を使用）
  encryption_configuration {
    encryption_type = "AES256"
    # KMSを使う場合: encryption_type = "KMS" + kms_key の指定
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.project_name}-${each.value.name}-${var.env_name}"
      Description = each.value.description
      Repository  = each.value.name
    }
  )
}

# --------------------------------------------------
# Lifecycle Policy
# --------------------------------------------------
# 古いイメージを自動削除するルール
# ストレージコストを削減

resource "aws_ecr_lifecycle_policy" "main" {
  for_each = aws_ecr_repository.main

  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last ${var.image_retention_count} images"
        selection = {
          tagStatus     = "any"  # タグの有無を問わず
          countType     = "imageCountMoreThan"
          countNumber   = var.image_retention_count
        }
        action = {
          type = "expire"  # 削除する
        }
      }
    ]
  })
}

# --------------------------------------------------
# Repository Policy (クロスアカウントアクセス)
# --------------------------------------------------
# 他のAWSアカウントからのアクセスを許可する場合に使用
# デフォルトは無効（allowed_principals が空の場合）

resource "aws_ecr_repository_policy" "main" {
  for_each = length(var.allowed_principals) > 0 ? aws_ecr_repository.main : {}

  repository = each.value.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowPull"
        Effect = "Allow"
        Principal = {
          AWS = var.allowed_principals
        }
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability"
        ]
      }
    ]
  })
}

# --------------------------------------------------
# Replication Configuration (オプション)
# --------------------------------------------------
# 他リージョンへのレプリケーション設定
# DR（災害対策）やグローバル展開に使用
# コメントアウトしておき、必要に応じて有効化

# resource "aws_ecr_replication_configuration" "main" {
#   replication_configuration {
#     rule {
#       destination {
#         region      = "us-west-2"  # レプリケーション先
#         registry_id = var.aws_account_id
#       }
#     }
#   }
# }

# --------------------------------------------------
# Pull Through Cache (オプション)
# --------------------------------------------------
# DockerHub等のパブリックレジストリをキャッシュ
# プル回数制限対策・高速化に有効
# 2024年以降の新機能

# resource "aws_ecr_pull_through_cache_rule" "dockerhub" {
#   ecr_repository_prefix = "dockerhub"
#   upstream_registry_url = "registry-1.docker.io"
# }
