#!/usr/bin/env bash
# Worker (imas-live-api) の型検査とテスト (worker-guard の主要部分)。
source "$(dirname "$0")/lib.sh"
use_devshell . node npm || { echo "FAIL: node が無く、nix も無い" >&2; exit 1; }
require_cargo   # npm ci / test が wasm を cargo でビルドする
cd imas-live-api
[ -d node_modules ] || npm ci
npm run typecheck
npm test
