# Terraform ECS Template

AWS ECS Fargate + ALB + Cloudflare R2 を使った、すぐに使える本番運用可能なインフラテンプレート

## ⚡ クイックスタート

GitHubテンプレートから新規プロジェクトを5分で立ち上げる：

```bash
# 1. テンプレートから作成（GitHubで「Use this template」をクリック）
git clone https://github.com/your-org/your-new-project.git
cd your-new-project

# 2. 設定ファイルをコピー
cd terraform/environments/dev
cp terraform.tfvars.example terraform.tfvars

# 3. terraform.tfvars を編集（AWSアカウントID、GitHubリポジトリ名など）
vim terraform.tfvars

# 4. デプロイ（詳細は下記のセットアップ手順を参照）
terraform init
terraform apply -target=module.ecr  # ECRのみ先に作成
# ... ECRにイメージをpush ...
terraform apply  # 全体をデプロイ
```

詳細な手順は [SETUP.md](./SETUP.md) を参照してください。

---

## 📁 プロジェクト構成

```
.
├── .github/
│   ├── workflows/            # GitHub Actions CI/CD
│   │   ├── terraform-deploy-dev.yml
│   │   ├── terraform-deploy-prd.yml
│   │   └── terraform-validate.yml
│   ├── ISSUE_TEMPLATE/
│   └── PULL_REQUEST_TEMPLATE.md
├── terraform/
│   ├── modules/              # 再利用可能なモジュール
│   │   ├── networking/       # VPC, サブネット, NAT Gateway
│   │   ├── ecr/              # コンテナレジストリ
│   │   ├── iam/              # IAMロール, GitHub OIDC
│   │   ├── alb/              # ロードバランサー, SSL
│   │   ├── ecs/              # ECS Fargate, オートスケーリング
│   │   └── secrets/          # Secrets Manager
│   └── environments/         # 環境別設定
│       ├── dev/              # 開発環境
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   ├── outputs.tf
│       │   └── terraform.tfvars.example
│       └── prd/              # 本番環境
│           └── terraform.tfvars.example
├── README.md
├── SETUP.md                  # 初回セットアップガイド
├── CONTRIBUTING.md           # 貢献ガイド
└── Makefile                  # よく使うコマンド集
```

## ✨ 特徴

- ✅ **ECS Fargate**: サーバーレスコンテナ実行
- ✅ **ALB + SSL**: HTTPS対応のロードバランサー
- ✅ **Cloudflare R2**: S3互換の画像ストレージ（転送料無料）
- ✅ **GitHub Actions OIDC**: アクセスキー不要の安全なCI/CD
- ✅ **テンプレート対応**: Secrets未設定時は自動デプロイをスキップ
- ✅ **オートスケーリング**: CPU使用率に応じた自動スケール
- ✅ **マルチ環境**: 開発・本番環境を分離管理
- ✅ **コスト最適化**: 開発環境は最小構成（月$50〜）

---

## 🚀 開発環境の初回セットアップ

### 前提条件

- AWS CLI インストール済み（v2.x）
- Terraform インストール済み（v1.10+）
- Docker インストール済み
- AWSアカウント（AdministratorAccess権限）

### ステップ1: リポジトリのクローン

```bash
git clone https://github.com/your-org/your-repo.git
cd your-repo
```

### ステップ2: 設定ファイルの編集

```bash
cd terraform/environments/dev
vim terraform.tfvars
```

以下の値を必ず変更：

```hcl
# 必須変更項目
aws_account_id = "123456789012"        # ← あなたのAWSアカウントID
github_org     = "your-github-org"     # ← GitHubの組織名
github_repositories = [
  "your-org/your-repo"                 # ← このリポジトリ名
]
```

**AWSアカウントIDの確認方法**:
```bash
aws sts get-caller-identity --query Account --output text
```

### ステップ3: Terraform State用のS3バケット作成

