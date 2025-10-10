# ========================================
# Secrets Module - Outputs
# ========================================

# --------------------------------------------------
# シークレットARN
# --------------------------------------------------

output "secret_arns" {
  description = "シークレットのARNマップ"
  value = {
    for name, secret in aws_secretsmanager_secret.main :
    name => secret.arn
  }
  # 例: {
  #   "database-url" = "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-database-url-dev-AbCdEf"
  #   "api-key"      = "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-api-key-dev-XyZ123"
  # }
}

output "secret_arns_list" {
  description = "シークレットARNのリスト（IAMポリシー用）"
  value       = values(aws_secretsmanager_secret.main)[*].arn
  # 例: [
  #   "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-database-url-dev-AbCdEf",
  #   "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-api-key-dev-XyZ123"
  # ]
}

output "secret_names" {
  description = "シークレット名のマップ"
  value = {
    for name, secret in aws_secretsmanager_secret.main :
    name => secret.name
  }
}

# --------------------------------------------------
# ECS用の環境変数設定
# --------------------------------------------------

output "ecs_secrets" {
  description = "ECSタスク定義用のsecrets設定"
  value = [
    for name, secret in aws_secretsmanager_secret.main : {
      name      = upper(replace(name, "-", "_"))  # database-url → DATABASE_URL
      valueFrom = secret.arn
    }
  ]
  # 例: [
  #   {
  #     name      = "DATABASE_URL"
  #     valueFrom = "arn:aws:secretsmanager:..."
  #   },
  #   {
  #     name      = "API_KEY"
  #     valueFrom = "arn:aws:secretsmanager:..."
  #   }
  # ]
}

# --------------------------------------------------
# 設定手順
# --------------------------------------------------

output "setup_instructions" {
  description = "シークレットの値を設定する手順"
  value = <<-EOT
    
    ========================================
    シークレットの値を設定してください
    ========================================
    
    以下のコマンドで各シークレットに実際の値を設定：
    
    ${join("\n    ", [
      for name, secret in aws_secretsmanager_secret.main :
      "# ${secret.description}\n    aws secretsmanager put-secret-value \\\n      --secret-id ${secret.name} \\\n      --secret-string \"your-${name}-value\""
    ])}
    
    ========================================
  EOT
}
