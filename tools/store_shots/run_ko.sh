#!/usr/bin/env bash
# 韓国語のストア画像に使う画面を、シミュレータで撮る。
#
#   tools/store_shots/run_ko.sh <画像の保存先>
#
# 先に、コアのビルド・同梱 DB・GoogleService-Info.plist・xcodegen generate を済ませておく。
# 撮影専用のシミュレータ「ImasStoreShots」を作って使い、終わったら閉じて消す。
# すでにあるシミュレータと、つないである iPhone には触らない。
# 歌唱表の撮り直し: RETAKE=singing を渡すと、歌唱表だけを韓国語 (保存先/ko) と日本語 (保存先/ja) で撮る。
#   RETAKE=setlist なら韓国語のセトリだけ (保存先/ko)、RETAKE=singing+setlist なら両方を撮る。
# 1 画面の撮り直し: ONLY=test2Setlist KEEP_SIM=1 のように渡すと、その画面だけ撮り、シミュレータを残す。
set -euo pipefail

cd "$(dirname "$0")/../.."
OUT="${1:?画像の保存先を渡してください}"
case "${RETAKE:-}" in ""|singing|setlist|singing+setlist) ;; *) echo "RETAKE に渡せるのは singing / setlist / singing+setlist" >&2; exit 1 ;; esac
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
APP_ID=com.fugaif.ImasLiveDB
NAME=ImasStoreShots
# DerivedData は作業場ごとに分けない (tools/link_shared_build_dirs.sh)。ほかのビルドとぶつかって落ちたら、待って回し直す。
DERIVED="${IMAS_SHARED_BUILD_ROOT:-$HOME/Library/Caches/imas-live-db}/DerivedData"
SIGN=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER=)

UDID="$(xcrun simctl list devices available --json | python3 -c '
import json, sys
print(next((d["udid"] for ds in json.load(sys.stdin)["devices"].values() for d in ds if d["name"] == sys.argv[1]), ""))' "$NAME")"
if [ -z "$UDID" ]; then
  # 1320×2868 の画面を持つ機種 (6.9 インチ)。
  for TYPE in iPhone-17-Pro-Max iPhone-16-Pro-Max; do
    UDID="$(xcrun simctl create "$NAME" "com.apple.CoreSimulator.SimDeviceType.$TYPE" 2>/dev/null)" && break || UDID=""
  done
fi
[ -n "$UDID" ] || { echo "6.9 インチのシミュレータを作れませんでした" >&2; exit 1; }

cleanup() {
  xcrun simctl shutdown "$UDID" 2>/dev/null || true
  if [ -z "${KEEP_SIM:-}" ]; then xcrun simctl delete "$UDID" || true; fi
}
trap cleanup EXIT

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl ui "$UDID" appearance light
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 \
  --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4

xcodebuild build-for-testing -scheme ImasLiveDB -destination "id=$UDID" -derivedDataPath "$DERIVED" \
  COMPILER_INDEX_STORE_ENABLE=NO "${SIGN[@]}" > "$OUT/build.log" 2>&1 \
  || { grep -nE "error:" "$OUT/build.log" | sort -u | tail -40; exit 1; }

# 1 回起動して DB を作らせ、止めてから見本の記録を入れる。
xcrun simctl install "$UDID" "$DERIVED/Build/Products/Debug-iphonesimulator/ImasLiveDB.app"
SIMCTL_CHILD_SCREENSHOT_MODE=1 xcrun simctl launch "$UDID" "$APP_ID" -AppleLanguages "(ko)" -AppleLocale ko_KR
sleep "${FIRST_LAUNCH_SECONDS:-60}"
xcrun simctl terminate "$UDID" "$APP_ID" || true
DATA="$(xcrun simctl get_app_container "$UDID" "$APP_ID" data)"
python3 tools/store_shots/seed_ko.py "$DATA/Documents/master.sqlite" "$OUT/tier.hex"

TARGET=ImasLiveDBUITests/StoreShotsUITests
STATUS=0

# shoot <言語> <保存先> [テストの名前...]  名前が無ければ 9 画面すべて。
shoot() {
  local lang="$1" dir="$2" only=() name code=0
  shift 2
  for name in "$@"; do only+=("-only-testing:$TARGET/$name"); done
  [ "${#only[@]}" -gt 0 ] || only=("-only-testing:$TARGET")
  mkdir -p "$dir"
  rm -rf "$dir/result.xcresult"
  TEST_RUNNER_STORE_SHOTS_DIR="$dir" TEST_RUNNER_STORE_SHOTS_LANG="$lang" \
    TEST_RUNNER_STORE_SHOTS_TIER_HEX="$(cat "$OUT/tier.hex")" \
    xcodebuild test-without-building -scheme ImasLiveDB -destination "id=$UDID" -derivedDataPath "$DERIVED" \
    -parallel-testing-enabled NO "${only[@]}" -resultBundlePath "$dir/result.xcresult" \
    "${SIGN[@]}" > "$dir/test.log" 2>&1 || code=$?
  [ "$code" -eq 0 ] || STATUS="$code"
  echo "== $lang: $dir"
  grep -E "Test Case .* (passed|failed|skipped)|error:" "$dir/test.log" | sort -u || true
  for name in "$dir"/*.png; do
    [ -e "$name" ] || continue
    sips -g pixelWidth -g pixelHeight "$name" | awk -v n="$(basename "$name")" '/pixel/ {s = s " " $2} END {print n s}'
  done
}

case "${RETAKE:-}" in
  setlist)
    shoot ko "$OUT/ko" test2Setlist
    ;;
  singing*)
    if [ "$RETAKE" = singing ]; then shoot ko "$OUT/ko" test3SingingTable
    else shoot ko "$OUT/ko" test2Setlist test3SingingTable; fi
    shoot ja "$OUT/ja" test3SingingTable
    ;;
  "")
    if [ -n "${ONLY:-}" ]; then shoot ko "$OUT" "$ONLY"; else shoot ko "$OUT"; fi
    ;;
esac
exit "$STATUS"
