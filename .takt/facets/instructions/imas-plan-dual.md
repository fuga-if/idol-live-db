## ImasLiveDB での追加の計画事項

上の計画に加えて、次を計画レポートに含めてください。

1. 触る層 (iOS / Android / 共有コア / Worker / スキーマ / Web) と、それぞれの設計の正本 (`docs/ARCHITECTURE*.md`) を読んだ結果。
2. **iOS ↔ Android の対応表**: 変更する iOS ファイルごとに、対応する Android ファイルを `.claude/skills/sync-ios-to-android/SKILL.md` の対応表から引いて並べる。表に無いものは探した結果を書く。片方の OS だけの変更は、その理由を書く。
3. 両 OS に共通の規則があるなら、共有コア (`imas-core/`) に置くかどうかの判断。
4. スキーマ変更の有無。ある場合は「足すだけ」で済むか、既存データをどう埋めるか。
