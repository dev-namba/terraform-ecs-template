# ========================================
# IAM Module - Main
# ========================================
# IAMロール・ポリシーの作成

# --------------------------------------------------
# GitHub Actions OIDC Provider
# --------------------------------------------------
# GitHub ActionsがAWSに安全にアクセスするための設定
# アクセスキー不要で、一時的な認証情報を自動取得

resource "aws_iam_openid_connect_provider" "github" {
  count = var.enable_github_oidc ? 1 : 0

  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
  # ↑ GitHubのSSL証明書のサムプリント（固定値）

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-github-oidc-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# GitHub Actions IAM Role
# --------------------------------------------------
# GitHub Actionsが使用するIAMロール
# 特定のリポジトリ・ブランチからのみアクセス可能

resource "aws_iam_role" "github_actions" {
  count = var.enable_github_oidc ? 1 : 0

  name = "${var.project_name}-github-actions-${var.env_name}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github[0].arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = [
              # 許可するリポジトリとブランチのパターン
              for combo in setproduct(var.github_repositories, var.github_branches) :
              "repo:${combo[0]}:ref:refs/heads/${combo[1]}"
            ]
          }
        }
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-github-actions-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# GitHub Actions Policy
# --------------------------------------------------
# GitHub Actionsに付与する権限
# ECRへのpush、ECSへのデプロイ等

resource "aws_iam_role_policy" "github_actions" {
  count = var.enable_github_oidc ? 1 : 0

  name = "${var.project_name}-github-actions-policy-${var.env_name}"
  role = aws_iam_role.github_actions[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # ECR: イメージのpush
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
        Resource = concat(
          ["arn:aws:ecr:${var.aws_region}:${var.aws_account_id}:repository/*"],
          var.ecr_repository_arns
        )
      },
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      # ECS: サービスの更新
      {
        Effect = "Allow"
        Action = [
          "ecs:UpdateService",
          "ecs:DescribeServices",
          "ecs:DescribeTaskDefinition",
          "ecs:RegisterTaskDefinition"
        ]
        Resource = "*"
      },
      # IAM: タスク定義のロール引き受け
      {
        Effect = "Allow"
        Action = [
          "iam:PassRole"
        ]
        Resource = [
          aws_iam_role.ecs_task_execution.arn,
          aws_iam_role.ecs_task.arn
        ]
      },
      # CloudWatch Logs: デプロイログの確認
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:${var.aws_account_id}:log-group:/aws/ecs/*"
      }
    ]
  })
}

# --------------------------------------------------
# ECS Task Execution Role
# --------------------------------------------------
# ECSがタスクを起動する時に使うロール
# ECRからイメージをpull、CloudWatch Logsに書き込む等

resource "aws_iam_role" "ecs_task_execution" {
  name = "${var.project_name}-ecs-task-execution-${var.env_name}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-ecs-task-execution-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# ECS Task Execution Policy
# --------------------------------------------------

resource "aws_iam_role_policy" "ecs_task_execution" {
  name = "${var.project_name}-ecs-task-execution-policy-${var.env_name}"
  role = aws_iam_role.ecs_task_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        # ECR: イメージのpull
        {
          Effect = "Allow"
          Action = [
            "ecr:GetAuthorizationToken",
            "ecr:BatchCheckLayerAvailability",
            "ecr:GetDownloadUrlForLayer",
            "ecr:BatchGetImage"
          ]
          Resource = length(var.ecr_repository_arns) > 0 ? var.ecr_repository_arns : ["*"]
        },
        {
          Effect   = "Allow"
          Action   = "ecr:GetAuthorizationToken"
          Resource = "*"
        },
        # CloudWatch Logs: ログの書き込み
        {
          Effect = "Allow"
          Action = [
            "logs:CreateLogStream",
            "logs:PutLogEvents"
          ]
          Resource = "arn:aws:logs:${var.aws_region}:${var.aws_account_id}:log-group:/ecs/${var.project_name}*"
        },
        # Secrets Manager: 環境変数の取得
        {
          Effect = "Allow"
          Action = [
            "secretsmanager:GetSecretValue"
          ]
          Resource = length(var.secrets_arns) > 0 ? var.secrets_arns : []
        },
        # SSM Parameter Store: パラメータの取得
        {
          Effect = "Allow"
          Action = [
            "ssm:GetParameters",
            "ssm:GetParameter"
          ]
          Resource = "arn:aws:ssm:${var.aws_region}:${var.aws_account_id}:parameter/${var.project_name}/*"
        }
      ],
      # ECS Exec用の権限（有効な場合のみ）
      var.enable_ecs_exec ? [
        {
          Effect = "Allow"
          Action = [
            "ssmmessages:CreateControlChannel",
            "ssmmessages:CreateDataChannel",
            "ssmmessages:OpenControlChannel",
            "ssmmessages:OpenDataChannel"
          ]
          Resource = "*"
        }
      ] : []
    )
  })
}

# --------------------------------------------------
# ECS Task Role
# --------------------------------------------------
# コンテナ内のアプリケーションが使うロール
# S3アクセス、SES送信等、アプリ固有の権限

resource "aws_iam_role" "ecs_task" {
  name = "${var.project_name}-ecs-task-${var.env_name}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-ecs-task-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# ECS Task Policy
# --------------------------------------------------

resource "aws_iam_role_policy" "ecs_task" {
  name = "${var.project_name}-ecs-task-policy-${var.env_name}"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      # Cloudflare R2アクセス（S3互換API）
      var.enable_r2_access ? [
        {
          Effect = "Allow"
          Action = [
            "s3:PutObject",
            "s3:GetObject",
            "s3:DeleteObject",
            "s3:ListBucket"
          ]
          Resource = concat(
            [for bucket in var.r2_bucket_names : "arn:aws:s3:::${bucket}"],
            [for bucket in var.r2_bucket_names : "arn:aws:s3:::${bucket}/*"]
          )
        }
      ] : [],
      # 追加のポリシーステートメント
      [
        for stmt in var.additional_task_policy_statements : {
          Effect    = stmt.effect
          Action    = stmt.actions
          Resource  = stmt.resources
        }
      ]
    )
  })
}

# --------------------------------------------------
# 追加ポリシーのアタッチ
# --------------------------------------------------

resource "aws_iam_role_policy_attachment" "ecs_task_additional" {
  count = length(var.additional_task_policy_arns)

  role       = aws_iam_role.ecs_task.name
  policy_arn = var.additional_task_policy_arns[count.index]
}

# --------------------------------------------------
# CloudWatch Log Groups
# --------------------------------------------------
# ECSタスクのログを保存

resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.project_name}-${var.env_name}"
  retention_in_days = var.log_retention_days

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-ecs-logs-${var.env_name}"
    }
  )
}
