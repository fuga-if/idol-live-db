#!/usr/bin/env bash
# 変更した data/ の JSON だけを apply_data.py --check で検証する。
# リポジトリ全体の --check は保留中の他の投稿の不備でも落ちるため、ファイルごとに --only で絞る。
source "$(dirname "$0")/lib.sh"
use_devshell . uv python3 || { echo "FAIL: uv が無く、nix も無い" >&2; exit 1; }

files=$(changed_files '^data/[^_][^/]*/[^/]+\.json$' | grep -v '/_template\.json$' || true)
[ -n "$files" ] || { echo "検証対象の data/ JSON なし"; exit 0; }

status=0
while IFS= read -r f; do
  [ -f "$f" ] || continue   # 削除・_applied への移動は対象外
  echo "== $f"
  uv run --frozen python tools/apply_data.py --check --only "$f" || status=1
done <<< "$files"
exit $status