```bash
# バケット作成
aws s3api create-bucket \
  --bucket myapp-terraform-state-dev \
  --region ap-northeast-1 \
  --create-bucket-configuration LocationConstraint=ap-northeast-1

# バージョニング有効化
aws s3api put-bucket-versioning \
  --bucket myapp-terraform-state-dev \
  --versioning-configuration Status=Enabled

# 暗号化有効化
aws s3api put-bucket-encryption \
  --bucket myapp-terraform-state-dev \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "AES256"
      }
    }]
  }'
```

### ステップ4: Terraform初期化

```bash
cd terraform/environments/dev
terraform init
```

### ステップ5: ECRリポジトリのみ先に作成

```bash
# ECRだけ作成
terraform apply -target=module.ecr

# ECR URLを取得
terraform output ecr_repository_urls
```

### ステップ6: ダミーイメージをECRにプッシュ

ECSタスク定義を作成するには、ECRにイメージが存在している必要があります。

```bash
# ECR URLを環境変数に保存
ECR_URL=$(terraform output -json ecr_repository_urls | jq -r '.api')
echo $ECR_URL

# ECRにログイン
aws ecr get-login-password --region ap-northeast-1 | \
  docker login --username AWS --password-stdin $(echo $ECR_URL | cut -d'/' -f1)

# ダミーイメージ（nginx）をpull
docker pull nginx:alpine

# ECRにpush
docker tag nginx:alpine $ECR_URL:latest
docker push $ECR_URL:latest
```

### ステップ7: terraform.tfvars の container_image を更新

```bash
vim terraform.tfvars
```

```hcl
# この行を更新
container_image = "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com/myapp-api-dev:latest"
#                 ↑ 実際のECR URLに置き換え
```

### ステップ8: 全体をデプロイ

```bash
# 実行計画を確認
terraform plan

# デプロイ実行（5〜10分かかります）
terraform apply
```

### ステップ9: デプロイ完了確認

```bash
# ALBのURLを取得
terraform output alb_url

# ヘルスチェック（nginx なので 404 が返る）
curl $(terraform output -raw alb_url)

# ECSタスクの状態確認
CLUSTER=$(terraform output -raw cluster_name)
aws ecs list-tasks --cluster $CLUSTER --region ap-northeast-1
```

### ステップ10: GitHub Actions の設定

```bash
# IAMロールARNを取得
terraform output github_actions_role_arn
```

GitHubリポジトリで設定：
1. Settings > Secrets and variables > Actions
2. **New repository secret** をクリック
3. 以下を追加：
   - Name: `AWS_ROLE_ARN_DEV`
   - Value: `arn:aws:iam::123456789012:role/myapp-github-actions-dev`

> **📝 注意**: テンプレートリポジトリの場合、このSecretが未設定でもワークフローは正常に動作し、デプロイはスキップされます。Fork/クローン後にSecretを設定することで、自動デプロイが有効になります。

### ステップ11: CI/CDの動作確認

```bash
# feature ブランチ作成
git checkout -b feature/test-cicd

# ダミーコミット
touch test.txt
git add test.txt
git commit -m "Test CI/CD"

# プッシュ
git push origin feature/test-cicd

# GitHubでPR作成
# Actions タブで terraform plan が実行されることを確認

# PRをマージ
# → terraform apply が自動実行される
```

---

## 🏭 本番環境の初回セットアップ

本番環境は開発環境で動作確認後にセットアップすることを推奨します。

### ステップ1: 開発環境で十分にテスト

```bash
# 開発環境で以下を確認
✅ アプリケーションが正常に動作
✅ ヘルスチェックが正常
✅ ログが出力されている
✅ データベース接続が成功
```

### ステップ2: ドメインの準備

本番環境はSSL証明書が必要なので、ドメインを用意します。

**Route53を使う場合**:
```bash
# ホストゾーンを作成
aws route53 create-hosted-zone \
  --name example.com \
  --caller-reference $(date +%s)

# ゾーンIDを取得
aws route53 list-hosted-zones \
  --query "HostedZones[?Name=='example.com.'].Id" \
  --output text
```

