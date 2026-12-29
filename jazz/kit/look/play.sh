#!/usr/bin/env bash
# Films a whole game that its bot plays. From the project folder:
#   kit/look/play.sh scene=res://games/x/main.tscn bot=res://games/x/tests/x_bot.gd steps=3600 movie=clip.mp4      a clip with sound, for people
#   kit/look/play.sh ... at=600,620                 steps as pictures        kit/look/play.sh ... from=600 to=700 every=5    a strip
# All words: play.gd. size=960x540 is the window of pictures; a clip has the size of the project setting
# window_width_override.movie (1920x1080 here, so that small pixels stay whole). Without ffmpeg the movie stays an .avi, which most players can show.
set -u
here=$(cd "$(dirname "$0")/../.." && pwd)
godot=${GODOT:-godot}; ffmpeg=${FFMPEG:-ffmpeg}; size=960x540; movie=
for a in "$@"; do case $a in size=*) size=${a#size=} ;; movie=/*) movie=${a#movie=} ;; movie=*) movie="$PWD/${a#movie=}" ;; esac; done
run=("$godot" --rendering-driver opengl3 --fixed-fps 60)
[ -n "$movie" ] || run+=(--resolution "$size")
command -v xvfb-run >/dev/null && run=(xvfb-run -a -s "-screen 0 1920x1080x24" "${run[@]}" --audio-driver Dummy)
command -v timeout >/dev/null && run=(timeout -k 5 "${LIMIT:-900}" "${run[@]}")     # a game with a broken script never ends
[ -n "$movie" ] && run+=(--write-movie "${movie%.*}.avi")
cd "$here" || exit 2
log=$(mktemp)
"${run[@]}" -s res://kit/look/play.gd -- "$@" >"$log" 2>&1
code=$?
grep -E '^LOOK:|SCRIPT ERROR|Parse Error|^ERROR' -A1 "$log"
grep -qE 'SCRIPT ERROR|Parse Error' "$log" && code=1
rm -f "$log"
[ -n "$movie" ] && command -v "$ffmpeg" >/dev/null && [ "${movie##*.}" != avi ] || exit $code
"$ffmpeg" -v error -y -i "${movie%.*}.avi" -c:v libx264 -preset veryfast -crf 19 -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "$movie" </dev/null \
  && rm -f "${movie%.*}.avi" && echo "LOOK: $movie" || code=1
exit $code
