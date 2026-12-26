#!/usr/bin/env bash
# 共有コア (Rust) のテスト (core-guard の主要部分)。
source "$(dirname "$0")/lib.sh"
use_devshell . sqlite3 python3 || { echo "FAIL: sqlite3 が無く、nix も無い" >&2; exit 1; }
require_cargo
[ -f ImasLiveDB/Resources/master.sqlite ] || bash tools/build_db.sh
(cd imas-core && cargo test --locked)
