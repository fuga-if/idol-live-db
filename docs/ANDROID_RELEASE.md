# Android のリリース (Google Play)

Play への上げは `tools/play_release.py` (Android Publisher API v3) で行う。Play Console の画面で AAB を手で上げない。
公開 (ロールアウト) を押すのはオーナーが確認してから。スクリプトの既定は「本番トラックに下書き」で止まる。

## 鍵

- サービスアカウントの JSON: `~/keys/play-publisher.json` (リポジトリには置かない)。
  別の場所なら `--key` か環境変数 `PLAY_PUBLISHER_KEY`。
- サービスアカウント: `play-publisher@intro-ec837.iam.gserviceaccount.com` (イントロクイズと共用)。
- Play Console の「ユーザーと権限」で、このアカウントに本アプリ (`site.fugaapp.imaslivedb`) の
  リリース権限を付けておく。付いていないと API は 403 `The caller does not have permission` を返す。
- 依存: `google-auth` / `google-api-python-client` (`python3 -m pip install google-api-python-client google-auth`)。

## 手順

1. バージョンを上げる: `ImasLiveDB-Android/app/build.gradle.kts` の `versionCode` (+1) と `versionName` (iOS に揃える)。
   アプリ内のお知らせ (`ui/settings/Announcements.kt`) に、iOS のお知らせのうち Android にある機能の分を足す。
2. 共有コアを作る: `cd imas-core && ./build.sh --android-only` (jniLibs の `libimas_core.so` を作り直す)。
3. 署名の材料: `ImasLiveDB-Android/local.properties` (`RELEASE_*`) と `app/release.keystore`。
   どちらも gitignore 済みで、worktree には本体の checkout からコピーする。
4. ビルド:
   ```sh
   cd ImasLiveDB-Android
   ./gradlew testDebugUnitTest bundleRelease -Pkotlin.daemon.jvmargs=-Xmx4g
   ```
   Kotlin デーモンの既定ヒープ (2GB) だと R8 前の Compose コンパイルで OutOfMemory になることがある。
   出力は `app/build/outputs/bundle/release/app-release.aab`。`jarsigner -verify` で署名を確かめる。
   ネイティブのシンボル表は `debugSymbolLevel = SYMBOL_TABLE` で AAB に同梱される
   (`unzip -l` で `BUNDLE-METADATA/com.android.tools.build.debugsymbols/` があるか確かめる)。
   `ndkVersion` の NDK が入っていないと黙って空になる。上げた後のバンドルにシンボルを API で足すことはできない (400)。
5. リリースノートを書く。Play Console と同じ形で、1 言語 500 字まで (スクリプトが超過を弾く):
   ```
   <ja-JP>
   ...
   </ja-JP>
   <en-US>
   ...
   </en-US>
   ```
6. 上げる (本番に下書き):
   ```sh
   python3 tools/play_release.py upload ImasLiveDB-Android/app/build/outputs/bundle/release/app-release.aab \
       --notes release_notes.txt
   python3 tools/play_release.py status   # 置かれたか確認
   ```
7. オーナーが Play Console の本番 → 下書きのリリースを開き、確認してロールアウトする (審査に回る)。
   段階公開にするならそこで割合を決める。API で進めるなら
   `--status inProgress --fraction 0.2` (全員なら `--status completed`)。
   下書きを置いたあとで進めるなら `python3 tools/play_release.py promote` (既定は全員向け)。

## 経緯

- 2026-10: クローズドテスト (versionCode 5 / 2.1.0) を経て、初の本番は 2.3.0 / versionCode 6。

## 2026-10-27: 2.9.0 (versionCode 19)

- JASRAC 管理曲の歌詞表示に対応 (Android 許諾番号 J261043814)。
- 署名付き AAB を `tools/play_release.py` で production に提出。
- `--status completed` (全ユーザー向け) で commit し、再取得でも production / completed / versionCodes 19 を確認。
- Google Play の審査・ストアへの反映完了は別途確認が必要。
- 署名、arm64-v8a / x86_64 のコア・デバッグシンボル表、JASRAC マークの同梱を検証。
- R8 は Gradle の既定 2GB では GC thrashing で停止したため、`-Dorg.gradle.jvmargs='-Xmx4g -Dfile.encoding=UTF-8' --max-workers=2` を付けて成功。

