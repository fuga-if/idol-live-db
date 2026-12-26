直前の step で入った iOS 側の変更を、Android (`ImasLiveDB-Android/`) に 1:1 で移植してください。

1. `git diff` で iOS 側の差分を読み、計画レポート {report:plan.md} の対応表で移植先を決める。対応表と変換規則の正本は `.claude/skills/sync-ios-to-android/SKILL.md`。
2. 同じ意味の変更を、対応する Android ファイルの同じ位置に入れる。表示文言・分岐条件・エラー処理・空状態・並び順を iOS と揃える。
3. 共有コア (`imas-core/`) の変更は Kotlin バインディング経由で使う。同じ規則を Kotlin に書き直さない。
4. Room のスキーマを変えたら `version` を上げて `Migration` を `ALL_MIGRATIONS` に足す。
5. Android に土台が無くて移植できないものは、土台を作らずに「未移植」としてレポートに書く。
6. Android のビルドやテストを手で回すときは、`cd ImasLiveDB-Android && nix develop . --command ./gradlew <task>` で Android の devShell に入って実行する (ルートの devShell には JDK も Android SDK も無い)。
7. レポートに、iOS ファイル → Android ファイルの対応と、移植した内容を表で書く。
