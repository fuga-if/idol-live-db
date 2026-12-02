# 最低バージョン — 古いアプリを開けなくする

下限より古い版のアプリは**開けなくなり**、「アプリの更新が必要です」と App Store /
Google Play への導線だけが出る (閉じられない)。2026-12-02 に入れた (2.11.0 の次のリリースから効く。
それより前の版はこの仕組みを持たないので、下限を上げても止まらない)。

## 最後の手段

アプリごと使えなくするのは、こちらの都合でユーザーの時間を止める行為。使うのは
**古い版のまま動かすと共有のデータを壊す**とき (編集の送り方・同期の約束を変えて、
古い版が CloudKit / D1 に壊れたものを書き続ける等) だけ。

「直した版が出ています」を知らせるだけなら、すでにある閉じられる案内で足りる
(iOS `UpdateCheckService` / Android `UpdateAvailableAlert`。ストアに新版が出れば自動で出る)。

## 値の在り処

`imas-live-api/wrangler.jsonc` の vars。

| 名前 | 意味 |
|---|---|
| `MINIMUM_VERSION_IOS` | これより古い iOS の版 (`CFBundleShortVersionString`) は開けない |
| `MINIMUM_VERSION_ANDROID` | これより古い Android の版 (`versionName`) は開けない |

`GET /minimum-version` が `{"ios": "…", "android": "…"}` で返す (エッジで 5 分共有)。
D1 は読まない — 起動のたびに全端末が叩く口なので、行読みを出さない。
OS ごとに分けるのは、両 OS の版の数え方が揃っている保証が無いため。

## 上げる手順

1. その版が**すでにストアで公開されている**ことを確かめる。審査中・下書きの版を下限に
   すると、更新先が無いまま全員が締め出される
   - iOS: `curl -s "https://itunes.apple.com/lookup?bundleId=com.fugaif.ImasLiveDB&country=jp"` の `version`
   - Android: Play Console の製品版トラック
2. `wrangler.jsonc` の値を書き換えて `cd imas-live-api && npm run deploy`
3. develop にコミットする (書き換えずに deploy し直すと元に戻る)

戻すときは `""` にして同じく deploy。

## 届くまでの時間

- アプリを開き直せば、エッジの 5 分以内に効く (起動のたびに取りに行く)
- 前面に居続ける端末は、取り直し間隔 (コア `MINIMUM_VERSION_REFRESH_SECONDS` = 30 分) + 5 分
- 前回取れた値は端末が覚えていて、**次の起動では取りに行く前から効く**

## 事故にしないための決まり (コア `imas-core/src/domain/app_version_gate.rs`)

- **数として比べる。** `2.9.0` は `2.10.0` より古い。足りない桁は 0 (`2.11` = `2.11.0`)
- **読めない値は誰も締め出さない。** `latest` / `v2.12` / 全角 / 空は「下限なし」。
  締め出しが効かないときはまず綴りを疑う
- **下限と同じ版は通す**
- 取りに行けなかった (圏外・API の障害・読めない応答) ときは、覚えている値のまま
- パス `/minimum-version` と鍵 `ios` / `android` は**変えない** (配信済みの版が読んでいる)。
  コアのテストが API の綴りと揃っていることを見張る

## 画面

iOS `ForceUpdateView` / Android `ForceUpdateScreen` (MainActivity)。DB を開けなかったときの
画面と同じ地に DS の空の状態 (`ImasEmptyState`) を置き、「端末に保存しているデータは、
更新しても消えません」を必ず添える。どの画面よりも先に出る (DB を読む画面・同期を始めない)。
