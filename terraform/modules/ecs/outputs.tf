# ========================================
# ECS Module - Outputs
# ========================================
# CI/CDや確認で使うECS情報を出力

# --------------------------------------------------
# クラスター情報
# --------------------------------------------------

output "cluster_id" {
  description = "ECSクラスターのID"
  value       = aws_ecs_cluster.main.id
}

output "cluster_name" {
  description = "ECSクラスター名（CI/CDで使用）"
  value       = aws_ecs_cluster.main.name
  # GitHub Actionsで使用:
  # aws ecs update-service --cluster $CLUSTER_NAME
}

output "cluster_arn" {
  description = "ECSクラスターのARN"
  value       = aws_ecs_cluster.main.arn
}

# --------------------------------------------------
# サービス情報
# --------------------------------------------------

output "service_id" {
  description = "ECSサービスのID"
  value       = aws_ecs_service.main.id
}

output "service_name" {
  description = "ECSサービス名（CI/CDで使用）"
  value       = aws_ecs_service.main.name
  # GitHub Actionsで使用:
  # aws ecs update-service --service $SERVICE_NAME
}

output "service_arn" {
  description = "ECSサービスのARN"
  value       = aws_ecs_service.main.arn
}

# --------------------------------------------------
# タスク定義情報
# --------------------------------------------------

output "task_definition_arn" {
  description = "タスク定義のARN（最新リビジョン）"
  value       = aws_ecs_task_definition.main.arn
  # 例: arn:aws:ecs:ap-northeast-1:123:task-definition/myapp-task-dev:5
  # 末尾の :5 がリビジョン番号
}

output "task_definition_family" {
  description = "タスク定義のファミリー名"
  value       = aws_ecs_task_definition.main.family
  # 例: myapp-task-dev
}

output "task_definition_revision" {
  description = "タスク定義のリビジョン番号"
  value       = aws_ecs_task_definition.main.revision
  # デプロイごとに自動インクリメント
}

# --------------------------------------------------
# セキュリティグループ
# --------------------------------------------------

output "task_security_group_id" {
  description = "ECSタスクのセキュリティグループID"
  value       = aws_security_group.ecs_task.id
}

# --------------------------------------------------
# オートスケーリング情報
# --------------------------------------------------

output "autoscaling_enabled" {
  description = "オートスケーリングが有効かどうか"
  value       = var.enable_autoscaling
}

output "autoscaling_target_id" {
  description = "オートスケーリングターゲットのID"
  value       = var.enable_autoscaling ? aws_appautoscaling_target.ecs[0].id : null
}

# --------------------------------------------------
# 設定サマリー
# --------------------------------------------------

output "ecs_summary" {
  description = "ECS設定の概要（確認用）"
  value = {
    cluster_name     = aws_ecs_cluster.main.name
    service_name     = aws_ecs_service.main.name
    task_family      = aws_ecs_task_definition.main.family
    task_revision    = aws_ecs_task_definition.main.revision
    desired_count    = var.desired_count
    container_image  = var.container_image
    container_port   = var.container_port
    task_cpu         = var.task_cpu
    task_memory      = var.task_memory
    autoscaling      = var.enable_autoscaling
    ecs_exec_enabled = var.enable_execute_command
  }
}

# --------------------------------------------------
# デプロイ確認コマンド
# --------------------------------------------------

output "deployment_commands" {
  description = "デプロイ確認用のコマンド（コピペ用）"
  value       = <<-EOT
    
    ========================================
    ECS デプロイ完了！
    ========================================
    
    【サービス情報】
    クラスター: ${aws_ecs_cluster.main.name}
    サービス:   ${aws_ecs_service.main.name}
    タスク定義: ${aws_ecs_task_definition.main.family}:${aws_ecs_task_definition.main.revision}
    
    【確認コマンド】
    
    # タスクのリストを表示
    aws ecs list-tasks \
      --cluster ${aws_ecs_cluster.main.name} \
      --service-name ${aws_ecs_service.main.name}
    
    # サービスの詳細を表示
    aws ecs describe-services \
      --cluster ${aws_ecs_cluster.main.name} \
      --services ${aws_ecs_service.main.name}
    
    # ログをリアルタイムで表示
    aws logs tail ${var.log_group_name} --follow
    
    ${var.enable_execute_command ? "# ECS Exec でコンテナに入る\naws ecs execute-command \\\n  --cluster ${aws_ecs_cluster.main.name} \\\n  --task <TASK_ID> \\\n  --container ${var.container_name} \\\n  --interactive \\\n  --command \"/bin/sh\"\n" : ""}
    ========================================
  EOT
}

