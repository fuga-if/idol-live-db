各レビューと機械検査の結果をまとめ、この変更が一定の品質を満たしているかを判定してください。コードは変えないでください。

- レビュー対象: {report:review-target.md}
- 機械検査: {report:checks.md}
- セキュリティ: {report:security-review.md}
- テスト: {report:testing-review.md}
- iOS / Android の対応: {report:parity-review.md}
- AI 特有の問題: {report:ai-antipattern-review.md}
- データ: {report:data-review.md}

## 判定の基準

次のどれかに当たれば REJECT、どれにも当たらなければ APPROVE にしてください。

- 機械検査に、今回の変更が原因の FAIL がある
- レビューに、直す必要のある指摘 (finding_id のあるもの) が 1 件以上ある
- セキュリティの指摘に、重大度 Medium 以上のものがある

SKIP した検査や、確かめられなかったことは、それだけでは REJECT にしません。ただし「確かめていないこと」に必ず並べ、PASS と同じ扱いにしないでください。
環境が原因の FAIL も同じく「確かめていないこと」に書いてください。
