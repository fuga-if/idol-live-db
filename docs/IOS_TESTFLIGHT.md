# iOS を TestFlight へ上げる

GitHub の macOS ランナーが Archive して、TestFlight の内部テストへ上げる。Mac の前にいなくても、スマホかクラウドのセッションから始められる。
**審査には出さない。** 仕組みは `.github/workflows/testflight.yml` と `tools/testflight.py` にある。

起動できるのはオーナー (`fuga-if`) だけ。上げてよいとオーナーが言ったときだけ始める。

## 上げ方

どちらの方法でも、`develop` 以外の枝をビルドできる。

**スマホか PC のブラウザから**
1. GitHub の Actions で「testflight」を開き、「Run workflow」を押す。
2. 「Use workflow from」は `develop` のままにして、`ref` にビルドする枝の名前を入れる。

**クラウドのセッションから** (手動起動の API は 403 になるため)

`develop` に `.github/testflight-request.json` を作るか書き換えて push する。このファイルが変わった push のときだけ動く。

```json
{
  "ref": "claude/screen-polish",
  "internal_only": true,
  "swift_flags": "",
  "why": "ライブ画面の 1 回目を実機で見る"
}
```

- `ref`: このリポジトリにある枝の名前。コミットの番号や fork の枝は受け付けない。
- `internal_only`: `true` なら内部テスト専用で、そのビルドは審査に使えない。審査に使うビルドだけ `false` にする。
- `swift_flags`: 確認用に足すコンパイル条件 (例 `LIVE_CLOCK_PREVIEW`)。普段は空。
- `why`: 何を見るためのビルドか。履歴に残すためのもので、処理には使わない。

版は枝の `project.yml` のものを使う。ビルド番号は App Store Connect にある最大の番号の次を自動で付け、リポジトリには書き戻さない。
手元の Mac から上げるときも、先に App Store Connect の最大の番号を見る。

テストはここでは回さない。上げる枝の iOS Guard が緑かを先に見る。

## 最初の 1 回

App Store Connect と GitHub の設定で、オーナーだけができる。値は画面・ログ・チャットに出さない。

1. App Store Connect の API キーを用意する。役割は Admin が要る (配布用の署名を Apple のクラウドに頼むため)。
2. GitHub に environment を作る。名前は `testflight`、使える枝は `develop` だけにする。
3. その environment に secret を 4 つ入れる。リポジトリ全体の secret には入れない。

| 名前 | 中身 |
|---|---|
| `ASC_KEY_P8` | API キーの `.p8` ファイルの中身 |
| `ASC_KEY_ID` | キー ID |
| `ASC_ISSUER_ID` | Issuer ID |
| `GOOGLE_SERVICE_INFO_PLIST` | `ImasLiveDB/Resources/GoogleService-Info.plist` の中身 |

`gh` なら、値を表示せずにファイルから入れられる。

```bash
gh api -X PUT repos/fuga-if/idol-live-db/environments/testflight \
  -F 'deployment_branch_policy[protected_branches]=false' -F 'deployment_branch_policy[custom_branch_policies]=true'
gh api -X POST repos/fuga-if/idol-live-db/environments/testflight/deployment-branch-policies -f name=develop
gh secret set ASC_KEY_P8 --env testflight < <.p8 の場所>
gh secret set GOOGLE_SERVICE_INFO_PLIST --env testflight < ImasLiveDB/Resources/GoogleService-Info.plist
gh secret set ASC_KEY_ID --env testflight        # 値は聞かれてから貼る
gh secret set ASC_ISSUER_ID --env testflight
```

キーを取り消すときは App Store Connect で無効にし、environment の secret も消す。

## 止まったとき

| 止まった段 | 見るところ |
|---|---|
| 鍵がそろっているか | environment `testflight` の secret が 4 つあるか |
| 何をビルドするかを決める | 枝の名前。push していない枝は使えない |
| Archive | コンパイルのエラー。同じ枝の iOS Guard と見比べる |
| 鍵を置いてビルド番号を決める | その版が公開済みで、もうビルドを足せない。`project.yml` の版を上げる |
| 書き出して署名を確かめる | 「署名に入っていない entitlements」と出たら、App ID の Capability とキーの役割 (Admin) |

書き出しの検査で止まったときは、まだ何も上がっていない。

## 鍵を守る決まり

- `pull_request` で動かさない。Mac を self-hosted runner に登録しない。公開リポジトリでは、外からの PR のコードが鍵や Mac に届く道になる。
- environment の枝を `develop` 以外へ広げない。
- 鍵はアプリのビルドが終わってから置く。鍵を使う道具は、ビルドする枝ではなく `develop` のものを使う。
