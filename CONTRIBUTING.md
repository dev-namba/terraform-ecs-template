# Contributing Guide

このプロジェクトへの貢献方法を説明します。

## 🐛 バグ報告

バグを見つけた場合は、以下の情報を含めてIssueを作成してください：

- 問題の概要
- 再現手順
- 期待される動作
- 実際の動作
- 環境（OS, Terraform/AWS CLI バージョン）

## 💡 機能リクエスト

新機能の提案は大歓迎です：

1. Issueを作成して議論
2. フィードバックを待つ
3. 承認されたらPRを作成

## 🔀 Pull Request の流れ

### 1. フォーク & クローン

```bash
git clone https://github.com/your-username/terraform-ecs-template.git
cd terraform-ecs-template
```

### 2. ブランチ作成

```bash
git checkout -b feature/awesome-feature
```

ブランチ命名規則：
- `feature/xxx`: 新機能
- `fix/xxx`: バグ修正
- `docs/xxx`: ドキュメント
- `refactor/xxx`: リファクタリング

### 3. 変更を加える

```bash
# コード変更

# フォーマット
make fmt

# またはTerraformコマンド直接実行
terraform fmt -recursive
```

### 4. テスト

```bash
cd terraform/environments/dev
terraform init
terraform validate
terraform plan
```

### 5. コミット

```bash
git add .
git commit -m "feat: add awesome feature"
```

コミットメッセージ規約（Conventional Commits）：
- `feat:` 新機能
- `fix:` バグ修正
- `docs:` ドキュメント
- `refactor:` リファクタリング
- `test:` テスト追加
- `chore:` その他

### 6. プッシュ & PR作成

```bash
git push origin feature/awesome-feature
```

GitHubでPull Requestを作成。

## 📝 コーディング規約

### Terraform

- `terraform fmt` で自動フォーマット
- 変数には必ず `description` を付ける
- モジュールは再利用可能に設計
- ハードコードは避け、変数化

### コメント

```hcl
# --------------------------------------------------
# セクション名
# --------------------------------------------------
# 簡潔な説明（初心者にもわかりやすく）

resource "aws_xxx" "main" {
  # 設定項目の説明（必要に応じて）
  name = "example"
}
```

### 命名規則

- リソース名: `project_name-resource_type-env_name`
- 変数名: スネークケース `vpc_cidr`
- タグ: パスカルケース `Environment`, `Project`

## ✅ レビュー基準

PRは以下を満たす必要があります：

- [ ] `terraform fmt` 済み
- [ ] `terraform validate` が成功
- [ ] 破壊的変更の場合、マイグレーション手順を記載
- [ ] ドキュメント更新（必要に応じて）
- [ ] テスト環境で動作確認

## 🚀 リリースプロセス

1. `main` ブランチへのマージ後、自動デプロイ（開発環境）
2. 本番環境は手動承認後にデプロイ

## 📚 参考資料

- [Terraform Best Practices](https://www.terraform-best-practices.com/)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)

## 💬 質問・相談

- Issueで質問を投稿
- Discussionsで議論

---

貢献いただきありがとうございます！
