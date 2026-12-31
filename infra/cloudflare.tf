# Cloudflare のリソース (issue #538)。
#
# Worker のコードとそのデプロイ、カスタムドメインは wrangler の管理のまま残す
# (imas-live-api / imas-data-api / web の wrangler.jsonc)。両方で管理すると、
# 片方の変更をもう片方が上書きするため。ここで扱うのは Worker が使うリソースだけ。
#
# どれも本番のデータを持つので、作り直し・削除を prevent_destroy で止める。
# 名前や jurisdiction のように変えると作り直しになる属性は、変えないこと。

# imas-live-api の DB (binding: DB)
resource "cloudflare_d1_database" "live" {
  account_id = var.cloudflare_account_id
  name       = "imas-live-db"

  lifecycle {
    prevent_destroy = true
  }
}

# マスターデータ (imas-live-api の MASTER_DB、imas-data-api の DB)
resource "cloudflare_d1_database" "master" {
  account_id = var.cloudflare_account_id
  name       = "imas-master-db"

  lifecycle {
    prevent_destroy = true
  }
}

# ノートの画像 (imas-live-api の NOTE_IMAGES)
resource "cloudflare_r2_bucket" "note_images" {
  account_id   = var.cloudflare_account_id
  name         = "imas-note-images"
  jurisdiction = "default"

  lifecycle {
    prevent_destroy = true
    # location は作成時にだけ効く値で、既存のバケットの値は分からない。
    # 差分で作り直しにならないよう無視する。
    ignore_changes = [location]
  }
}
