# machine check スクリプトの共通処理。source して使う。
set -euo pipefail

ROOT="${TAKT_MACHINE_CHECK_REPOSITORY_ROOT:-$(git rev-parse --show-toplevel)}"
SCRIPT="$(realpath "$0")"
cd "$ROOT"

# タスク差分のうち、引数の正規表現に一致するファイルを 1 行ずつ出す。
# takt から呼ばれていないとき (手で実行したとき) は origin/develop との差分を使う。
changed_files() {
  local pattern="$1"
  if [ -n "${TAKT_MACHINE_CHECK_INPUT:-}" ] && [ -f "$TAKT_MACHINE_CHECK_INPUT" ]; then
    python3 -I -c 'import json,sys; [print(f) for f in json.load(open(sys.argv[1]))["changed_files"]]' \
      "$TAKT_MACHINE_CHECK_INPUT"
  else
    git diff --name-only origin/develop...HEAD
    git ls-files --others --exclude-standard
    git diff --name-only
  fi | grep -E "$pattern" | sort -u || true
}

# 検証できない環境では止めずに SKIP を出す。確認は PR の CI に任せる。
skip() {
  echo "SKIP: $*"
  echo "SKIP: この検査は PR の CI で確認する"
  exit 0
}

# 必要なツールが PATH に無ければ、<dir>/flake.nix の devShell に入ってこのスクリプトを実行し直す。
#   use_devshell <flake のあるディレクトリ (リポジトリ相対)> <必要なコマンド...>
#
# devShell はディレクトリごとに分かれている (ルートは node / uv / swift、ImasLiveDB-Android は JDK / Android SDK)。
# .envrc もディレクトリごとなので、ルートで direnv が効いていても Android の道具は入らない。
# devShell の shellHook は $(pwd) を使う (GRADLE_USER_HOME など) ので、そのディレクトリに移ってから入る。
use_devshell() {
  local dir="$1"; shift
  local missing=()
  for t in "$@"; do command -v "$t" >/dev/null || missing+=("$t"); done
  [ ${#missing[@]} -eq 0 ] && return 0

  local marker="TAKT_DEVSHELL_$(printf '%s' "$dir" | tr -c 'A-Za-z0-9' '_')"
  if [ -n "${!marker:-}" ]; then
    echo "FAIL: $dir/flake.nix の devShell に入っても ${missing[*]} が見つからない" >&2
    exit 1
  fi
  command -v nix >/dev/null || return 1   # nix が無い環境は呼び出し側で扱う
  [ -f "$ROOT/$dir/flake.nix" ] || { echo "FAIL: $dir/flake.nix が無い" >&2; exit 1; }

  echo "${missing[*]} が無いので $dir/flake.nix の devShell に入って実行し直す"
  export "$marker=1"
  export TAKT_MACHINE_CHECK_REPOSITORY_ROOT="$ROOT"
  cd "$ROOT/$dir"
  exec nix develop "$ROOT/$dir" --command bash "$SCRIPT"
}

# cargo が実際に動くか確かめる。rustup に既定の toolchain が無いと、cargo はあっても動かない。
require_cargo() {
  if ! cargo --version >/dev/null 2>&1; then
    echo "FAIL: cargo が動かない。rustup なら 'rustup default stable' で既定の toolchain を設定する" >&2
    exit 1
  fi
}
