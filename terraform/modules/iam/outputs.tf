# ========================================
# IAM Module - Outputs
# ========================================
# 作成したIAMロールの情報を他のモジュールで使えるように出力

# --------------------------------------------------
# GitHub Actions関連
# --------------------------------------------------

output "github_actions_role_arn" {
  description = "GitHub Actions用のIAMロールARN（GitHub Secretsに登録）"
  value       = try(aws_iam_role.github_actions[0].arn, "")
  # GitHub ActionsのワークフローでこのARNを指定する
}

output "github_actions_role_name" {
  description = "GitHub Actions用のIAMロール名"
  value       = try(aws_iam_role.github_actions[0].name, "")
}

output "github_oidc_provider_arn" {
  description = "GitHub OIDC プロバイダーのARN"
  value       = try(aws_iam_openid_connect_provider.github[0].arn, "")
}

# --------------------------------------------------
# ECS Task Execution Role（最重要）
# --------------------------------------------------

output "ecs_task_execution_role_arn" {
  description = "ECS Task Execution RoleのARN（ECSタスク定義で使用）"
  value       = aws_iam_role.ecs_task_execution.arn
  # ECSがタスクを起動する時に使うロール
  # ECRからイメージpull、Secrets取得等
}

output "ecs_task_execution_role_name" {
  description = "ECS Task Execution Roleの名前"
  value       = aws_iam_role.ecs_task_execution.name
}

# --------------------------------------------------
# ECS Task Role（最重要）
# --------------------------------------------------

output "ecs_task_role_arn" {
  description = "ECS Task RoleのARN（ECSタスク定義で使用）"
  value       = aws_iam_role.ecs_task.arn
  # コンテナ内のアプリケーションが使うロール
  # S3アクセス、SES送信等
}

output "ecs_task_role_name" {
  description = "ECS Task Roleの名前"
  value       = aws_iam_role.ecs_task.name
}

# --------------------------------------------------
# CloudWatch Logs
# --------------------------------------------------

output "cloudwatch_log_group_name" {
  description = "CloudWatch Logsのロググループ名（ECSタスク定義で使用）"
  value       = aws_cloudwatch_log_group.ecs.name
  # 例: /ecs/myapp-dev
}

output "cloudwatch_log_group_arn" {
  description = "CloudWatch LogsのロググループARN"
  value       = aws_cloudwatch_log_group.ecs.arn
}

# --------------------------------------------------
# 設定サマリー
# --------------------------------------------------

output "iam_summary" {
  description = "IAM設定の概要（確認用）"
  value = {
    # GitHub Actions設定
    github_actions_enabled = var.enable_github_oidc
    github_repositories    = var.github_repositories
    github_branches        = var.github_branches
    
    # ECSロール
    task_execution_role = aws_iam_role.ecs_task_execution.name
    task_role           = aws_iam_role.ecs_task.name
    
    # 追加設定
    ecs_exec_enabled   = var.enable_ecs_exec
    r2_access_enabled  = var.enable_r2_access
    log_retention_days = var.log_retention_days
    
    # CloudWatch Logs
    log_group_name = aws_cloudwatch_log_group.ecs.name
  }
  # terraform apply 後に設定を一覧表示
}

# --------------------------------------------------
# GitHub Actions設定用の情報
# --------------------------------------------------

output "github_actions_setup_instructions" {
  description = "GitHub Actionsのセットアップ手順（表示用）"
  value = !var.enable_github_oidc ? "" : <<-EOT

========================================
GitHub Actions セットアップ手順
========================================

1. GitHubリポジトリの Settings > Secrets and variables > Actions へ移動

2. 以下のSecretを追加:
   
   AWS_ROLE_ARN:
   ${try(aws_iam_role.github_actions[0].arn, "")}
   
   AWS_REGION:
   ${var.aws_region}

3. ワークフローファイルで使用:
   
   - name: Configure AWS credentials
     uses: aws-actions/configure-aws-credentials@v4
     with:
       role-to-assume: $${{ secrets.AWS_ROLE_ARN }}
       aws-region: $${{ secrets.AWS_REGION }}

4. 許可されているリポジトリ:
   ${join("\n   ", var.github_repositories)}

5. 許可されているブランチ:
   ${join("\n   ", var.github_branches)}

========================================
EOT
}

# --------------------------------------------------
# ECS設定用の情報
# --------------------------------------------------

output "ecs_role_usage" {
  description = "ECSでのロール使用例（ドキュメント用）"
  value = {
    task_definition_example = jsonencode({
      family             = "myapp"
      executionRoleArn   = aws_iam_role.ecs_task_execution.arn
      taskRoleArn        = aws_iam_role.ecs_task.arn
      containerDefinitions = [
        {
          name  = "app"
          image = "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com/myapp:latest"
          logConfiguration = {
            logDriver = "awslogs"
            options = {
              "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
              "awslogs-region"        = var.aws_region
              "awslogs-stream-prefix" = "ecs"
            }
          }
        }
      ]
    })
  }
}
