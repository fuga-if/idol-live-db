#!/usr/bin/env bash
# iOS アプリのビルド。macOS 以外では SKIP し、PR の ios-guard に任せる。
source "$(dirname "$0")/lib.sh"

[ "$(uname -s)" = "Darwin" ] || skip "macOS 以外では iOS をビルドできない"
# xcodegen / uv / sqlite3 はルートの flake.nix の devShell にある (xcodebuild は Xcode 本体)
use_devshell . xcodegen uv sqlite3 || true
for c in xcodegen xcodebuild cargo uv sqlite3; do
  command -v "$c" >/dev/null || { echo "FAIL: $c が見つからない" >&2; exit 1; }
done

bash imas-core/build.sh --ios-only
[ -f ImasLiveDB/Resources/master.sqlite ] || PYTHON="uv run --frozen python" bash tools/build_db.sh

# CI と同じく、Firebase の設定が無ければ仮の plist を置く (.gitignore 済み)
PLIST=ImasLiveDB/Resources/GoogleService-Info.plist
if [ ! -f "$PLIST" ]; then
  cat > "$PLIST" <<'PLISTEOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>API_KEY</key><string>ci-placeholder</string>
  <key>GCM_SENDER_ID</key><string>000000000000</string>
  <key>BUNDLE_ID</key><string>com.fugaif.ImasLiveDB</string>
  <key>PROJECT_ID</key><string>ci-placeholder</string>
  <key>GOOGLE_APP_ID</key><string>1:000000000000:ios:0000000000000000</string>
  <key>IS_ANALYTICS_ENABLED</key><false/>
</dict>
</plist>
PLISTEOF
fi

xcodegen generate
set -o pipefail
xcodebuild build \
  -scheme ImasLiveDB \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  -quiet