# --------------------------------------------------
# CI/CD用の環境変数
# --------------------------------------------------

output "cicd_config" {
  description = "CI/CD（GitHub Actions等）で使用する設定"
  value = {
    cluster_name           = aws_ecs_cluster.main.name
    service_name           = aws_ecs_service.main.name
    task_definition_family = aws_ecs_task_definition.main.family
    container_name         = var.container_name
    container_image_base   = split(":", var.container_image)[0] # タグを除いたベースURL

    # GitHub Actions用のコマンド例
    update_service_command = "aws ecs update-service --cluster ${aws_ecs_cluster.main.name} --service ${aws_ecs_service.main.name} --force-new-deployment"

    # タスク定義の登録コマンド例
    register_task_command = "aws ecs register-task-definition --cli-input-json file://task-definition.json"
  }
}

# --------------------------------------------------
# デプロイ状態の確認
# --------------------------------------------------

output "service_status" {
  description = "サービスの現在の状態"
  value = {
    desired_count            = aws_ecs_service.main.desired_count
    launch_type              = aws_ecs_service.main.launch_type
    platform_version         = aws_ecs_service.main.platform_version
    task_definition          = aws_ecs_service.main.task_definition
    load_balancer_configured = length(aws_ecs_service.main.load_balancer) > 0
  }
}

# --------------------------------------------------
# モニタリング用の情報
# --------------------------------------------------

output "monitoring_info" {
  description = "CloudWatchでの監視に使用する情報"
  value = {
    log_group_name = var.log_group_name
    metrics = {
      cluster_name = aws_ecs_cluster.main.name
      service_name = aws_ecs_service.main.name
    }
    # CloudWatch Metricsで確認できる項目:
    # - CPUUtilization
    # - MemoryUtilization
    # - RunningTaskCount
  }
}

# --------------------------------------------------
# トラブルシューティングガイド
# --------------------------------------------------

output "troubleshooting_guide" {
  description = "トラブルシューティング手順"
  value       = <<-EOT
    
    ========================================
    トラブルシューティング
    ========================================
    
    【タスクが起動しない場合】
    
    1. タスクの停止理由を確認
       aws ecs describe-tasks \
         --cluster ${aws_ecs_cluster.main.name} \
         --tasks <TASK_ID> \
         --query 'tasks[0].stoppedReason'
    
    2. ログを確認
       aws logs tail ${var.log_group_name} --since 10m
    
    3. よくある原因:
       - ECRイメージが存在しない
       - ヘルスチェックが失敗している
       - Secrets Managerのアクセス権限がない
       - メモリ不足（OOM Killed）
    
    【デプロイが進まない場合】
    
    1. サービスイベントを確認
       aws ecs describe-services \
         --cluster ${aws_ecs_cluster.main.name} \
         --services ${aws_ecs_service.main.name} \
         --query 'services[0].events[0:5]'
    
    2. ターゲットグループのヘルスチェックを確認
       aws elbv2 describe-target-health \
         --target-group-arn <TARGET_GROUP_ARN>
    
    【パフォーマンス問題の場合】
    
    1. CloudWatch Container Insightsで確認
       https://console.aws.amazon.com/cloudwatch/
       → Container Insights
       → ${aws_ecs_cluster.main.name}
    
    2. CPU/メモリ使用率をチェック
       - CPU 80%以上: タスクのCPUを増やす
       - メモリ 80%以上: タスクのメモリを増やす
    
    ========================================
  EOT
}
