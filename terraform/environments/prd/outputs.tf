# ========================================
# Production Environment - Outputs
# ========================================
# 本番環境デプロイ後に確認する情報

# --------------------------------------------------
# ネットワーク情報
# --------------------------------------------------

output "vpc_id" {
  description = "VPC ID"
  value       = module.networking.vpc_id
}

output "nat_gateway_ips" {
  description = "NAT GatewayのパブリックIP（ホワイトリスト登録用）"
  value       = module.networking.nat_gateway_public_ips
}

# --------------------------------------------------
# ECR情報
# --------------------------------------------------

output "ecr_repository_urls" {
  description = "ECRリポジトリのURL"
  value       = module.ecr.repository_urls
}

# --------------------------------------------------
# IAM情報
# --------------------------------------------------

output "github_actions_role_arn" {
  description = "GitHub Actions用のIAMロールARN"
  value       = module.iam.github_actions_role_arn
}

# --------------------------------------------------
# ALB情報
# --------------------------------------------------

output "alb_dns_name" {
  description = "ALBのDNS名"
  value       = module.alb.alb_dns_name
}

output "alb_url_https" {
  description = "本番アクセスURL（HTTPS）"
  value       = module.alb.alb_url_https
}

output "certificate_arn" {
  description = "SSL証明書ARN"
  value       = module.alb.certificate_arn
}

# --------------------------------------------------
# ECS情報
# --------------------------------------------------

output "cluster_name" {
  description = "ECSクラスター名"
  value       = module.ecs.cluster_name
}

output "service_name" {
  description = "ECSサービス名"
  value       = module.ecs.service_name
}

# --------------------------------------------------
# 本番環境デプロイ完了
# --------------------------------------------------

output "deployment_summary" {
  description = "本番環境デプロイ完了"
  value       = <<-EOT
    
    ========================================
    🎉 本番環境デプロイ完了！
    ========================================
    
    【アクセスURL】
    ${module.alb.alb_url_https}
    
    【ヘルスチェック】
    curl ${module.alb.alb_url_https}/health
    
    【監視ダッシュボード】
    CloudWatch Container Insights:
    https://console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#container-insights:infrastructure/map/${module.ecs.cluster_name}
    
    【アラート設定】
    - CPU使用率 > 80%
    - メモリ使用率 > 80%
    - タスク数 < desired_count
    - ALB 5xx エラー率 > 1%
    
    【バックアップ】
    - CloudWatch Logs: ${var.log_retention_days}日保持
    - ECRイメージ: ${var.image_retention_count}個保持
    
    【セキュリティ】
    - ECS Exec: ${var.enable_ecs_exec ? "有効（注意）" : "無効"}
    - ALB削除保護: ${var.enable_alb_deletion_protection ? "有効" : "無効（推奨:有効）"}
    - イメージスキャン: ${var.enable_scan_on_push ? "有効" : "無効（推奨:有効）"}
    
    ========================================
  EOT
}

# --------------------------------------------------
# CI/CD用の設定
# --------------------------------------------------

output "cicd_secrets" {
  description = "GitHub Secretsに登録する値（本番用）"
  value = {
    AWS_ROLE_ARN   = module.iam.github_actions_role_arn
    AWS_REGION     = var.aws_region
    ECR_REGISTRY   = split("/", values(module.ecr.repository_urls)[0])[0]
    ECS_CLUSTER    = module.ecs.cluster_name
    ECS_SERVICE    = module.ecs.service_name
    CONTAINER_NAME = var.container_name
  }
  sensitive = false
}

# --------------------------------------------------
# 運用チェックリスト
# --------------------------------------------------

output "production_checklist" {
  description = "本番環境運用チェックリスト"
  value       = <<-EOT
    
    ========================================
    📋 本番環境チェックリスト
    ========================================
    
    【デプロイ前】
    □ ステージング環境でテスト済み
    □ データベースマイグレーション実行済み
    □ Secrets Manager に本番用の値を設定済み
    □ DNS設定済み（${var.domain_name}）
    □ SSL証明書検証完了
    
    【監視設定】
    □ CloudWatch アラーム設定済み
    □ SNS通知先設定済み（メール/Slack）
    □ Container Insights 有効確認
    □ ALBアクセスログ確認
    
    【セキュリティ】
    □ IAMロール最小権限確認
    □ セキュリティグループ確認
    □ Secrets Manager アクセス制限確認
    □ ECRイメージスキャン結果確認
    
    【バックアップ】
    □ RDSスナップショット設定（該当する場合）
    □ S3バージョニング有効確認
    □ CloudWatch Logs保持期間確認（${var.log_retention_days}日）
    
    【ドキュメント】
    □ 運用手順書作成済み
    □ 障害対応フローチャート作成済み
    □ ロールバック手順確認済み
    
    ========================================
  EOT
}

# --------------------------------------------------
# コスト見積もり（本番環境）
# --------------------------------------------------

output "monthly_cost_estimate" {
  description = "月額コスト概算（本番環境）"
  value       = <<-EOT
    
    ========================================
    💰 月額コスト概算（本番環境）
    ========================================
    
    【コンピューティング】
    ECS Fargate (${var.task_cpu} CPU, ${var.task_memory}MB):
      通常時: ${var.desired_count}タスク × $${var.task_cpu == 512 ? "18" : "36"} = $${var.desired_count * (var.task_cpu == 512 ? 18 : 36)}/月
      ピーク時: ${var.autoscaling_max_capacity}タスク × 20% = 追加 $${(var.autoscaling_max_capacity - var.desired_count) * (var.task_cpu == 512 ? 18 : 36) * 0.2}
    
    【ネットワーク】
    NAT Gateway × ${var.nat_gateway_count}: $${var.nat_gateway_count * 32}/月
    ALB: $22/月
    データ転送: $10〜50/月（トラフィック次第）
    
    【ストレージ】
    ECR (${var.image_retention_count}イメージ): $2/月
    CloudWatch Logs (${var.log_retention_days}日保持): $10〜30/月
    ${var.enable_alb_access_logs ? "ALBアクセスログ: $5〜10/月" : ""}
    
    【セキュリティ】
    ${var.enable_scan_on_push ? "ECRスキャン: $5〜10/月" : ""}
    
    【合計概算】
    約 $${var.desired_count * (var.task_cpu == 512 ? 18 : 36) + var.nat_gateway_count * 32 + 22 + 20 + 2 + 20}〜$${var.desired_count * (var.task_cpu == 512 ? 18 : 36) + (var.autoscaling_max_capacity - var.desired_count) * (var.task_cpu == 512 ? 18 : 36) * 0.2 + var.nat_gateway_count * 32 + 22 + 50 + 2 + 30 + 10 + 10}/月
    
    ※ 実際の使用量により変動します
    ※ オートスケーリング発動時は追加コスト
    ========================================
  EOT
}
