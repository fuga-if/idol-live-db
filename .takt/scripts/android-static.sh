#!/usr/bin/env bash
# Compose のローカル関数参照の検査 (android-guard の先頭と同じ)。JDK 不要。
source "$(dirname "$0")/lib.sh"
bash tools/check_compose_local_fn_refs.sh
