#!/bin/bash
# imas-core (Rust) を iOS xcframework + Android jniLibs + 両言語バインディングにビルドする。
#
# 生成物 (すべて git 管理外・ビルド時に再生成):
#   build/imas-core/ImasCore.xcframework          … iOS リンク対象
#   build/imas-core/swift/imas_core.swift          … Swift バインディング (XcodeGen が sources に含める)
#   ImasLiveDB-Android/app/src/main/jniLibs/<abi>/libimas_core.so
#   ImasLiveDB-Android/app/src/main/kotlin/uniffi/imas_core/imas_core.kt … Kotlin バインディング
#
# 前提: rustup (targets: aarch64-apple-ios{,-sim}, {aarch64,x86_64}-linux-android), cargo-ndk, NDK
#
# --ios-only:     iOS 側の生成物だけ作る (Android NDK が要らない)。
# --ios-sim-only: iOS のシミュレータ向けだけ (実機向けのスライスを作らない。CI のテスト用)。
# --android-only: Android 側の生成物だけ作る (Xcode が要らないので Linux でも回る)。
#
#   CI をこの 2 つに割るため。どちらの CI も生成物が git 管理外なのでコアのビルドが
#   要るが、iOS の runner に NDK を入れるのも Linux で xcframework を作ろうとするのも
#   無駄 (というより後者は不可能)。
set -euo pipefail
cd "$(dirname "$0")/.."  # リポジトリルート
# rustup の env は入れ方によって無い (GitHub の macOS runner は 2026-10 から置いていない)。
# あれば読み、無ければ PATH にある cargo をそのまま使う。
if [ -f "$HOME/.cargo/env" ]; then source "$HOME/.cargo/env"; fi
command -v cargo >/dev/null || { echo "cargo が見つかりません" >&2; exit 1; }

CRATE=imas-core
OUT=build/imas-core
ANDROID_APP=ImasLiveDB-Android/app

DO_IOS=1
DO_IOS_DEVICE=1
DO_ANDROID=1
for arg in "$@"; do
  case "$arg" in
    --ios-only)     DO_ANDROID=0 ;;
    --ios-sim-only) DO_ANDROID=0; DO_IOS_DEVICE=0 ;;
    --android-only) DO_IOS=0 ;;
    *) echo "不明な引数: $arg (使えるのは --ios-only / --ios-sim-only / --android-only)" >&2; exit 2 ;;
  esac
done

# バインディング生成に使う host cdylib の拡張子。macOS は .dylib、Linux は .so。
# ここを決め打ちにしていたせいで Linux の CI では動かなかった。
case "$(uname -s)" in
  Darwin) HOST_EXT=dylib ;;
  *)      HOST_EXT=so ;;
esac

# NDK の所在を自動解決 (未設定時)。sdk.dir は Android 側 local.properties と同じ既定を辿る
if [[ $DO_ANDROID -eq 1 && -z "${ANDROID_NDK_HOME:-}" ]]; then
  for sdk in "${ANDROID_HOME:-}" /opt/homebrew/share/android-commandlinetools "$HOME/Library/Android/sdk"; do
    [[ -d "$sdk/ndk" ]] || continue
    ANDROID_NDK_HOME="$sdk/ndk/$(ls "$sdk/ndk" | sort -V | tail -1)"
    export ANDROID_NDK_HOME
    break
  done
fi
if [[ $DO_ANDROID -eq 1 ]]; then
  [[ -d "${ANDROID_NDK_HOME:-}" ]] || { echo "NDK が見つからない。ANDROID_NDK_HOME を設定するか sdkmanager 'ndk;27.2.12479018' を実行" >&2; exit 1; }
fi

# ディレクトリを中身ごと消す。`rm -rf` を使わないのは、環境によってはブロックされていて
# **黙って残る**ため (実際それで古い xcframework を掴んだ)。chmod + find なら同じ結果になる。
remove_dir() {
  [[ -d "$1" ]] || return 0
  chmod -R u+w "$1"
  find "$1" -delete
}

# 成果物の置き場所は cargo に訊く。`$CRATE/target` と決め打ちすると、CARGO_TARGET_DIR や
# 別の場所への共有で target が移ったとき、古い成果物を黙って読む。
TARGET_DIR=$(cargo metadata --locked --format-version 1 --no-deps --manifest-path $CRATE/Cargo.toml |
  sed -n 's/.*"target_directory":"\([^"]*\)".*/\1/p')
[[ -n "$TARGET_DIR" ]] || { echo "cargo metadata から target_directory を読めない" >&2; exit 1; }

# host の cdylib はバインディングを読み出すためだけに使うので、iOS だけなら dev で作る
# (release は codegen-units=1 で 1 回 50 秒前後かかる。dev は差分コンパイルが効いて数秒)。
# Android を作るときは release のまま: JVM テストが target/release のホスト dylib を
# jna.library.path で読む (app/build.gradle.kts) ので、そこを古いまま残さないため。
if [[ $DO_ANDROID -eq 1 ]]; then
  HOST_PROFILE=release; HOST_PROFILE_DIR=release
