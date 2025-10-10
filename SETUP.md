# 🚀 セットアップガイド

このテンプレートを使って新規プロジェクトを立ち上げる手順です。

## ✅ 前提条件

以下のツールがインストールされていることを確認してください：

```bash
# Terraform
terraform version  # v1.10以上

# AWS CLI
aws --version  # v2.x

# Docker
docker --version

# jq (JSONパーサー)
jq --version
```

## 📝 ステップ1: リポジトリの作成

### GitHubテンプレートから作成

1. このリポジトリのページで「Use this template」をクリック
2. 新しいリポジトリ名を入力（例: `my-app-infrastructure`）
3. 「Create repository from template」をクリック

### ローカルにクローン

```bash
git clone https://github.com/your-org/my-app-infrastructure.git
cd my-app-infrastructure
```

## 🔧 ステップ2: プロジェクト名の変更

プロジェクト全体で使われる `myapp` を自分のプロジェクト名に置換します。

```bash
# macOS
find . -type f \( -name "*.tf" -o -name "*.tfvars.example" -o -name "*.yml" -o -name "*.md" \) -exec sed -i '' 's/myapp/your-project-name/g' {} +

# Linux (GNU sed)
find . -type f \( -name "*.tf" -o -name "*.tfvars.example" -o -name "*.yml" -o -name "*.md" \) -exec sed -i 's/myapp/your-project-name/g' {} +
```

## 🔑 ステップ3: AWS認証情報の設定

```bash
# AWS CLIの設定
aws configure

# 確認
aws sts get-caller-identity
```

## 📋 ステップ4: 設定ファイルの作成

### 開発環境

```bash
cd terraform/environments/dev

# テンプレートをコピー
cp terraform.tfvars.example terraform.tfvars

# 編集
vim terraform.tfvars
```

**必須変更項目**:
- `aws_account_id`: AWSアカウントID
- `github_org`: GitHubユーザー名または組織名
- `github_repositories`: リポジトリ名

### AWSアカウントIDの確認

```bash
aws sts get-caller-identity --query Account --output text
```

## 🪣 ステップ5: Terraform State用S3バケットの作成

```bash
# 開発環境用
aws s3api create-bucket \
  --bucket your-project-terraform-state-dev \
  --region ap-northeast-1 \
  --create-bucket-configuration LocationConstraint=ap-northeast-1

# バージョニング有効化
aws s3api put-bucket-versioning \
  --bucket your-project-terraform-state-dev \
  --versioning-configuration Status=Enabled

# 暗号化有効化
aws s3api put-bucket-encryption \
  --bucket your-project-terraform-state-dev \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "AES256"
      }
    }]
  }'
```

### main.tfのバケット名を更新

```bash
vim terraform/environments/dev/main.tf
```

```hcl
backend "s3" {
  bucket = "your-project-terraform-state-dev"  # ← 変更
  # ...
}
```

## 🐳 ステップ6: 初回デプロイ（開発環境）

### 6-1: ECRリポジトリのみ作成

```bash
cd terraform/environments/dev

terraform init
terraform apply -target=module.ecr
```

### 6-2: ダミーイメージをプッシュ

```bash
# ECR URLを取得
ECR_URL=$(terraform output -json ecr_repository_urls | jq -r '.api')
echo $ECR_URL

# ECRにログイン
aws ecr get-login-password --region ap-northeast-1 | \
  docker login --username AWS --password-stdin $(echo $ECR_URL | cut -d'/' -f1)

# ダミーイメージ（nginx）をpush
docker pull nginx:alpine
docker tag nginx:alpine $ECR_URL:latest
docker push $ECR_URL:latest
```

### 6-3: terraform.tfvarsを更新

```bash
vim terraform.tfvars
```

```hcl
# container_image の値を実際のECR URLに変更
container_image = "123456789012.dkr.ecr.ap-northeast-1.amazonaws.com/your-project-api-dev:latest"
```

### 6-4: 全体をデプロイ

```bash
terraform plan
terraform apply
```

デプロイには5〜10分かかります。

### 6-5: デプロイ確認

```bash
# ALB URLを取得
terraform output alb_url

# 動作確認（nginxなので404が返る）
curl $(terraform output -raw alb_url)

# ECSタスクの確認
CLUSTER=$(terraform output -raw cluster_name)
aws ecs list-tasks --cluster $CLUSTER --region ap-northeast-1
```

## 🔐 ステップ7: GitHub Actionsの設定

### IAMロールARNを取得

```bash
terraform output github_actions_role_arn
```

### GitHubにシークレット登録

1. GitHubリポジトリで **Settings** > **Secrets and variables** > **Actions**
2. **New repository secret** をクリック
3. 以下を追加：
   - Name: `AWS_ROLE_ARN_DEV`
   - Value: `arn:aws:iam::123456789012:role/your-project-github-actions-dev`

> **📝 重要**: このテンプレートはGitHub Template Repository対応です。
> - テンプレートリポジトリでSecretが未設定の場合: ワークフローは正常に動作し、デプロイのみスキップされます
> - Fork/クローン後にSecretを設定: 自動デプロイが有効になります
> - これにより、テンプレートリポジトリでの意図しないデプロイを防ぎます

## ✅ ステップ8: CI/CDの動作確認

```bash
# テストブランチ作成
git checkout -b feature/test-cicd

# ダミーコミット
touch test.txt
git add test.txt
git commit -m "Test CI/CD"

# プッシュ
git push origin feature/test-cicd
```

GitHubでPRを作成し、**Actions**タブで `terraform plan` が実行されることを確認。

## 🏭 本番環境のセットアップ

本番環境は[README.md](./README.md)の「本番環境の初回セットアップ」セクションを参照してください。

## 🎯 次のステップ

- [ ] アプリケーションコードをECRにプッシュ
- [ ] Secrets Managerに機密情報を登録
- [ ] ドメイン設定（本番環境）
- [ ] CloudWatch Alarmsの設定
- [ ] バックアップ戦略の検討

## 💡 トラブルシューティング

問題が発生した場合は[README.md](./README.md#-トラブルシューティング)のトラブルシューティングセクションを参照してください。
