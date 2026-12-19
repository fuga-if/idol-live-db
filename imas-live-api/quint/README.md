# quint のモデル

移行前の実装 (Hono 移行の基点 d938b6a1 の `src/`) のうち、同時に来た要求で D1 の状態が壊れうる箇所を
[Quint](https://quint-lang.org/) で書いたもの。D1 の 1 文と 1 つの batch はそれぞれ原子的に動き、
1 つの要求の文と文のあいだには、ほかの要求の文が割り込める、という前提で書いている。

| ファイル | 実装 | 調べる性質 |
|---|---|---|
| `setlist_predictions.qnt` | `routes/setlist_predictions.ts` (予想セトリ・出演者予想の投票と取消) | 集計の数が票の行の数と同じ / 1 人の票が上限まで / 終わったあとに 0 票の行が残らない |
| `rate_limit.qnt` | `rate_limit.ts` (日次の枠・IP の分の枠) | 通る要求が上限の数まで / 処理が失敗した分は数えない |
| `transfer.qnt` | `routes/transfer.ts` (引き継ぎコード) | payload は 1 回しか渡らない / 預けたものが渡る / 期限切れは渡らない / 発行したコードが上書きされない |

```sh
./quint/check.sh          # 乱択のシミュレーション (数十秒〜数分)
./quint/check.sh verify   # Apalache で、決めた手数までのすべての順を調べる (数十分。JDK が要る)
```

`quint` が無ければ `nix shell nixpkgs#quint nixpkgs#jdk21_headless` から使う。

モデルが見つけた反例は `test/quint_counterexamples.test.ts` で、実装に同じ順で要求を流して確かめている。
