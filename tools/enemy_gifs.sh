#!/bin/bash
# GIFS OF THE CREATURES ATTACKING AN IDLE JOE, from REAL engine captures (owner 2026-12-07: "gifs ... of our enemies attacking idle Joe ... I want to show them off").
#
#   tools/enemy_gifs.sh OUT_DIR [kind ...]        kinds: servant deep bloated seam chimera pod bulb   (default: all seven)
#
# For each kind: tools/scene_capture.tscn (xvfb, a fixed 30 fps so the capture is exact game time) plays floor 12 with the HUD hidden, Joe standing idle in
# the middle of the corridor and one creature `chaser`-spawned DX px to his right, then keeps every second frame (15 fps); ffmpeg crops 720 x 540
# (4:3) and writes OUT_DIR/<kind>_attack.gif with one palette weighted to the moving pixels (3-5 MB each). Needs xvfb-run, godot and ffmpeg.
#
# Why these settings (each one was measured, not assumed):
#   - seed 8: with the story rule off, `WorldState.run_cast()` casts Joe (blond_man) first for seeds 8 11 16 17 19 20 22 24 31 32 33 34 38 47 54 58 (found by
#     scanning seeds on Godot 4.6; if an engine change moves them, look at the first frame: any other character is the wrong seed).
#   - god mode (`ws:god_mode:1`): Joe does not flinch. A hit plays his `hurt` animation, which has no hand-drawn version yet (`scripts/hand_drawn_overlay.gd` draws only
#     the animations its SpriteFrames holds, today the idle), so the project's temporary template figure shows instead (a red flash, then the multicoloured figure) -
#     no good for a show-off GIF. Set GOD=0 to see the hit reaction instead.
#   - the DX per kind keeps the whole creature inside the 720 px window (the Bulb is a rooted wall about 160 px wide; the Chimera and the Pod attack from range).
#   - the frame count is the arrival plus two or three attacks (the Seam shrieks every 24 captured frames; the Bloated is a slow crawler).
set -u
OUT=${1:?usage: tools/enemy_gifs.sh OUT_DIR [kind ...]}
shift
KINDS=("$@")
[ ${#KINDS[@]} -eq 0 ] && KINDS=(servant deep bloated seam chimera pod bulb)
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SEED=${SEED:-8}; FLOOR=${FLOOR:-12}; GOD=${GOD:-1}
X0=${X0:-380}; Y0=${Y0:-108}; W=${W:-720}; H=${H:-540}
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/xdg_enemy_gifs}
mkdir -p "$OUT"

declare -A SPAWN DX COUNT
SPAWN=([servant]=standard [deep]=big [bloated]=crawler [seam]=flyer [chimera]=longarm [pod]=spitter [bulb]=bulb)
DX=([servant]=90 [deep]=100 [bloated]=100 [seam]=110 [chimera]=110 [pod]=110 [bulb]=95)
COUNT=([servant]=73 [deep]=81 [bloated]=91 [seam]=73 [chimera]=73 [pod]=97 [bulb]=85)

for kind in "${KINDS[@]}"; do
  if [ -z "${SPAWN[$kind]:-}" ]; then echo "unknown kind: $kind"; exit 2; fi
  cap="$OUT/cap_$kind"
  rm -rf "$cap"; mkdir -p "$cap"
  steps="newgame,w:20,ws:survivor_rule:0,ws:god_mode:$GOD,floor:$FLOOR,run:1,ws:spawn_source:stair,ws:stair_direction:down,scene:res://scenes/building_floors.tscn,w:60,x:585,w:4,hud:hide_hud"
  steps="$steps,chaser:${DX[$kind]}:clear:${SPAWN[$kind]},rec:240:2"
  echo "== $kind: capturing"
  (cd "$ROOT" && timeout 420 xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 30 res://tools/scene_capture.tscn -- \
      --out="$cap" --tutorial=0 --seed="$SEED" --steps="$steps" > "$cap.log" 2>&1)
  if grep -q "SCRIPT ERROR\|unknown step" "$cap.log"; then echo "   capture reported an error, see $cap.log"; exit 1; fi
  n=$(ls "$cap" | wc -l)
  [ "$n" -ge "${COUNT[$kind]}" ] || { echo "   only $n frames captured (need ${COUNT[$kind]}), see $cap.log"; exit 1; }
  ffmpeg -y -loglevel error -framerate 15 -start_number 0 -i "$cap/f%03d.png" -frames:v "${COUNT[$kind]}" \
    -vf "crop=$W:$H:$X0:$Y0,tpad=stop_mode=clone:stop_duration=0.5,split[a][b];[a]palettegen=max_colors=256:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
    -loop 0 "$OUT/${kind}_attack.gif"
  ls -la "$OUT/${kind}_attack.gif" | awk '{printf "   %s  %.1f MB\n", $9, $5/1e6}'
done
echo "DONE (the captured frames are in $OUT/cap_*; delete them when you have the GIFs)"