**Cloudflareを使う場合**:
- Cloudflareダッシュボードでドメインを追加
- ネームサーバーを変更
- `create_route53_record = false` に設定

### ステップ3: 本番用の設定ファイル編集

```bash
cd terraform/environments/prd
vim terraform.tfvars
```

重要な設定項目：

```hcl
# 必須変更項目
aws_account_id = "123456789012"
github_org     = "your-github-org"
github_repositories = ["your-org/your-repo"]

# SSL設定（必須）
domain_name           = "api.example.com"    # ← 本番ドメイン
create_route53_record = true                 # Route53を使う場合
route53_zone_id       = "Z1234567890ABC"     # ← Route53ゾーンID

# セキュリティ設定
enable_ecs_exec     = false  # 本番は無効
enable_scan_on_push = true   # 脆弱性スキャン有効

# 冗長化設定
nat_gateway_count = 2  # 各AZに1個ずつ
desired_count     = 2  # 最低2タスク
```

### ステップ4: Secrets Manager に機密情報を登録

```bash
# データベースURL
aws secretsmanager create-secret \
  --name myapp-prd-database-url \
  --secret-string "postgresql://user:pass@host:5432/dbname" \
  --region ap-northeast-1

# APIキー
aws secretsmanager create-secret \
  --name myapp-prd-api-key \
  --secret-string "your-api-key" \
  --region ap-northeast-1

# ARNを取得（2つとも）
aws secretsmanager describe-secret \
  --secret-id myapp-prd-database-url \
  --query ARN \
  --output text

aws secretsmanager describe-secret \
  --secret-id myapp-prd-api-key \
  --query ARN \
  --output text
```

**ローカルの terraform.tfvars に ARN を追加**：

```bash
# ローカルファイルを編集
vim terraform/environments/prd/terraform.tfvars
```

```hcl
# 1️⃣ IAMポリシー用（ECSタスクがこれらのSecretにアクセスする権限を付与）
secrets_arns = [
  "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-prd-database-url-AbCdEf",
  "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-prd-api-key-XyZaBc"
]

# 2️⃣ 環境変数として使用（アプリから process.env.DATABASE_URL で取得）
secrets = [
  {
    name      = "DATABASE_URL"
    valueFrom = "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-prd-database-url-AbCdEf"
  },
  {
    name      = "API_KEY"
    valueFrom = "arn:aws:secretsmanager:ap-northeast-1:123:secret:myapp-prd-api-key-XyZaBc"
  }
]
```

**注意**: 
- ✅ ARN は Git に含めても安全（実際の値は AWS 内部）
- ❌ 実際のパスワードや API キーは Git に含めない
- 💡 `secrets_arns` と `secrets` の両方に同じARNを記載する必要があります

### ステップ5: ALBアクセスログ用のS3バケット作成

```bash
# バケット作成
aws s3api create-bucket \
  --bucket myapp-alb-logs-prd \
  --region ap-northeast-1 \
  --create-bucket-configuration LocationConstraint=ap-northeast-1

# ALBがログを書き込めるようにポリシー設定
aws s3api put-bucket-policy \
  --bucket myapp-alb-logs-prd \
  --policy '{
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::582318560864:root"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::myapp-alb-logs-prd/*"
    }]
  }'
```

### ステップ6: Terraform State用のS3バケット作成

```bash
# 本番用バケット作成
aws s3api create-bucket \
  --bucket myapp-terraform-state-prd \
  --region ap-northeast-1 \
  --create-bucket-configuration LocationConstraint=ap-northeast-1

# バージョニング有効化
aws s3api put-bucket-versioning \
  --bucket myapp-terraform-state-prd \
  --versioning-configuration Status=Enabled

# 暗号化有効化
aws s3api put-bucket-encryption \
  --bucket myapp-terraform-state-prd \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "AES256"
      }
    }]
  }'
```

