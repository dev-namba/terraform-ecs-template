# ========================================
# ECS Module - Main
# ========================================
# ECS Fargate クラスター、サービス、タスク定義を作成

# --------------------------------------------------
# ECS Cluster
# --------------------------------------------------

resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster-${var.env_name}"

  # Container Insights（監視機能）
  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-cluster-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Security Group for ECS Tasks
# --------------------------------------------------
# ECSタスクに付与するセキュリティグループ

resource "aws_security_group" "ecs_task" {
  name        = "${var.project_name}-ecs-task-${var.env_name}"
  description = "Security group for ECS tasks"
  vpc_id      = var.vpc_id

  # ALBからのアクセスのみ許可
  ingress {
    description     = "Allow traffic from ALB"
    from_port       = var.container_port
    to_port         = var.container_port
    protocol        = "tcp"
    security_groups = [var.alb_security_group_id]
  }

  # すべてのアウトバウンド通信を許可
  # （ECRからイメージpull、外部APIへのアクセス等）
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-ecs-task-sg-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Task Definition
# --------------------------------------------------
# コンテナの設定を定義

resource "aws_ecs_task_definition" "main" {
  family                   = "${var.project_name}-task-${var.env_name}"
  network_mode             = "awsvpc"  # Fargate必須
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = var.task_execution_role_arn
  task_role_arn            = var.task_role_arn

  container_definitions = jsonencode([
    {
      name      = var.container_name
      image     = var.container_image
      essential = true

      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = var.container_port
          protocol      = "tcp"
        }
      ]

      # 環境変数（平文）
      environment = [
        for key, value in var.environment_variables : {
          name  = key
          value = value
        }
      ]

      # 環境変数（Secrets Manager）
      secrets = var.secrets

      # CloudWatch Logs設定
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = var.log_group_name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = var.log_stream_prefix
        }
      }

      # ヘルスチェック（コンテナレベル）
      # ALBのヘルスチェックとは別に、コンテナ自体の監視
      healthCheck = {
        command = [
          "CMD-SHELL",
          "curl -f http://localhost:${var.container_port}/health || exit 1"
        ]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }

      # Linuxパラメータ
      linuxParameters = {
        initProcessEnabled = true  # シグナル処理を改善
      }
    }
  ])

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-task-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# ECS Service
# --------------------------------------------------
# タスクを継続的に実行するサービス

resource "aws_ecs_service" "main" {
  name                               = "${var.project_name}-service-${var.env_name}"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.main.arn
  desired_count                      = var.desired_count
  launch_type                        = "FARGATE"
  platform_version                   = "LATEST"
  health_check_grace_period_seconds  = var.health_check_grace_period
  enable_execute_command             = var.enable_execute_command

  # デプロイ設定
  deployment_minimum_healthy_percent = var.deployment_minimum_healthy_percent
  deployment_maximum_percent         = var.deployment_maximum_percent

  # デプロイサーキットブレーカー
  # デプロイ失敗時に自動ロールバック
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # ネットワーク設定
  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.ecs_task.id]
    assign_public_ip = false  # プライベートサブネットなのでfalse
  }

  # ALBとの連携
  load_balancer {
    target_group_arn = var.target_group_arn
    container_name   = var.container_name
    container_port   = var.container_port
  }

  # タスク定義が更新されても、desired_countは維持
  lifecycle {
    ignore_changes = [desired_count]
  }

  # タスク定義とターゲットグループが先に作成される必要がある
  depends_on = [
    aws_ecs_task_definition.main
  ]

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-service-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Auto Scaling Target
# --------------------------------------------------
# オートスケーリングのターゲット定義

resource "aws_appautoscaling_target" "ecs" {
  count = var.enable_autoscaling ? 1 : 0

  max_capacity       = var.autoscaling_max_capacity
  min_capacity       = var.autoscaling_min_capacity
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.main.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# --------------------------------------------------
# Auto Scaling Policy - CPU
# --------------------------------------------------
# CPU使用率に基づくスケーリング

resource "aws_appautoscaling_policy" "ecs_cpu" {
  count = var.enable_autoscaling ? 1 : 0

  name               = "${var.project_name}-cpu-autoscaling-${var.env_name}"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs[0].resource_id
  scalable_dimension = aws_appautoscaling_target.ecs[0].scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs[0].service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }

    target_value       = var.autoscaling_cpu_threshold
    scale_in_cooldown  = 300  # スケールイン（縮小）の待機時間（秒）
    scale_out_cooldown = 60   # スケールアウト（拡大）の待機時間（秒）
  }
}

# --------------------------------------------------
# Auto Scaling Policy - Memory（オプション）
# --------------------------------------------------
# メモリ使用率に基づくスケーリング

resource "aws_appautoscaling_policy" "ecs_memory" {
  count = var.enable_autoscaling ? 1 : 0

  name               = "${var.project_name}-memory-autoscaling-${var.env_name}"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs[0].resource_id
  scalable_dimension = aws_appautoscaling_target.ecs[0].scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs[0].service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }

    target_value       = 80  # メモリ80%でスケールアウト
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}

# --------------------------------------------------
# CloudWatch Alarms（オプション）
# --------------------------------------------------
# タスク異常終了時のアラート

resource "aws_cloudwatch_metric_alarm" "task_count_low" {
  alarm_name          = "${var.project_name}-task-count-low-${var.env_name}"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  period              = 60
  statistic           = "Average"
  threshold           = var.desired_count
  alarm_description   = "Alert when running task count is less than desired"

  dimensions = {
    ServiceName = aws_ecs_service.main.name
    ClusterName = aws_ecs_cluster.main.name
  }

  # アラーム発生時のアクション（SNS等）
  # alarm_actions = [var.sns_topic_arn]

  tags = var.common_tags
}
