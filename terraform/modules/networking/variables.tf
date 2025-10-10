# ========================================
# Networking Module - Variables
# ========================================
# このモジュールで使用する変数を定義
# 環境（stg/prd）から値を受け取ります

# --------------------------------------------------
# 基本情報
# --------------------------------------------------

variable "project_name" {
  description = "プロジェクト名（リソース名のプレフィックスに使用）"
  type        = string
  
  validation {
    condition     = length(var.project_name) > 0 && length(var.project_name) <= 20
    error_message = "プロジェクト名は1〜20文字で指定してください"
  }
}

variable "env_name" {
  description = "環境名（stg/prd/dev等）"
  type        = string
  
  validation {
    condition     = contains(["stg", "prd", "dev"], var.env_name)
    error_message = "環境名は stg, prd, dev のいずれかを指定してください"
  }
}

# --------------------------------------------------
# ネットワーク設定
# --------------------------------------------------

variable "vpc_cidr" {
  description = "VPCのCIDRブロック"
  type        = string
  default     = "10.0.0.0/16"
  
  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "有効なCIDRブロックを指定してください（例: 10.0.0.0/16）"
  }
}

variable "availability_zones" {
  description = "使用するアベイラビリティゾーン（最低2つ推奨）"
  type        = list(string)
  default     = ["ap-northeast-1a", "ap-northeast-1c", "ap-northeast-1d"]
  
  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "高可用性のため、最低2つのAZを指定してください"
  }
}

variable "public_subnet_cidrs" {
  description = "パブリックサブネットのCIDRブロックリスト"
  type        = list(string)
  default     = ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24"]
  
  validation {
    condition     = length(var.public_subnet_cidrs) >= 2
    error_message = "最低2つのパブリックサブネットが必要です"
  }
}

variable "private_subnet_cidrs" {
  description = "プライベートサブネットのCIDRブロックリスト"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
  
  validation {
    condition     = length(var.private_subnet_cidrs) >= 2
    error_message = "最低2つのプライベートサブネットが必要です"
  }
}

# --------------------------------------------------
# タグ設定
# --------------------------------------------------

variable "common_tags" {
  description = "全リソースに付与する共通タグ"
  type        = map(string)
  default     = {}
}

# --------------------------------------------------
# NAT Gateway設定
# --------------------------------------------------

variable "nat_gateway_count" {
  description = "NAT Gatewayの数（1=コスト重視、2以上=高可用性）"
  type        = number
  default     = 1
  
  validation {
    condition     = var.nat_gateway_count >= 1 && var.nat_gateway_count <= 3
    error_message = "NAT Gatewayは1〜3個の範囲で指定してください"
  }
}
