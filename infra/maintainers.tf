# メンテナ一覧 (issue #538)。
#
# メンテナ権限を申請するときは、ここに自分の GitHub ユーザー名を追加した PR を
# main ブランチに向けて作成してください。管理者が merge すると、
# GitHub Actions で apply され、リポジトリのコラボレーター (write) として招待されます。
#
# Cloudflare ダッシュボードの閲覧権限は、メールアドレスが必要なため管理者が手動で付与します。
locals {
  maintainers = [
    "Comamoca",
  ]
}

resource "github_repository_collaborator" "maintainer" {
  for_each = toset(local.maintainers)

  repository = var.github_repository
  username   = each.key
  permission = "push" # write
}
