# ========================================
# ECR Module - Outputs
# ========================================
# ECSや他のモジュールで使うECR情報を出力

# --------------------------------------------------
# リポジトリURL（最も重要）
# --------------------------------------------------

output "repository_urls" {
  description = "ECRリポジトリのURLマップ（ECSタスク定義で使用）"
  value = {
    for repo_name, repo in aws_ecr_repository.main :
    repo_name => repo.repository_url
  }
  # 例: {
  #   "api"    = "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com/myapp-api-dev"
  #   "worker" = "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com/myapp-worker-dev"
  # }
}

output "repository_url_api" {
  description = "APIリポジトリのURL（単体で取得したい場合）"
  value       = try(aws_ecr_repository.main["api"].repository_url, "")
  # ECSモジュールで直接参照できるように
}

# --------------------------------------------------
# リポジトリARN
# --------------------------------------------------

output "repository_arns" {
  description = "ECRリポジトリのARNマップ（IAMポリシーで使用）"
  value = {
    for repo_name, repo in aws_ecr_repository.main :
    repo_name => repo.arn
  }
  # 例: {
  #   "api" = "arn:aws:ecr:ap-northeast-1:123456789012:repository/myapp-api-dev"
  # }
}

# --------------------------------------------------
# リポジトリ名
# --------------------------------------------------

output "repository_names" {
  description = "ECRリポジトリ名のマップ"
  value = {
    for repo_name, repo in aws_ecr_repository.main :
    repo_name => repo.name
  }
  # 例: {
  #   "api"    = "myapp-api-dev"
  #   "worker" = "myapp-worker-dev"
  # }
}

# --------------------------------------------------
# レジストリID（アカウントID）
# --------------------------------------------------

output "registry_id" {
  description = "ECRレジストリID（AWSアカウントID）"
  value       = try(values(aws_ecr_repository.main)[0].registry_id, "")
  # Docker loginコマンドで使用
}

# --------------------------------------------------
# レジストリURL（ベースURL）
# --------------------------------------------------

output "registry_url" {
  description = "ECRレジストリのベースURL"
  value       = try(replace(values(aws_ecr_repository.main)[0].repository_url, "/${values(aws_ecr_repository.main)[0].name}", ""), "")
  # 例: "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com"
  # Docker loginで使用
}

# --------------------------------------------------
# ログインコマンド（便利機能）
# --------------------------------------------------

output "docker_login_command" {
  description = "Docker login コマンド（CI/CDで使用）"
  value       = try("aws ecr get-login-password --region ${split(".", values(aws_ecr_repository.main)[0].repository_url)[3]} | docker login --username AWS --password-stdin ${replace(values(aws_ecr_repository.main)[0].repository_url, "/${values(aws_ecr_repository.main)[0].name}", "")}", "")
  # terraform apply 後にコピペで使える
}

# --------------------------------------------------
# リポジトリ設定サマリー
# --------------------------------------------------

output "repository_summary" {
  description = "ECRリポジトリの設定概要（確認用）"
  value = {
    repositories = {
      for repo_name, repo in aws_ecr_repository.main :
      repo_name => {
        name                  = repo.name
        url                   = repo.repository_url
        image_tag_mutability  = repo.image_tag_mutability
        scan_on_push          = repo.image_scanning_configuration[0].scan_on_push
      }
    }
    image_retention_count = var.image_retention_count
    total_repositories    = length(aws_ecr_repository.main)
  }
  # terraform apply 後に全設定を一覧表示
}

# --------------------------------------------------
# タグ付きURL生成用（ヘルパー）
# --------------------------------------------------

output "image_urls" {
  description = "タグ付きイメージURL生成用のテンプレート"
  value = {
    for repo_name, repo in aws_ecr_repository.main :
    repo_name => {
      latest = "${repo.repository_url}:latest"
      by_tag = "${repo.repository_url}:<TAG>"
      by_sha = "${repo.repository_url}@sha256:<SHA>"
    }
  }
  # 使用例:
  # image_urls["api"].latest
  # → "123...amazonaws.com/myapp-api-dev:latest"
}
