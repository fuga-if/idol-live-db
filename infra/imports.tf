# 既存の Cloudflare リソースを state に取り込む (issue #538)。
# 初回の apply で取り込みが済んだら、このファイルは消してよい。
#
# ID は wrangler.jsonc に書かれているものと同じ。

import {
  to = cloudflare_d1_database.live
  id = "${var.cloudflare_account_id}/853e9879-df05-49f6-b215-e5ec1a6c0d6b"
}

import {
  to = cloudflare_d1_database.master
  id = "${var.cloudflare_account_id}/a75ba9d1-4c7c-46e6-9500-2cf519d5a023"
}

import {
  to = cloudflare_r2_bucket.note_images
  id = "${var.cloudflare_account_id}/imas-note-images/default"
}

# 既存のコラボレーター
import {
  to = github_repository_collaborator.maintainer["Comamoca"]
  id = "${var.github_repository}:Comamoca"
}
