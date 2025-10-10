# ========================================
# Secrets Module - Main
# ========================================
# AWS Secrets Manager のシークレットを作成

# --------------------------------------------------
# Secrets Manager Secret
# --------------------------------------------------

resource "aws_secretsmanager_secret" "main" {
  for_each = { for secret in var.secrets : secret.name => secret }

  name        = "${var.project_name}-${each.value.name}-${var.env_name}"
  description = each.value.description

  # 削除保護（本番環境推奨）
  recovery_window_in_days = var.env_name == "prd" ? 30 : 0
  # prd: 30日間は復元可能
  # dev: 即座に削除（テスト用）

  tags = merge(
    var.common_tags,
    {
      Name   = "${var.project_name}-${each.value.name}-${var.env_name}"
      Secret = each.value.name
    }
  )
}

# --------------------------------------------------
# Secret Rotation（オプション）
# --------------------------------------------------

resource "aws_secretsmanager_secret_rotation" "main" {
  for_each = var.enable_rotation ? aws_secretsmanager_secret.main : {}

  secret_id           = each.value.id
  rotation_lambda_arn = var.rotation_lambda_arn

  rotation_rules {
    automatically_after_days = var.rotation_days
  }
}
