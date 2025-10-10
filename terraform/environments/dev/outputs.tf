# ========================================
# Development Environment - Outputs
# ========================================
# デプロイ後に確認する情報を出力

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

output "docker_login_command" {
  description = "Docker login コマンド"
  value       = module.ecr.docker_login_command
}

# --------------------------------------------------
# IAM情報
# --------------------------------------------------

output "github_actions_role_arn" {
  description = "GitHub Actions用のIAMロールARN（GitHub Secretsに登録）"
  value       = module.iam.github_actions_role_arn
}

output "ecs_task_execution_role_arn" {
  description = "ECS Task Execution Role ARN"
  value       = module.iam.ecs_task_execution_role_arn
}

output "ecs_task_role_arn" {
  description = "ECS Task Role ARN"
  value       = module.iam.ecs_task_role_arn
}

# --------------------------------------------------
# ALB情報
# --------------------------------------------------

output "alb_dns_name" {
  description = "ALBのDNS名（アクセスURL）"
  value       = module.alb.alb_dns_name
}

output "alb_url" {
  description = "ALBのアクセスURL（HTTP）"
  value       = module.alb.alb_url
}

output "target_group_arn" {
  description = "ターゲットグループARN"
  value       = module.alb.target_group_arn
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

output "task_definition_family" {
  description = "タスク定義のファミリー名"
  value       = module.ecs.task_definition_family
}

output "task_definition_revision" {
  description = "タスク定義のリビジョン番号"
  value       = module.ecs.task_definition_revision
}

# --------------------------------------------------
# デプロイ後の確認手順
# --------------------------------------------------

output "deployment_summary" {
  description = "デプロイ完了後の確認手順"
  value       = <<-EOT
    
    ========================================
    🎉 開発環境デプロイ完了！
    ========================================
    
    【1. アクセスURL】
    ${module.alb.alb_url}
    
    【2. ヘルスチェック確認】
    curl ${module.alb.alb_url}/health
    
    【3. GitHub Actions設定】
    GitHubリポジトリの Settings > Secrets に以下を追加:
    
    AWS_ROLE_ARN: ${module.iam.github_actions_role_arn}
    AWS_REGION: ${var.aws_region}
    ECR_REGISTRY: ${split("/", values(module.ecr.repository_urls)[0])[0]}
    
    【4. Docker操作】
    # ECRにログイン
    ${module.ecr.docker_login_command}
    
    # イメージをビルド＆プッシュ
    docker build -t myapp:latest .
    docker tag myapp:latest ${values(module.ecr.repository_urls)[0]}:latest
    docker push ${values(module.ecr.repository_urls)[0]}:latest
    
    【5. ECS操作】
    # タスク一覧
    aws ecs list-tasks --cluster ${module.ecs.cluster_name}
    
    # ログ表示
    aws logs tail ${module.iam.cloudwatch_log_group_name} --follow
    
    # ECS Exec（コンテナに入る）
    aws ecs execute-command \
      --cluster ${module.ecs.cluster_name} \
      --task <TASK_ID> \
      --container app \
      --interactive \
      --command "/bin/sh"
    
    【6. 監視】
    CloudWatch Container Insights:
    https://console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#container-insights:infrastructure/map/${module.ecs.cluster_name}
    
    ========================================
  EOT
}

# --------------------------------------------------
# CI/CD用の設定
# --------------------------------------------------

output "cicd_secrets" {
  description = "GitHub Secretsに登録する値"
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
# コスト見積もり
# --------------------------------------------------

output "monthly_cost_estimate" {
  description = "月額コスト概算（参考値）"
  value       = <<-EOT
    
    ========================================
    💰 月額コスト概算
    ========================================
    
    【コンピューティング】
    ECS Fargate (${var.task_cpu} CPU, ${var.task_memory}MB × ${var.desired_count}タスク):
      約 $${var.task_cpu == 256 ? "9" : var.task_cpu == 512 ? "18" : "36"}/月
    
    【ネットワーク】
    NAT Gateway × ${var.nat_gateway_count}: 約 $${var.nat_gateway_count * 32}/月
    ALB: 約 $22/月
    
    【ストレージ】
    ECR (${var.image_retention_count}イメージ): 約 $1/月
    CloudWatch Logs (${var.log_retention_days}日保持): 約 $3/月
    
    【合計概算】
    約 $${var.task_cpu == 256 ? 9 : 18 + var.nat_gateway_count * 32 + 22 + 1 + 3}/月
    
    ※ データ転送量、実際の使用時間により変動します
    ========================================
  EOT
}
