# ========================================
# Networking Module - Main
# ========================================
# VPC、サブネット、ルーティング等を作成

# --------------------------------------------------
# VPC (Virtual Private Cloud)
# --------------------------------------------------
# AWS上に作る「自分専用のネットワーク空間」
# 他のAWSユーザーとは完全に分離されている

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true      # EC2にDNS名を付ける（例: ip-10-0-0-5.ec2.internal）
  enable_dns_support   = true      # VPC内でDNS名前解決を有効化
  instance_tenancy     = "default" # 専有ハードウェアは使わない（コスト削減）

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-vpc-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Internet Gateway
# --------------------------------------------------
# VPCとインターネットの出入り口
# これがないとインターネットに接続できない

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-igw-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Public Subnets
# --------------------------------------------------
# インターネットからアクセス可能なサブネット
# ALB（ロードバランサー）を配置する

resource "aws_subnet" "public" {
  count = length(var.public_subnet_cidrs)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true # 起動したEC2に自動でパブリックIPを付与

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-public-subnet-${var.availability_zones[count.index]}-${var.env_name}"
      Type = "public"
    }
  )
}

# --------------------------------------------------
# Private Subnets
# --------------------------------------------------
# インターネットから直接アクセスできないサブネット
# ECSタスク、RDS、Lambda等を配置
# セキュリティが高い

resource "aws_subnet" "private" {
  count = length(var.private_subnet_cidrs)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.private_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = false # パブリックIPは付与しない

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-private-subnet-${var.availability_zones[count.index]}-${var.env_name}"
      Type = "private"
    }
  )
}

# --------------------------------------------------
# Route Table for Public Subnets
# --------------------------------------------------
# 「このネットワークはどこに通信すればいいか」のルール
# パブリックサブネット用：すべての通信をインターネットゲートウェイへ

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # デフォルトルート：すべての宛先(0.0.0.0/0)をIGWへ
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-public-rt-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Route Table Association for Public Subnets
# --------------------------------------------------
# 作ったルートテーブルをパブリックサブネットに紐付け

resource "aws_route_table_association" "public" {
  count = length(aws_subnet.public)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# --------------------------------------------------
# Elastic IP for NAT Gateway
# --------------------------------------------------
# NAT Gateway用の固定パブリックIP
# プライベートサブネットからインターネットへ出る時に使う

resource "aws_eip" "nat" {
  count = length(var.availability_zones)

  domain = "vpc"

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-nat-eip-${var.availability_zones[count.index]}-${var.env_name}"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

# --------------------------------------------------
# NAT Gateway
# --------------------------------------------------
# プライベートサブネットのリソースがインターネットに出る時の出口
# 例：ECSタスクがDockerHubからイメージをpullする時に必要
# 
# 注意：NAT Gatewayは有料（月$40程度/個）
# コスト削減のため、開発環境では1個だけにするのもあり

resource "aws_nat_gateway" "main" {
  count = length(var.availability_zones)

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-nat-${var.availability_zones[count.index]}-${var.env_name}"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

# --------------------------------------------------
# Route Table for Private Subnets
# --------------------------------------------------
# プライベートサブネット用のルーティング
# インターネットへの通信はNAT Gatewayを経由

resource "aws_route_table" "private" {
  count = length(var.availability_zones)

  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main[count.index].id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-private-rt-${var.availability_zones[count.index]}-${var.env_name}"
    }
  )
}

# --------------------------------------------------
# Route Table Association for Private Subnets
# --------------------------------------------------
# プライベートサブネットにルートテーブルを紐付け

resource "aws_route_table_association" "private" {
  count = length(aws_subnet.private)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# --------------------------------------------------
# VPC Flow Logs (オプション)
# --------------------------------------------------
# VPC内のネットワークトラフィックをログに記録
# セキュリティ調査やトラブルシューティングに使用
# コスト削減のため、必要に応じてコメントアウト可能

# resource "aws_flow_log" "main" {
#   iam_role_arn    = aws_iam_role.flow_log.arn
#   log_destination = aws_cloudwatch_log_group.flow_log.arn
#   traffic_type    = "ALL"
#   vpc_id          = aws_vpc.main.id
#
#   tags = merge(
#     var.common_tags,
#     {
#       Name = "${var.project_name}-flow-log-${var.env_name}"
#     }
#   )
# }
