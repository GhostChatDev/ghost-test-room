#!/usr/bin/env bash
# See a move of a drawn body, from the project folder:
#   kit/draw/tools/see.sh sword_1                 by drw_winder: film.png, shape.png, path.png, facts.json and clip.mp4 in look_film/drw_winder_sword_1/
#   kit/draw/tools/see.sh run,sword_1 drw_smith   more moves, another body of kit/draw/bodies, or game/hero_body.gd
#   kit/draw/tools/see.sh sword_1 drw_winder movie=0     more words go to kit/look/film.sh
# It bakes these moves and idle into look_film/drawn/<body>_<moves> and films them with the motion viewer.
set -u
here=$(cd "$(dirname "$0")/../../.." && pwd)
godot=${GODOT:-godot}; clips=${1:?which move?}; body=${2:-drw_winder}
shift; [ $# -gt 0 ] && shift
cd "$here" && mkdir -p look_film/drawn && touch look_film/.gdignore || exit 2
printf '*\n' >look_film/.gitignore
[ -f .godot/global_script_class_cache.cfg ] || "$godot" --headless --import >/dev/null 2>&1
name=$(basename "$body" .gd)
"$godot" --headless -s kit/draw/tools/draw.gd -- body="$body" clips="idle,$clips" out="res://look_film/drawn/$name" 2>&1 | grep -E '^DRAW|ERROR|Parse' || exit 1
[ -f "look_film/drawn/$name.json" ] || exit 1
for clip in ${clips//,/ }; do
  kit/look/film.sh sheet="look_film/drawn/$name" clip="$clip" as="${name}_$clip" "$@" || exit 1
done
