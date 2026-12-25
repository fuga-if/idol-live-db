#!/bin/bash
# 画面の待ちを測るビルドを作る (docs/perf/SCREEN-SPEED.md)。
#   bash tools/perf/build.sh          計測用 (PERF_MEASURE。本番へ書き込まない)
#   bash tools/perf/build.sh --plain  計測のあと端末に入れ直す普通の Release
# 前提: imas-core/build.sh --ios-only と xcodegen generate が済んでいること。
set -euo pipefail
cd "$(dirname "$0")/../.."
DD="$HOME/Library/Caches/imas-live-db/DerivedData"
# 単体テストは testability が要り Release で組めないので、UI テストだけのスキームを手元に作る。
python3 - <<'PY'
import xml.etree.ElementTree as E
d = "ImasLiveDB.xcodeproj/xcshareddata/xcschemes/"
t = E.parse(d + "ImasLiveDB.xcscheme")
for parent in list(t.iter()):
    for child in list(parent):
        if child.tag in ("TestableReference", "BuildActionEntry"):
            ref = child.find("BuildableReference")
            if ref is not None and ref.get("BlueprintName") == "ImasLiveDBTests":
                parent.remove(child)
t.write(d + "PerfMeasure.xcscheme", encoding="UTF-8", xml_declaration=True)
PY
FLAGS='$(inherited) PERF_MEASURE'
ACTION=build-for-testing
if [ "${1:-}" = "--plain" ]; then FLAGS='$(inherited)'; ACTION=build; fi
xcodebuild $ACTION -project ImasLiveDB.xcodeproj -scheme PerfMeasure -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$DD" -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="${PERF_BUILD_NUMBER:?端末に入っているビルド番号を渡す}" \
  SWIFT_ACTIVE_COMPILATION_CONDITIONS="$FLAGS"
