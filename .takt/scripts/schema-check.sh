#!/usr/bin/env bash
# CloudKit スキーマが「足すだけ」になっているかの検査 (schema-guard と同じ)。
source "$(dirname "$0")/lib.sh"
use_devshell . uv || { echo "FAIL: uv が無く、nix も無い" >&2; exit 1; }
git rev-parse --verify -q origin/develop >/dev/null || git fetch -q origin develop
uv run --frozen python tools/check_ckdb_schema.py --base origin/develop
