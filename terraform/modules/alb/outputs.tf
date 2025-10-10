# ========================================
# ALB Module - Outputs
# ========================================
# ECSモジュールや環境設定で使うALB情報を出力

# --------------------------------------------------
# ALB基本情報
# --------------------------------------------------

output "alb_id" {
  description = "ALBのID"
  value       = aws_lb.main.id
}

output "alb_arn" {
  description = "ALBのARN"
  value       = aws_lb.main.arn
}

output "alb_dns_name" {
  description = "ALBのDNS名（アクセスURL）"
  value       = aws_lb.main.dns_name
  # 例: myapp-alb-dev-123456789.ap-northeast-1.elb.amazonaws.com
  # ドメイン設定がない場合はこのURLでアクセス
}

output "alb_zone_id" {
  description = "ALBのホストゾーンID（Route53設定で使用）"
  value       = aws_lb.main.zone_id
}

# --------------------------------------------------
# ターゲットグループ（最重要）
# --------------------------------------------------

output "target_group_arn" {
  description = "ターゲットグループのARN（ECSサービスで使用）"
  value       = aws_lb_target_group.main.arn
  # ECSサービスがこのターゲットグループにタスクを登録する
}

output "target_group_name" {
  description = "ターゲットグループの名前"
  value       = aws_lb_target_group.main.name
}

output "target_group_id" {
  description = "ターゲットグループのID"
  value       = aws_lb_target_group.main.id
}

# --------------------------------------------------
# セキュリティグループ
# --------------------------------------------------

output "alb_security_group_id" {
  description = "ALBのセキュリティグループID"
  value       = aws_security_group.alb.id
  # ECSタスクのセキュリティグループで「ALBからのアクセスのみ許可」を設定する時に使う
}

# --------------------------------------------------
# リスナー情報
# --------------------------------------------------

output "http_listener_arn" {
  description = "HTTPリスナーのARN"
  value       = aws_lb_listener.http.arn
}

output "https_listener_arn" {
  description = "HTTPSリスナーのARN（存在する場合）"
  value       = try(aws_lb_listener.https[0].arn, "")
}

# --------------------------------------------------
# SSL証明書情報
# --------------------------------------------------

output "certificate_arn" {
  description = "SSL証明書のARN"
  value       = var.certificate_arn != "" ? var.certificate_arn : try(aws_acm_certificate.main[0].arn, "")
  # 既存証明書 または 新規作成した証明書
}

output "certificate_domain" {
  description = "証明書のドメイン名"
  value       = var.domain_name
}

# --------------------------------------------------
# アクセス情報
# --------------------------------------------------

output "alb_url" {
  description = "ALBのアクセスURL（HTTP）"
  value       = "http://${aws_lb.main.dns_name}"
}

output "alb_url_https" {
  description = "ALBのアクセスURL（HTTPS）"
  value       = var.domain_name != "" || var.certificate_arn != "" ? "https://${var.domain_name != "" ? var.domain_name : aws_lb.main.dns_name}" : ""
}

# --------------------------------------------------
# ヘルスチェック情報
# --------------------------------------------------

output "health_check_config" {
  description = "ヘルスチェックの設定（確認用）"
  value = {
    path                = var.health_check_path
    interval            = var.health_check_interval
    timeout             = var.health_check_timeout
    healthy_threshold   = var.health_check_healthy_threshold
    unhealthy_threshold = var.health_check_unhealthy_threshold
    matcher             = var.health_check_matcher
  }
}

# --------------------------------------------------
# 設定サマリー
# --------------------------------------------------

output "alb_summary" {
  description = "ALB設定の概要（確認用）"
  value = {
    # 基本情報
    name     = aws_lb.main.name
    dns_name = aws_lb.main.dns_name
    
    # SSL設定
    ssl_enabled     = var.domain_name != "" || var.certificate_arn != ""
    domain_name     = var.domain_name
    certificate_arn = var.certificate_arn != "" ? var.certificate_arn : try(aws_acm_certificate.main[0].arn, "")
    
    # ターゲット設定
    target_port     = var.target_port
    target_type     = var.target_type
    
    # セキュリティ設定
    deletion_protection = var.enable_deletion_protection
    access_logs_enabled = var.enable_access_logs
    
    # アクセス情報
    http_url  = "http://${aws_lb.main.dns_name}"
    https_url = var.domain_name != "" ? "https://${var.domain_name}" : ""
  }
}

# --------------------------------------------------
# デプロイ後の確認手順
# --------------------------------------------------

output "deployment_instructions" {
  description = "デプロイ後の確認手順（表示用）"
  value = <<-EOT
    
    ========================================
    ALB デプロイ完了！
    ========================================
    
    【アクセスURL】
    HTTP:  ${aws_lb.main.dns_name}
    HTTPS: ${var.domain_name != "" ? var.domain_name : "（設定なし）"}
    
    【ヘルスチェック】
    パス: ${var.health_check_path}
    
    アプリケーションで以下のエンドポイントを実装してください:
    
    GET ${var.health_check_path}
    Response: 200 OK
    Body: {"status":"ok"}
    
    【確認コマンド】
    # ヘルスチェックをテスト
    curl http://${aws_lb.main.dns_name}${var.health_check_path}
    
    # ALBの状態を確認
    aws elbv2 describe-target-health \
      --target-group-arn ${aws_lb_target_group.main.arn}
    
    ${var.domain_name != "" && !var.create_route53_record ? "【DNS設定が必要】\nドメイン ${var.domain_name} のDNSレコードを以下に向けてください:\n\nType: A (Alias)\nValue: ${aws_lb.main.dns_name}\n" : ""}
    ========================================
  EOT
}

# --------------------------------------------------
# Cloudflare向けの情報
# --------------------------------------------------

output "cloudflare_dns_config" {
  description = "Cloudflareでの設定情報（手動設定用）"
  value = var.domain_name != "" && !var.create_route53_record ? {
    type    = "CNAME"
    name    = var.domain_name
    content = aws_lb.main.dns_name
    proxied = false  # CloudflareのプロキシはOFFにする（ALB側でSSL終端）
    ttl     = 300
  } : null
}

# --------------------------------------------------
# ECS連携用の情報
# --------------------------------------------------

output "ecs_integration" {
  description = "ECSモジュールで使用する情報（まとめ）"
  value = {
    target_group_arn       = aws_lb_target_group.main.arn
    alb_security_group_id  = aws_security_group.alb.id
    container_port         = var.target_port
    health_check_path      = var.health_check_path
  }
}
