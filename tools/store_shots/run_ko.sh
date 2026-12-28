#!/usr/bin/env bash
# 韓国語のストア画像に使う画面を、シミュレータで撮る。
#
#   tools/store_shots/run_ko.sh <画像の保存先>
#
# 先に、コアのビルド・同梱 DB・GoogleService-Info.plist・xcodegen generate を済ませておく。
# 撮影専用のシミュレータ「ImasStoreShots」を作って使い、終わったら閉じて消す。
# すでにあるシミュレータと、つないである iPhone には触らない。
# 撮り直し: ONLY=test2Setlist KEEP_SIM=1 のように渡すと、その画面だけ撮り、シミュレータを残す。
set -euo pipefail

cd "$(dirname "$0")/../.."
OUT="${1:?画像の保存先を渡してください}"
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
if [ -n "${ONLY:-}" ]; then TARGET="$TARGET/$ONLY"; fi
rm -rf "$OUT/result.xcresult"
STATUS=0
TEST_RUNNER_STORE_SHOTS_DIR="$OUT" TEST_RUNNER_STORE_SHOTS_TIER_HEX="$(cat "$OUT/tier.hex")" \
  xcodebuild test-without-building -scheme ImasLiveDB -destination "id=$UDID" -derivedDataPath "$DERIVED" \
  -parallel-testing-enabled NO -only-testing:"$TARGET" -resultBundlePath "$OUT/result.xcresult" \
  "${SIGN[@]}" > "$OUT/test.log" 2>&1 || STATUS=$?
grep -E "Test Case .* (passed|failed|skipped)|error:" "$OUT/test.log" | sort -u || true
for f in "$OUT"/*.png; do
  sips -g pixelWidth -g pixelHeight "$f" | awk -v n="$(basename "$f")" '/pixel/ {s = s " " $2} END {print n s}'
done
exit "$STATUS"