### ステップ7: 本番イメージをECRにプッシュ

```bash
cd terraform/environments/prd

# ECRリポジトリのみ作成
terraform init
terraform apply -target=module.ecr

# ECR URLを取得
ECR_URL=$(terraform output -json ecr_repository_urls | jq -r '.api')

# 本番用イメージをビルド
cd /path/to/your/app
docker build -t myapp:v1.0.0 .

# ECRにpush
aws ecr get-login-password --region ap-northeast-1 | \
  docker login --username AWS --password-stdin $(echo $ECR_URL | cut -d'/' -f1)

docker tag myapp:v1.0.0 $ECR_URL:v1.0.0
docker push $ECR_URL:v1.0.0
```

terraform.tfvars を更新：

```hcl
container_image = "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com/myapp-api-prd:v1.0.0"
```

### ステップ8: 本番環境デプロイ（慎重に）

```bash
cd terraform/environments/prd

# 実行計画を入念に確認
terraform plan | tee plan.log

# チームメンバーとレビュー
# plan.log をSlack等で共有して承認を得る

# デプロイ実行（10〜15分かかります）
terraform apply
```

### ステップ9: SSL証明書の検証待ち

Route53を使っている場合、SSL証明書の検証に5〜10分かかります。

```bash
# 証明書の状態を確認
aws acm describe-certificate \
  --certificate-arn $(terraform output -raw certificate_arn) \
  --query Certificate.Status \
  --output text

# "ISSUED" になるまで待つ
```

### ステップ10: デプロイ完了確認

```bash
# HTTPS URLを取得
terraform output alb_url_https

# ヘルスチェック
curl https://api.example.com/health

# ECSタスクの確認
CLUSTER=$(terraform output -raw cluster_name)
aws ecs describe-services \
  --cluster $CLUSTER \
  --services $(terraform output -raw service_name) \
  --region ap-northeast-1

# ログ確認
aws logs tail /ecs/myapp-prd --follow --region ap-northeast-1
```

### ステップ11: GitHub Actions の設定（本番用）

```bash
# IAMロールARNを取得
terraform output github_actions_role_arn
```

GitHubで設定：
- Name: `AWS_ROLE_ARN_PRD`
- Value: `arn:aws:iam::123456789012:role/myapp-github-actions-prd`

> **📝 注意**: テンプレートリポジトリの場合、このSecretが未設定でもワークフローは正常に動作し、デプロイはスキップされます。Fork/クローン後にSecretを設定することで、自動デプロイが有効になります。

### ステップ12: 監視の設定

```bash
# CloudWatch Container Insights で確認
https://console.aws.amazon.com/cloudwatch/home?region=ap-northeast-1#container-insights:infrastructure

# アラーム設定
aws cloudwatch put-metric-alarm \
  --alarm-name myapp-prd-cpu-high \
  --alarm-description "CPU使用率が80%を超えた" \
  --metric-name CPUUtilization \
  --namespace AWS/ECS \
  --statistic Average \
  --period 300 \
  --threshold 80 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 2
```

---

## 📊 コスト見積もり

### 開発環境（最小構成）

| サービス | 構成 | 月額 |
|---------|-----|------|
| ECS Fargate | 0.25vCPU, 0.5GB × 1タスク | $9 |
| NAT Gateway | 1個 | $32 |
| ALB | 固定費 | $22 |
| ECR | 3イメージ | $1 |
| CloudWatch Logs | 3日保持 | $3 |
| **合計** | | **約 $67/月** |

### 本番環境（高可用性）

| サービス | 構成 | 月額 |
|---------|-----|------|
| ECS Fargate | 0.5vCPU, 1GB × 2タスク | $36 |
| NAT Gateway | 2個 | $64 |
| ALB | 固定費 + アクセスログ | $25 |
| ECR | 10イメージ + スキャン | $7 |
| CloudWatch Logs | 90日保持 | $20 |
| **合計** | | **約 $152/月** |

