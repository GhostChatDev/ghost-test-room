#!/usr/bin/env bash
# The motion viewer: films a move, so that somebody who sees no motion can judge it. From the project folder:
#   kit/look/film.sh moves                          which moves there are
#   kit/look/film.sh slash_1 run                    moves of the actor in tools/look_stage.gd (or the main scene)
#   kit/look/film.sh slash_1 stage=<folder>         ... in <folder>/tools/look_stage.gd; also a .tscn or .gd
#   kit/look/film.sh sheet=art/hero clip=sword_1 steps=2,4,12      a clip of a baked sheet alone; more clips: clip=a,b
#   kit/look/film.sh rig=ren_hale clip=run hold=sword              a clip of a kit/rig body alone
#   kit/look/film.sh pair slash_1 slash_2           two films one above the other
# Writes look_film/<move>/: film.png shape.png path.png facts.json clip.mp4, and pair.png (before and after) from the second time on.
# Options: out=<folder>  as=<name of the film>  pair=<other film>  press=act_attack:0-3,act_jump:9-2 (action, from step, for steps)
#   speed=2.2 (px a step, a run of a sheet)  loop=48 (steps of a loop)  most=110 (steps at most)  movie=0 (no clip, faster)
set -u
here=$(cd "$(dirname "$0")/../.." && pwd)
[ -f "$here/project.godot" ] || { echo "LOOK: no project.godot in $here"; exit 2; }
godot=${GODOT:-godot}; ffmpeg=${FFMPEG:-ffmpeg}
command -v "$godot" >/dev/null || { echo "LOOK: Godot is not on the PATH; set GODOT=<program>"; exit 2; }
out="$here/look_film"; movie=1
for a in "$@"; do case $a in
  out=/*) out=${a#out=} ;;
  out=*) out="$PWD/${a#out=}" ;;
  movie=0|pair|moves) movie=0 ;;
esac; done
set -- "$@" "out=$out"
cd "$here" && mkdir -p "$out" || exit 2
rm -f "$out/cuts.txt"
classes=.godot/global_script_class_cache.cfg
if [ -z "${SKIP_IMPORT:-}" ] && { [ ! -f $classes ] || [ -n "$(find . \( -path ./.godot -o -path ./look_film \) -prune -o \( -name '*.gd' -o -name '*.png' \) -newer $classes -print -quit)" ]; }; then
  "$godot" --headless --import 2>&1 | grep -E 'SCRIPT ERROR|Parse Error' -A2
  touch $classes
fi
run=("$godot" --rendering-driver opengl3 --fixed-fps 60)
command -v xvfb-run >/dev/null && run=(xvfb-run -a "${run[@]}" --audio-driver Dummy)
[ $movie = 1 ] && run+=(--write-movie "$out/movie.avi")
log=$(mktemp)
"${run[@]}" -s res://kit/look/film.gd -- "$@" >"$log" 2>&1
code=$?
grep -E '^LOOK:|^  [a-z]|^moves:|SCRIPT ERROR|Parse Error' "$log"
grep -qE 'SCRIPT ERROR|Parse Error' "$log" && code=1
rm -f "$log"
[ -f "$out/cuts.txt" ] || exit $code
[ $movie = 1 ] || { rm -f "$out/cuts.txt"; exit $code; }
# Real time twice, then a quarter of the speed, with sound.
while IFS=$'\t' read -r folder from to close || [ -n "$folder" ]; do
  a=$(awk "BEGIN{print $from/60}"); b=$(awk "BEGIN{print $to/60}")
  if command -v "$ffmpeg" >/dev/null; then
    "$ffmpeg" -v error -y -ss "$a" -t "$(awk "BEGIN{print $b-$a}")" -i "$out/movie.avi" -filter_complex \
      "[0:v]setpts=PTS-STARTPTS,crop=$close,scale=1280:-2:flags=neighbor,split=3[a][b][c];[c]setpts=4*PTS[c4];[0:a]asetpts=PTS-STARTPTS,asplit=3[x][y][z];[z]atempo=0.5,atempo=0.5[z4];[a][x][b][y][c4][z4]concat=n=3:v=1:a=1[v][s]" \
      -map "[v]" -map "[s]" -r 60 -c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p -c:a aac "$folder/clip.mp4" </dev/null && echo "LOOK: $folder/clip.mp4: twice in real time, then at a quarter of the speed" || code=1
  else
    echo "LOOK: no ffmpeg here: the whole movie stays as $out/movie.avi, this move is second $a to $b, only in real time"
  fi
done <"$out/cuts.txt"
command -v "$ffmpeg" >/dev/null && rm -f "$out/movie.avi"
rm -f "$out/cuts.txt"
exit $code