## 2026-11-17: 2.9.1 (versionCode 20)

- 起動・同期・一覧の高速化。iOS の審査に出したのと同じコミット (d389dbbf) からビルド。
- 本番に下書きで置き、オーナーの go のあと `promote` で completed にした。

## 2026-11-17: 2.9.2 (versionCode 21) 修正版

- 再生中バーを押すと落ちる不具合 (Play の最多クラッシュ。楽曲タブを一度も開いていないと NavHost のグラフが無く navigate が IllegalArgumentException) を直した。
- develop の修正 (29546ff6) を 2.9.1 (d389dbbf) に当てたブランチ `android-hotfix-2.9.2` からビルド。develop の未公開機能は入れていない。
- 本番に下書きで置いた。公開はオーナーの go のあと `promote`。develop の次の Android リリースは versionCode 22 以上にする。
- 2026-11-18 追記: 公開済みの 2.9.1 は起動直後に落ちていた (UnsatisfiedLinkError、257 人以上)。Play から取り寄せた APK では、
  dex のバインディングが develop の新しいコア (チャット・コール表) を呼ぶのに、同梱の libimas_core.so は古く関数が 106 個足りなかった。
  .so とバインディングはどちらも gitignore の生成物で、共有の CARGO_TARGET_DIR を他の worktree のビルドと取り合うと食い違い得る。
  以後は `checkCoreBindings` (merge*NativeLibs の前に走る) が食い違いでビルドを止める。2.9.2 は 1397 個すべて一致を確認済み。

## 2026-11-20: 2.9.3 (versionCode 22) 修正版

- お題の投稿で題が 1 文字目だけ送られる不具合 (ff8cdb32 / d351022d) を直した。2.9.2 までの端末からは 11/19 にも題 1 文字のお題が届いていた。
- `android-hotfix-2.9.2` から切った `android-hotfix-2.9.3` に修正 2 件だけを cherry-pick してビルド (develop にしか無い NaturalSearchSheet の分は外した)。develop の未公開機能は入れていない。
- この枝には `checkCoreBindings` が無いので、バインディングが呼ぶ uniffi 関数 1344 個が AAB 内の両 ABI の .so にあることを nm で突き合わせた (欠け 0)。
- 本番に下書きで置き、オーナーの go で `promote` (completed)。枝の `play_release.py` には promote が無いので develop 版で実行した。
- develop の版も 2.9.3 / 22 に揃えた。develop の次の Android リリースは versionCode 23 以上。

## 2026-11-21: 2.10.0 (versionCode 23)

- ChatGPT とつなぐチャット・文で探す・コール表の取り込み、予習 DJ / 復習 DJ。iOS との突き合わせで見つけた Android だけの不具合 (お題のブランド限定ほか約 25 件) の修正。
- develop の 85bb8f14 からビルド。`checkCoreBindings` を通り、署名 (`jar verified`)・両 ABI の libimas_core.so とシンボル表の同梱を確かめた。
- 本番に下書きで置き、オーナーの go で `promote` (completed)。次の Android リリースは versionCode 24 以上。

## 2026-11-30: 2.11.0 (versionCode 25)

- 11/27 に作った versionCode 24 の下書きを、その後 develop に入った変更 (投票候補・P名刺のユニット選択に曲の無いユニット、セトリの kind、利用規約) 込みで差し替えた。iOS は同じコミットの Build 76 を審査に提出。
- 本番に下書きで置いた。公開はオーナーの go のあと `promote`。

## 2026-12-11: 2.12.0 (versionCode 27)

- 12/7 に versionCode 26 の下書きを Good/Bad 入りで作り直した 27 (2a06e37d、iOS の Build 78 提出 cb2e48c0 とは iOS の build 番号だけの差) を公開した。
- 公開前に Play の generatedApks から universal APK を取り寄せて確かめた:
  targetSdk 36・同梱 .so 14 個 (両 ABI) すべて ELF の LOAD p_align 16384・`zipalign -c -P 16` 合格 (16KB ページ要件)、
  dex が呼ぶ uniffi 記号 1875 個が両 ABI の libimas_core.so に全部ある、Play 署名鍵で署名、`edits.validate` 合格。
