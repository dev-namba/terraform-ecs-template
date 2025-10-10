# ========================================
# ALB Module - Main
# ========================================
# Application Load Balancer とその関連リソースを作成

# --------------------------------------------------
# Security Group for ALB
# --------------------------------------------------
# ALBへのアクセスを制御

resource "aws_security_group" "alb" {
  name        = "${var.project_name}-alb-${var.env_name}"
  description = "Security group for ALB"
  vpc_id      = var.vpc_id

  # HTTP (80) へのアクセスを許可
  ingress {
    description = "Allow HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  # HTTPS (443) へのアクセスを許可
  ingress {
    description = "Allow HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  # すべてのアウトバウンド通信を許可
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
      Name = "${var.project_name}-alb-sg-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Application Load Balancer
# --------------------------------------------------

resource "aws_lb" "main" {
  name               = "${var.project_name}-alb-${var.env_name}"
  internal           = false # インターネット向け
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.public_subnet_ids

  enable_deletion_protection       = var.enable_deletion_protection
  enable_http2                     = true # HTTP/2 有効化（高速）
  enable_cross_zone_load_balancing = true # クロスゾーン負荷分散
  idle_timeout                     = var.idle_timeout

  # アクセスログ設定（オプション）
  dynamic "access_logs" {
    for_each = var.enable_access_logs ? [1] : []
    content {
      bucket  = var.access_logs_bucket
      prefix  = var.access_logs_prefix
      enabled = true
    }
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-alb-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Target Group
# --------------------------------------------------
# ECSタスクを登録するグループ

resource "aws_lb_target_group" "main" {
  name                 = "${var.project_name}-tg-${var.env_name}"
  port                 = var.target_port
  protocol             = var.target_protocol
  vpc_id               = var.vpc_id
  target_type          = var.target_type
  deregistration_delay = var.deregistration_delay

  # ヘルスチェック設定
  health_check {
    enabled             = true
    path                = var.health_check_path
    port                = "traffic-port" # ターゲットと同じポート
    protocol            = var.target_protocol
    interval            = var.health_check_interval
    timeout             = var.health_check_timeout
    healthy_threshold   = var.health_check_healthy_threshold
    unhealthy_threshold = var.health_check_unhealthy_threshold
    matcher             = var.health_check_matcher
  }

  # ECS Fargateの場合、IPアドレスが動的に変わるため
  # ターゲットのライフサイクルを無視
  lifecycle {
    create_before_destroy = true
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-tg-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# ACM Certificate（SSL証明書）
# --------------------------------------------------
# ドメイン名が指定されていて、既存証明書がない場合に作成

resource "aws_acm_certificate" "main" {
  count = var.domain_name != "" && var.certificate_arn == "" ? 1 : 0

  domain_name       = var.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-cert-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Route53 Record for Certificate Validation
# --------------------------------------------------
# SSL証明書のDNS検証用レコード（自動作成する場合）

resource "aws_route53_record" "cert_validation" {
  for_each = var.create_route53_record && var.domain_name != "" && var.certificate_arn == "" ? {
    for dvo in aws_acm_certificate.main[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  } : {}

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = var.route53_zone_id
}

# --------------------------------------------------
# Certificate Validation Wait
# --------------------------------------------------
# 証明書の検証が完了するまで待機

resource "aws_acm_certificate_validation" "main" {
  count = var.create_route53_record && var.domain_name != "" && var.certificate_arn == "" ? 1 : 0

  certificate_arn         = aws_acm_certificate.main[0].arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

# --------------------------------------------------
# HTTP Listener（ポート80）
# --------------------------------------------------
# HTTPアクセスをHTTPSにリダイレクト

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  # SSL証明書がある場合はHTTPSにリダイレクト
  # ない場合は直接ターゲットグループに転送
  default_action {
    type = var.domain_name != "" || var.certificate_arn != "" ? "redirect" : "forward"

    dynamic "redirect" {
      for_each = var.domain_name != "" || var.certificate_arn != "" ? [1] : []
      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301" # 恒久的なリダイレクト
      }
    }

    target_group_arn = var.domain_name == "" && var.certificate_arn == "" ? aws_lb_target_group.main.arn : null
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-http-listener-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# HTTPS Listener（ポート443）
# --------------------------------------------------
# SSL証明書がある場合のみ作成

resource "aws_lb_listener" "https" {
  count = var.domain_name != "" || var.certificate_arn != "" ? 1 : 0

  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06" # 最新のTLSポリシー

  # 証明書の選択: 既存証明書 または 新規作成した証明書
  certificate_arn = var.certificate_arn != "" ? var.certificate_arn : aws_acm_certificate.main[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }

  # 証明書の検証完了を待つ
  depends_on = [aws_acm_certificate_validation.main]

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-https-listener-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Route53 Record for ALB
# --------------------------------------------------
# ドメイン名をALBに向ける（自動作成する場合）

resource "aws_route53_record" "alb" {
  count = var.create_route53_record && var.domain_name != "" ? 1 : 0

  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = aws_lb.main.dns_name
    zone_id                = aws_lb.main.zone_id
    evaluate_target_health = true
  }
}
