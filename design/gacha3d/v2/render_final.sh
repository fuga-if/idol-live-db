#!/bin/bash
# 本番の連番を描く。途中で止めても、もう一度動かせば続きから。ほかのビルドが動いている間は待つ。
#   render_final.sh 出力先
set -e
cd "$(dirname "$0")"
out=$1; mkdir -p "$out"
run() {
  local code tries=0
  while :; do
    set +e
    nice -n 5 blender -b --factory-startup -P venue.py -- "$@" --out "$out" 2>&1 | grep --line-buffered -E '^(FRAME|WAIT|RENDER|Error|Traceback)|Error:'
    code=${PIPESTATUS[0]}
    set -e
    # 142 = 1 コマの制限時間で打ち切られた。できたコマは残っているので続きから
    [ "$code" = 142 ] && [ $tries -lt 20 ] || break
    tries=$((tries + 1)); echo "RESTART $tries"; sleep 30
  done
}
for s in run burst burst1 tour wait; do run --seq $s --scale 112 --samples 48 --noise 0.03; done
# 1 枚ずつの場面とリザルトの背景 (モニターに寄るので大きく描く)
[ -f "$out/idol.exr" ] || run --shot idol --scale 175 --samples 96
echo DONE
