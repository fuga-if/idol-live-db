#!/usr/bin/env bash
# Android のビルドとユニットテスト。
# JDK / Android SDK は ImasLiveDB-Android/flake.nix の devShell から取る (ルートの devShell には無い)。
# 用意できない環境では SKIP し、PR の android-guard に任せる。
source "$(dirname "$0")/lib.sh"

use_devshell ImasLiveDB-Android java || skip "JDK が無く、nix も無い"
cd "$ROOT"
[ -n "${ANDROID_HOME:-}${ANDROID_SDK_ROOT:-}" ] || grep -q '^sdk.dir=' ImasLiveDB-Android/local.properties 2>/dev/null \
  || skip "Android SDK が見つからない (ANDROID_HOME / ANDROID_SDK_ROOT / local.properties の sdk.dir)"

# 共有コアの Android 向け成果物 (git 管理外)。takt の clone には最初は無い。
SO=ImasLiveDB-Android/app/src/main/jniLibs/x86_64/libimas_core.so
KT=ImasLiveDB-Android/app/src/main/kotlin/uniffi/imas_core/imas_core.kt
core_changed=$(changed_files '^imas-core/')

if [ -n "$core_changed" ] || [ ! -f "$SO" ] || [ ! -f "$KT" ]; then
  # build.sh --android-only は cargo-ndk と NDK を要る。Android の devShell には NDK が入っていない。
  ndk_found=""
  for sdk in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}"; do
    [ -n "$sdk" ] && { [ -d "$sdk/ndk" ] || [ -d "$sdk/ndk-bundle" ]; } && ndk_found=1
  done
  [ -n "${ANDROID_NDK_HOME:-}" ] && ndk_found=1
  if ! command -v cargo-ndk >/dev/null || [ -z "$ndk_found" ] || ! cargo --version >/dev/null 2>&1; then
    skip "共有コアの Android 向け成果物を作れない (cargo-ndk・NDK・動く cargo のどれかが無い)。Android の devShell には NDK が入っていない"
  fi
  bash imas-core/build.sh --android-only
fi

cd ImasLiveDB-Android
./gradlew --no-daemon assembleDebug test
