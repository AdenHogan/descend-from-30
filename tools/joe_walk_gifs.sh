#!/bin/bash
# GIFS OF JOE'S PIXEL LAB WALKS AND RUN IN THE REAL CORRIDOR, from REAL engine captures (owner 2026-12-07: "could you provide the two walking gifs inside the game scene, so I can get a
# better look at how they appear"; then the stored-character SE walk and SE run).
#
#   tools/joe_walk_gifs.sh OUT_DIR [mode ...]        modes: se2 run se e off runoff   (default: se2 run).
#     se2 = the stored-character 3/4 walk (the game's default), run = the 3/4 run (the game's default; holds move + sprint), se / e = the two quick-look walks (3/4, side profile),
#     off / runoff = the project's template walk / run, for comparison
#
# For each mode: tools/scene_capture.tscn (xvfb, a fixed 30 fps so the capture is exact game time) plays floor 12 with the HUD hidden and no enemies, Joe (seed 8: see
# tools/enemy_gifs.sh) is switched to that gait (`joewalk:<mode>` -> PlayerRig.joe_walk, `joerun:<mode>` -> PlayerRig.joe_run, scripts/hand_drawn_overlay.gd) and walks (or, for a run, sprints) RIGHT for
# WALK (RUN) frames, stands for a beat, then goes LEFT (the sprite is flipped for left), keeping EVERY frame by default (30 fps: a gait plays up to 1.8x its natural pace, and a 15 fps capture would
# skip some of its frames; EVERY=2 halves the file). ffmpeg crops a window around him and writes OUT_DIR/joe_walk_<mode>.gif (joe_run.gif for the run) with one palette weighted to the moving
# pixels. Needs xvfb-run, godot and ffmpeg.
set -u
OUT=${1:?usage: tools/joe_walk_gifs.sh OUT_DIR [mode ...]}
shift
MODES=("$@")
[ ${#MODES[@]} -eq 0 ] && MODES=(se2 run)
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SEED=${SEED:-8}; FLOOR=${FLOOR:-12}
START=${START:-560}; WALK=${WALK:-66}; RUN=${RUN:-40}; PAUSE=${PAUSE:-10}; EVERY=${EVERY:-1}
# The window (Joe stands at about x 555, feet y 590, because the camera follows him) and its scale: 400 x 300 at x2 = 800 x 600.
X0=${X0:-355}; Y0=${Y0:-300}; W=${W:-400}; H=${H:-300}; SCALE=${SCALE:-2}
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/xdg_joe_walk_gifs}
mkdir -p "$OUT"
FPS=$(( 30 / EVERY ))
for mode in "${MODES[@]}"; do
  case "$mode" in
    run)    GAIT="joewalk:se2,joerun:se";  HOLD="move_right+sprint"; HOLDL="move_left+sprint"; N=$RUN;  NAME=joe_run ;;
    runoff) GAIT="joerun:off";             HOLD="move_right+sprint"; HOLDL="move_left+sprint"; N=$RUN;  NAME=joe_run_off ;;
    *)      GAIT="joewalk:$mode";          HOLD="move_right";        HOLDL="move_left";        N=$WALK; NAME="joe_walk_$mode" ;;
  esac
  frames=$(( (N + PAUSE + N) / EVERY ))
  cap="$OUT/cap_$mode"
  rm -rf "$cap"; mkdir -p "$cap"
  steps="newgame,w:20,ws:survivor_rule:0,ws:god_mode:1,floor:$FLOOR,run:1,ws:spawn_source:stair,ws:stair_direction:down,scene:res://scenes/building_floors.tscn,w:60,clear,x:$START,w:4,hud:hide_hud,$GAIT,w:20"
  steps="$steps,walkrec:$HOLD:$N:$EVERY,rec:$PAUSE:$EVERY,walkrec:$HOLDL:$N:$EVERY"
  echo "== $mode: capturing"
  (cd "$ROOT" && timeout 420 xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 30 res://tools/scene_capture.tscn -- \
      --out="$cap" --tutorial=0 --seed="$SEED" --steps="$steps" > "$cap.log" 2>&1)
  if grep -q "SCRIPT ERROR\|unknown step" "$cap.log"; then echo "   capture reported an error, see $cap.log"; exit 1; fi
  n=$(ls "$cap" | wc -l)
  echo "   $n frames"
  [ "$n" -ge "$frames" ] || { echo "   only $n frames captured (need $frames), see $cap.log"; exit 1; }
  if [ -n "$W" ]; then
    vf="crop=$W:$H:$X0:$Y0,scale=iw*$SCALE:ih*$SCALE:flags=neighbor,"
  else
    vf=""
  fi
  ffmpeg -y -loglevel error -framerate $FPS -start_number 0 -i "$cap/f%03d.png" -frames:v "$frames" \
    -vf "${vf}tpad=stop_mode=clone:stop_duration=0.5,split[a][b];[a]palettegen=max_colors=256:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
    -loop 0 "$OUT/$NAME.gif"
  ls -la "$OUT/$NAME.gif" | awk '{printf "   %s  %.1f MB\n", $9, $5/1e6}'
done
echo "DONE (the captured frames are in $OUT/cap_*; delete them when you have the GIFs)"
