.PHONY: fmt validate init-dev plan-dev apply-dev logs-dev tasks-dev init-prd plan-prd apply-prd help

# フォーマット
fmt:
	terraform fmt -recursive

# バリデーション
validate:
	cd terraform/environments/dev && terraform validate
	cd terraform/environments/prd && terraform validate

# 開発環境操作
init-dev:
	cd terraform/environments/dev && terraform init

plan-dev:
	cd terraform/environments/dev && terraform plan

apply-dev:
	cd terraform/environments/dev && terraform apply

destroy-dev:
	cd terraform/environments/dev && terraform destroy

# ログ確認
logs-dev:
	aws logs tail /ecs/myapp-dev --follow --region ap-northeast-1

# ECSタスク確認
tasks-dev:
	aws ecs list-tasks --cluster myapp-cluster-dev --region ap-northeast-1

# 本番環境操作
init-prd:
	cd terraform/environments/prd && terraform init

plan-prd:
	cd terraform/environments/prd && terraform plan

apply-prd:
	cd terraform/environments/prd && terraform apply

# ヘルプ
help:
	@echo "使用可能なコマンド:"
	@echo "  make fmt         - Terraformコードをフォーマット"
	@echo "  make validate    - Terraformコードを検証"
	@echo "  make init-dev    - 開発環境を初期化"
	@echo "  make plan-dev    - 開発環境のプランを表示"
	@echo "  make apply-dev   - 開発環境にデプロイ"
	@echo "  make logs-dev    - 開発環境のログを表示"
	@echo "  make tasks-dev   - 開発環境のタスク一覧"
	@echo "  make init-prd    - 本番環境を初期化"
	@echo "  make plan-prd    - 本番環境のプランを表示"
	@echo "  make apply-prd   - 本番環境にデプロイ"
