# Add project specific ProGuard rules here.
# By default, the flags in this file are appended to flags specified
# in /path/to/android-sdk/tools/proguard/proguard-android.txt

# ---- アプリ本体 ------------------------------------------------------------
#
# **アプリのパッケージを丸ごと残さない。** 以前は `-keep class com.fugaif.imaslivedb.** { *; }`
# でアプリの全コード (Kotlin 約 550 ファイル) を縮小・最適化・難読化から外していた。
# Google Play の「DEX コード最適化」要件 (2027-02-15〜。DEX 10MB 超のアプリは難読化・最適化・
# 縮小の各 25% 以上) で、パッケージ丸ごとの keep は名指しで「割合を下げる原因」とされている。
# (`models` / `database` パッケージ向けの規則もあったが、どちらのパッケージも今は無い。)
#
# 名前で引かれていて R8 から見えないものだけを、ここで名指しする:
#
# - Room は自前の consumer 規則 (`*_Impl` の生成クラス) を持つので不要。
# - Activity / Service / Receiver / ウィジェットの Receiver は Manifest から AAPT が規則を作る。
# - Gson はアプリのコードでは使っていない (Spotify SDK の中だけ。下で SDK ごと残している)。
# - kotlinx.serialization は使っていない。

# SDK の有無で実装を差し替える口。`Class.forName` で引くので消させない
# (`MusicKitBridge`)。消えると Apple Music の再生だけが静かに死ぬ。
-keep class com.fugaif.imaslivedb.player.RealMusicKitBridge { *; }

# Glance のボタンは `actionRunCallback<T>()` がクラス名を保存し、押されたときに名前から
# 作り直す。名前が変わると押しても何も起きない (落ちない)。
-keep class * implements androidx.glance.appwidget.action.ActionCallback { <init>(); }

# Coil
-dontwarn coil.**

# Media3 / ExoPlayer
-keep class androidx.media3.** { *; }
-dontwarn androidx.media3.**

# --- Rust コア (UniFFI + JNA) ------------------------------------------------
#
# JNA はネイティブ側から `Pointer.peer` などのフィールドを **フィールド ID で直接**
# 触る。R8 がこれを消したり名前を変えたりすると、実行時に
# `UnsatisfiedLinkError: Can't obtain peer field ID for class com.sun.jna.Pointer`
# で JNA の初期化ごと落ちる。
#
# 落ちても SnapshotStore は「SQL 経路のみで継続」に縮退するので**クラッシュしない**。
# そのぶん静かで、release ビルドだけコアが丸ごと死んでいても気付けない
# (あいまい検索・検索ハイライト・スナップショット経由の全クエリが無言で無効になる)。
# 実際に release の新規インストールで踏んで見つけた。
#
# 上の `-keep class com.fugaif.imaslivedb.** { *; }` はアプリのパッケージしか守らない。
# 生成バインディングは `uniffi.imas_core` に居るので別途名指しが要る。
-keep class com.sun.jna.** { *; }
-keepclassmembers class * extends com.sun.jna.** { public *; }
-keep class uniffi.imas_core.** { *; }
-dontwarn java.awt.**

# Spotify App Remote SDK (app/spotify-sdk)。SDK は Jackson の写像も同梱しているが、使うのは Gson の写像
# (既定)。Jackson と注釈の型は入れていないので、無いことを警告にしない。状態の型は Gson が反射で
# 組むので名前ごと残す (SDK 同梱の規則に加えて、SDK の型を丸ごと残す)。
-dontwarn com.fasterxml.jackson.**
-dontwarn com.spotify.base.annotations.**
-keep class com.spotify.protocol.** { *; }
-keep class com.spotify.android.appremote.** { *; }