※ オートスケーリング発動時は追加コストが発生

---

## 🛠️ よく使うコマンド

### ログ確認

```bash
# リアルタイムでログを表示
aws logs tail /ecs/myapp-dev --follow

# 過去10分のログ
aws logs tail /ecs/myapp-dev --since 10m
```

### ECS操作

```bash
# タスク一覧
aws ecs list-tasks --cluster myapp-cluster-dev

# タスクの詳細
aws ecs describe-tasks \
  --cluster myapp-cluster-dev \
  --tasks <TASK_ID>

# サービスの状態
aws ecs describe-services \
  --cluster myapp-cluster-dev \
  --services myapp-service-dev
```

### デプロイ

```bash
# 新しいイメージでデプロイ
aws ecs update-service \
  --cluster myapp-cluster-dev \
  --service myapp-service-dev \
  --force-new-deployment
```

---

## 🔧 トラブルシューティング

### タスクが起動しない

```bash
# 停止理由を確認
aws ecs describe-tasks \
  --cluster myapp-cluster-dev \
  --tasks <TASK_ID> \
  --query 'tasks[0].stoppedReason'

# よくある原因：
# - ECRイメージが存在しない
# - IAMロールの権限不足
# - Secrets Managerにアクセスできない
# - メモリ不足（OOM Killed）
```

### ヘルスチェックが失敗する

```bash
# ターゲットグループの状態確認
TG_ARN=$(cd terraform/environments/dev && terraform output -raw target_group_arn)
aws elbv2 describe-target-health --target-group-arn $TG_ARN

# アプリのヘルスチェックエンドポイントを確認
# /health が 200 OKを返すか確認
```

### SSL証明書が発行されない

```bash
# 証明書の状態確認
aws acm describe-certificate \
  --certificate-arn <CERT_ARN>

# DNS検証レコードが正しいか確認
# Route53 または Cloudflare でCNAMEレコードを確認
```

---

## 📚 関連ドキュメント

- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [ECS Fargate](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/AWS_Fargate.html)
- [Cloudflare R2](https://developers.cloudflare.com/r2/)
- [GitHub Actions OIDC](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)

---

## ❓ よくある質問（FAQ）

### Q: 開発環境の月額コストは？
**A**: 約$67（NAT Gateway $32 + ALB $22 + ECS $9 + CloudWatch Logs $3 + その他）

NAT Gatewayを1個にすることでコスト削減しています。

### Q: 本番環境をCloudflareのDNSで管理したい
**A**: `create_route53_record = false` に設定し、CloudflareでAレコードをALBのDNS名に向けてください。

```hcl
# terraform.tfvars
create_route53_record = false
domain_name = "api.example.com"  # SSL証明書の発行には必要
```

その後、CloudflareでDNS設定：
- Type: `CNAME`
- Name: `api`
- Content: `myapp-alb-prd-123456789.ap-northeast-1.elb.amazonaws.com`（ALBのDNS名）

### Q: ECRの容量上限は？
**A**: デフォルト500GBまで無料、超過後$0.10/GB/月です。`image_retention_count` で古いイメージを自動削除できます。

### Q: RDSやElastiCacheを追加したい
**A**: 以下のようなモジュールを追加してください：

```hcl
module "rds" {
  source = "../../modules/rds"

  vpc_id             = module.networking.vpc_id
  private_subnet_ids = module.networking.private_subnet_ids
  # ...
}
```

### Q: マルチリージョン構成にしたい
**A**: `environments/` 配下に `prd-us` や `prd-ap` のようなディレクトリを作成し、リージョンごとに管理できます。

### Q: Secrets Managerの値をどうやって設定する？
**A**: Terraform apply後に以下のコマンドで設定：

```bash
aws secretsmanager put-secret-value \
  --secret-id myapp-dev-database-url \
  --secret-string "postgresql://user:pass@host:5432/dbname"
```

### Q: GitHub Actions以外のCI/CD（CircleCI, GitLab CI等）を使いたい
**A**: IAMモジュールの `enable_github_oidc = false` に設定し、各CI/CDサービス用のIAMロールを別途作成してください。

---

## 🏗️ アーキテクチャ

```
┌─────────────┐
│   Internet  │
└──────┬──────┘
       │
       ▼
┌─────────────────────────────────────────┐
│  Application Load Balancer (ALB)        │
│  - SSL Termination (ACM)                │
│  - Health Check                         │
└──────┬──────────────────────────────────┘
       │
       ▼
┌─────────────────────────────────────────┐
│  ECS Fargate (Private Subnet)           │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐ │
│  │ Task 1  │  │ Task 2  │  │ Task N  │ │
│  └─────────┘  └─────────┘  └─────────┘ │
│  - Auto Scaling (CPU based)             │
└──┬──────────────────────┬───────────────┘
   │                      │
   ▼                      ▼
┌──────────┐      ┌──────────────┐
│ Secrets  │      │ Cloudflare   │
│ Manager  │      │ R2 (S3 API)  │
└──────────┘      └──────────────┘

GitHub Actions (OIDC)
   │
   └──> AWS IAM Role ──> ECR Push / ECS Deploy
```

---

## 🔧 コード改善提案

### 推奨される追加機能

現在のテンプレートに以下を追加することで、さらに堅牢な構成になります：

#### 1. **VPC Endpoints の追加（コスト削減）**

NAT Gatewayのデータ転送料を削減できます：

```hcl
# terraform/modules/networking/main.tf に追加
resource "aws_vpc_endpoint" "s3" {
  vpc_id       = aws_vpc.main.id
  service_name = "com.amazonaws.${var.aws_region}.s3"
}

resource "aws_vpc_endpoint" "ecr_api" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.ecr.api"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoint.id]
}
```

#### 2. **Container Insights の有効化**

ECSの詳細なメトリクスを取得：

```hcl
# terraform/modules/ecs/main.tf
resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster-${var.env_name}"

  setting {
    name  = "containerInsights"
    value = "enabled"  # ← 追加
  }
}
```

#### 3. **CloudWatch Alarms の追加**

本番環境で必須のアラート設定：

```hcl
resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.project_name}-cpu-high-${var.env_name}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "CPU使用率が80%を超えた"

  dimensions = {
    ClusterName = aws_ecs_cluster.main.name
    ServiceName = aws_ecs_service.main.name
  }
}
```

#### 4. **WAF の追加（セキュリティ強化）**

本番環境のALBにWAFを追加：

```hcl
resource "aws_wafv2_web_acl" "main" {
  name  = "${var.project_name}-waf-${var.env_name}"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  rule {
    name     = "RateLimitRule"
    priority = 1

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = 2000
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "RateLimitRule"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "WAF"
    sampled_requests_enabled   = true
  }
}
```

---

## 📝 ライセンス

MIT License

---

## 🙋 サポート

- 💬 質問がある場合: [Issueを作成](../../issues/new)
- 🐛 バグを発見: [バグレポート](../../issues/new?template=bug_report.md)
- 💡 機能リクエスト: [Issueで提案](../../issues/new)
- 🔀 コード貢献: [CONTRIBUTING.md](./CONTRIBUTING.md) を参照

Pull Request を歓迎します！

---

## 📚 このテンプレートを使ったプロジェクト例

このテンプレートを使用している場合、PRでリンクを追加してください：

- (あなたのプロジェクトをここに追加)

---

## 🤝 謝辞

このテンプレートは以下を参考にしています：

- [Terraform AWS Modules](https://github.com/terraform-aws-modules)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)
- [ECS Best Practices Guide](https://docs.aws.amazon.com/AmazonECS/latest/bestpracticesguide/intro.html)
