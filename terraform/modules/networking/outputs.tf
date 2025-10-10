# ========================================
# Networking Module - Outputs
# ========================================
# 他のモジュール（ECS、ALB等）で使う情報を出力

# --------------------------------------------------
# VPC情報
# --------------------------------------------------

output "vpc_id" {
  description = "作成したVPCのID"
  value       = aws_vpc.main.id
  # 例: vpc-0123456789abcdef0
}

output "vpc_cidr" {
  description = "VPCのCIDRブロック"
  value       = aws_vpc.main.cidr_block
  # 例: 10.0.0.0/16
}

# --------------------------------------------------
# サブネット情報
# --------------------------------------------------

output "public_subnet_ids" {
  description = "パブリックサブネットのIDリスト（ALBで使用）"
  value       = aws_subnet.public[*].id
  # 例: ["subnet-abc123", "subnet-def456"]
  # [*] は全要素を配列で返す
}

output "private_subnet_ids" {
  description = "プライベートサブネットのIDリスト（ECSタスクで使用）"
  value       = aws_subnet.private[*].id
  # 例: ["subnet-ghi789", "subnet-jkl012"]
}

output "public_subnet_cidrs" {
  description = "パブリックサブネットのCIDRブロックリスト"
  value       = aws_subnet.public[*].cidr_block
  # 例: ["10.0.0.0/24", "10.0.1.0/24"]
}

output "private_subnet_cidrs" {
  description = "プライベートサブネットのCIDRブロックリスト"
  value       = aws_subnet.private[*].cidr_block
  # 例: ["10.0.10.0/24", "10.0.11.0/24"]
}

# --------------------------------------------------
# アベイラビリティゾーン情報
# --------------------------------------------------

output "availability_zones" {
  description = "使用しているAZのリスト"
  value       = var.availability_zones
  # 例: ["ap-northeast-1a", "ap-northeast-1c"]
}

output "availability_zone_count" {
  description = "AZの数"
  value       = length(var.availability_zones)
  # 例: 2
}

# --------------------------------------------------
# NAT Gateway情報
# --------------------------------------------------

output "nat_gateway_ids" {
  description = "NAT GatewayのIDリスト"
  value       = aws_nat_gateway.main[*].id
  # 例: ["nat-0a1b2c3d4e5f6g7h8"]
}

output "nat_gateway_count" {
  description = "NAT Gatewayの数"
  value       = var.nat_gateway_count
  # 例: 1
}

output "nat_gateway_public_ips" {
  description = "NAT GatewayのパブリックIPリスト（固定IP）"
  value       = aws_eip.nat[*].public_ip
  # 例: ["54.123.45.67"]
  # 外部APIのホワイトリスト登録に使う
}

# --------------------------------------------------
# ルートテーブル情報
# --------------------------------------------------

output "public_route_table_id" {
  description = "パブリック用ルートテーブルのID"
  value       = aws_route_table.public.id
}

output "private_route_table_ids" {
  description = "プライベート用ルートテーブルのIDリスト"
  value       = aws_route_table.private[*].id
}

# --------------------------------------------------
# ネットワーク構成サマリー
# --------------------------------------------------

output "network_summary" {
  description = "ネットワーク構成の概要（確認用）"
  value = {
    vpc_cidr              = aws_vpc.main.cidr_block
    availability_zones    = var.availability_zones
    public_subnets_count  = length(aws_subnet.public)
    private_subnets_count = length(aws_subnet.private)
    nat_gateway_count     = var.nat_gateway_count
    internet_gateway_id   = aws_internet_gateway.main.id
  }
  # terraform apply 後に構成を確認できる
}
