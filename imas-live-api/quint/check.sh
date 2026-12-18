#!/usr/bin/env bash
# quint/check.sh — quint のモデルを調べ、結果が期待どおりか確かめる。
#
#   ./quint/check.sh          乱択のシミュレーション (quint run)。数十秒。
#   ./quint/check.sh verify   Apalache で、決めた手数までのすべての順を調べる (quint verify)。数十分。
#                             JDK が要る (無ければ nixpkgs の jdk21_headless を使う)。
#
# 期待は ok (破れない) か violation (反例がある)。*Legacy は移行前の実装、*New は今の実装、
# *Fixed は残りの制約も直した案。New の violation は既知の制約で、直したら ok に書き換える。
set -euo pipefail
cd "$(dirname "$0")"

mode="${1:-run}"

quint_cmd() {
  if command -v quint >/dev/null && { [ "$mode" = run ] || command -v java >/dev/null; }; then
    quint "$@"
  else
    nix shell nixpkgs#quint nixpkgs#jdk21_headless -c quint "$@"
  fi
}

# ファイル  モジュール  不変条件  期待  verify の手数
checks=(
  "setlist_predictions.qnt predictionsLegacy      countMatchesVotes violation -"
  "setlist_predictions.qnt predictionsLegacy      voteLimit         violation -"
  "setlist_predictions.qnt predictionsLegacy      noZeroRowAtRest   ok        -"
  "setlist_predictions.qnt predictionsNew         countMatchesVotes ok        -"
  "setlist_predictions.qnt predictionsNew         voteLimit         violation -"
  "setlist_predictions.qnt predictionsNew         noZeroRowAtRest   ok        -"
  "setlist_predictions.qnt predictionsFixed       inv               ok        -"
  "setlist_predictions.qnt performersLegacy       countMatchesVotes violation -"
  "setlist_predictions.qnt performersLegacy       voteLimit         violation -"
  "setlist_predictions.qnt performersLegacy       noZeroRowAtRest   ok        -"
  "setlist_predictions.qnt performersNew          countMatchesVotes ok        -"
  "setlist_predictions.qnt performersNew          voteLimit         violation -"
  "setlist_predictions.qnt performersNew          noZeroRowAtRest   ok        -"
  "setlist_predictions.qnt performersFixed        inv               ok        -"
  "setlist_predictions.qnt predictionsSmallLegacy voteLimit         violation 8"
  "setlist_predictions.qnt predictionsSmallLegacy countMatchesVotes violation 12"
  "setlist_predictions.qnt predictionsSmallNew    countMatchesVotes ok        12"
  "setlist_predictions.qnt predictionsSmallNew    noZeroRowAtRest   ok        12"
  "rate_limit.qnt          rateLimitLegacy        userLimitHolds    ok        10"
  "rate_limit.qnt          rateLimitLegacy        ipCountAtRest     ok        10"
  "rate_limit.qnt          rateLimitLegacy        ipLimitHolds      violation 10"
  "transfer.qnt            transferLegacy         inv               ok        10"
  "transfer.qnt            transferSelectThenDelete inv             violation 8"
)

fail=0
for c in "${checks[@]}"; do
  read -r file main inv expect steps <<<"$c"
  if [ "$mode" = verify ]; then
    [ "$steps" = - ] && continue
    args=(verify "--main=$main" "--invariant=$inv" "--max-steps=$steps" "$file")
  else
    [[ "$main" == *Small* ]] && continue
    args=(run "--main=$main" "--invariant=$inv" --max-samples=20000 --max-steps=24 "$file")
  fi
  if out="$(quint_cmd "${args[@]}" 2>&1)"; then got=ok; else
    if grep -qE "\[violation\]|counterexample" <<<"$out"; then got=violation; else got=error; fi
  fi
  mark="ok"; [ "$got" = "$expect" ] || { mark="NG"; fail=1; }
  printf '%-3s %-24s %-24s %-18s 期待 %-9s 結果 %s\n' "$mark" "$file" "$main" "$inv" "$expect" "$got"
  [ "$got" = error ] && echo "$out" | tail -n 20
done
exit $fail