else
  HOST_PROFILE=dev; HOST_PROFILE_DIR=debug
fi

echo "==> host ビルド (バインディング生成用 cdylib, $HOST_PROFILE)"
# 下の bindgen の bin と同じ feature で作る (feature が違うと cargo run がライブラリを作り直す)。
cargo build --locked --manifest-path $CRATE/Cargo.toml --profile $HOST_PROFILE --features bindgen
HOST_DYLIB=$TARGET_DIR/$HOST_PROFILE_DIR/libimas_core.$HOST_EXT

echo "==> バインディング生成 (Swift + Kotlin)"
# uniffi-bindgen は cwd の Cargo.toml から crate 情報を引くため crate 内から実行する
if [[ $DO_IOS -eq 1 ]]; then
  # 掃除は再生成する側だけ。ここを無条件にしていたので --android-only が
  # iOS のバインディングを消して、Xcode ビルドが出来ない状態にしていた。
  remove_dir $OUT/swift
  remove_dir $OUT/headers
  mkdir -p $OUT/swift $OUT/headers
  (cd $CRATE && cargo run --locked --profile $HOST_PROFILE --features bindgen --bin uniffi-bindgen -- \
    generate --library "$HOST_DYLIB" --language swift --out-dir ../$OUT/swift)
fi
if [[ $DO_ANDROID -eq 1 ]]; then
  (cd $CRATE && cargo run --locked --profile $HOST_PROFILE --features bindgen --bin uniffi-bindgen -- \
    generate --library "$HOST_DYLIB" --language kotlin --out-dir ../$ANDROID_APP/src/main/kotlin)
fi
if [[ $DO_IOS -eq 1 ]]; then
# ヘッダと modulemap は xcframework 側に同梱する (Swift ファイルだけ sources に残す)
mv $OUT/swift/imas_coreFFI.h $OUT/headers/
mv $OUT/swift/imas_coreFFI.modulemap $OUT/headers/module.modulemap

echo "==> iOS ビルド (device + simulator)"
# シミュレータは arm64 だけ。x86_64 (Intel Mac のシミュレータ) は手元も CI も使わないので
# 作らない (1 ターゲット 50 秒〜2 分かかっていた)。アプリ側は project.yml の
# EXCLUDED_ARCHS でシミュレータの x86_64 を外してあり、Release をシミュレータで作っても
# x86_64 を探しに来ない。
# iOS 向けは apple/Cargo.toml で作る (rusqlite を iOS 17 の system SQLite に合わせて
# 古い版に留めるため。理由は apple/Cargo.toml の頭)。ソースは同じ src/。
# 置き場は親と同じ target にする (ビルド出力を 1 か所に保つ。iOS のトリプルは親では作らない)。
SLICES=(ios-arm64-simulator)
LIBS=(-library $TARGET_DIR/aarch64-apple-ios-sim/release/libimas_core.a -headers $OUT/headers)
if [[ $DO_IOS_DEVICE -eq 1 ]]; then
  cargo build --locked --manifest-path $CRATE/apple/Cargo.toml --target-dir "$TARGET_DIR" --release --target aarch64-apple-ios
  SLICES+=(ios-arm64)
  LIBS+=(-library $TARGET_DIR/aarch64-apple-ios/release/libimas_core.a -headers $OUT/headers)
fi
cargo build --locked --manifest-path $CRATE/apple/Cargo.toml --target-dir "$TARGET_DIR" --release --target aarch64-apple-ios-sim

echo "==> xcframework 作成"
# 既存を消してから作る。`xcodebuild -create-xcframework` は上書きせず
# 「同名の項目が既にあります」で止まるが、**そのとき終了コードは 0**。
# つまり消し損ねると、古い xcframework が残ったまま「成功」に見える
# (コアを直したのにアプリに反映されない、という形で後から効いてくる)。
remove_dir $OUT/ImasCore.xcframework
xcodebuild -create-xcframework "${LIBS[@]}" \
  -output $OUT/ImasCore.xcframework

# 終了コードが当てにならないので、出来上がりを自分で確かめる。
for slice in "${SLICES[@]}"; do
  if [[ ! -f $OUT/ImasCore.xcframework/$slice/libimas_core.a ]]; then
    echo "xcframework の $slice が作られていない" >&2
    exit 1
  fi
done
fi

if [[ $DO_ANDROID -eq 1 ]]; then
  echo "==> Android ビルド (arm64-v8a + x86_64)"
  (cd $CRATE && cargo ndk \
    -t arm64-v8a -t x86_64 \
    -o ../$ANDROID_APP/src/main/jniLibs \
    build --locked --release)
fi

echo "==> 完了 ($([[ $DO_IOS -eq 1 ]] && echo -n "iOS ")$([[ $DO_ANDROID -eq 1 ]] && echo -n "Android"))"