- `promote` で completed (全員向け)。2.11.0 (versionCode 25) は公開しないまま 2.12.0 に含めた。次の Android リリースは versionCode 28 以上。

## 2026-12-13: 2.12.1 (versionCode 28)

- develop の 256549db からビルド。2.12.0 以降の Android の修正 (フォーム下の欄でキーボードが閉じる #525・Pデスクの未読・お題の伏せ既定ほか) と、読みもの・ブログのセトリ 1 曲のカード・曲当ての残り候補数・記録のアカウント同期を含む。
- 記録の同期 (`POST /me/marks/sync`) は本番 API が未反映 (404) の状態で出した。失敗は握って端末の記録だけで動くので壊れない。API と D1 0070 を本番に当てれば、このビルドのまま同期が動き出す。リリースノートには同期を書いていない。
- `checkCoreBindings` を通り、署名 (`jar verified`)・両 ABI の libimas_core.so とシンボル表の同梱を確かめた。
- アップロードは既定の読み取りタイムアウト (60 秒) で落ちたので、`socket.setdefaulttimeout(900)` を付けて上げ直した。
- オーナーの依頼 (審査に出して) で `promote` (completed)。次の Android リリースは versionCode 29 以上。

## 2026-12-16: 2.13.0 (versionCode 30) 内部テスト

- develop の a4632f0c (PR #532 のユニットごとのメンバーカラー込み) からビルド。iOS は同じコミットの Build 79 を TestFlight 内部配信。
- versionCode 29 は別の worktree で作った 2.12.2 (色が入る前・未提出) が使っているので飛ばした。
- `checkCoreBindings` を通り、`testDebugUnitTest` 268 件緑、署名 (`jar verified`)・両 ABI の libimas_core.so とシンボル表、同梱 seed に unit_members.color 28 行 (data_version 146) を確かめた。
- `--track internal --status completed` で内部テストに置いた。本番は 2.12.1 (28) のまま。次の Android リリースは versionCode 31 以上。

## 2027-01-01: 2.14.0 (versionCode 31)

- 119a3649 からビルド (iOS の Build 87 と同じコミット)。称号ガチャ・韓国語・公演とセトリを 1 つの画面に・楽曲の検索の作り直しなど。
- 共有コアは専用の worktree と専用の target で作り直した (他の worktree のビルドと共有しない)。
- `checkCoreBindings` を通り、`testDebugUnitTest` 293 件緑、署名 (`jar verified`)・両 ABI の libimas_core.so とシンボル表・ガチャの会場の動画と音・韓国語の文言の同梱を確かめた。
  AAB の sha256 は `5d9cbe82d4e49e905613a17cadc26e4c78e88307b22d0cbe94e3b08ce73eaa97`。
- 本番に下書きで置いたあと、Play の generatedApks の universal APK で確かめた: 同梱 .so 14 個すべて p_align 16384・`zipalign -c -P 16` 合格、
  dex が呼ぶ uniffi 記号 2149 個が両 ABI の .so に全部ある、Play 署名鍵で署名。
- Play が配る APK には自動の保護 (`com.pairip.licensecheck`) が入り、Play ストアの無いエミュレータでは確認画面で止まる (2.13.0 も同じ)。
  画面の確認は、同じ AAB から `packageReleaseUniversalApk` で作った APK を 16KB ページのエミュレータ (Android 16) で動かして行った
  (起動・公演・楽曲の検索・ガチャ・韓国語表示、クラッシュ 0 件)。Play の APK そのものの画面は未確認。
- dex の記号を正規表現で拾うときは頭に `\b` を付けない。文字列の直前の長さバイトが英数字に当たると取りこぼす (2149 個が 1082 個に見えた)。
- データ セーフティの申告はオーナーが足りない種類を足し、1/1 12:37 に審査へ送った。そのあとオーナーの依頼で `promote` (completed、全員向け)。
  Google の審査・ストアへの反映の完了は別途確認が必要。次の Android リリースは versionCode 32 以上。
