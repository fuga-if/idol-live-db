#!/bin/zsh
# 6 本 (白だけ / 金まで / 暗転して当たりの色まで × 1 枚 / 10 枚) の会場とマスクを書き出し、
# 確認用の完成見本 (当たりの色 #6495CF) と要所の静止画を作る。
#
#   design/gacha3d/render_all.sh [FRAMES_DIR]
#
# 連番 PNG は FRAMES_DIR (既定 $TMPDIR/gacha3d-frames) に置く。リポジトリには入れない。
set -euo pipefail
HERE=${0:A:h}
ROOT=${HERE:h:h}
FRAMES=${1:-${TMPDIR:-/tmp}/gacha3d-frames}
OUT=$HERE/renders
PY=/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13
X264=(-c:v libx264 -preset slow -pix_fmt yuv420p -movflags +faststart)
mkdir -p $OUT $FRAMES
cd $ROOT

blender -b --factory-startup -P $HERE/build_scene.py -- --tier rare --count 10 --mode venue --save $HERE/gacha.blend >/dev/null

for tier in white gold rare; do
  for count in 1 10; do
    name=${tier}_x${count}
    for mode in venue mask; do
      dir=$FRAMES/$name/$mode
      mkdir -p $dir
      t0=$(date +%s)
      blender -b --factory-startup -P $HERE/build_scene.py -- \
        --tier $tier --count $count --mode $mode --render $dir >/dev/null
      t1=$(date +%s)
      echo "$name $mode render $((t1 - t0))s" | tee -a $FRAMES/times.txt
      if [[ $mode == mask ]]; then
        ffmpeg -loglevel error -y -framerate 30 -i $dir/%04d.png $X264 -crf 16 $OUT/gacha_${name}_mask.mp4
      else
        ffmpeg -loglevel error -y -framerate 30 -i $dir/%04d.png $X264 -crf 18 $OUT/gacha_${name}_venue.mp4
      fi
    done
    stills=()
    [[ $tier == rare ]] && stills=(--stills $OUT preview_${name})
    $PY $HERE/composite.py $OUT/gacha_${name}_venue.mp4 $OUT/gacha_${name}_mask.mp4 $tier \
      $OUT/preview_${name}.mp4 --hit "#6495CF" $stills
  done
done
ls -la $OUT
