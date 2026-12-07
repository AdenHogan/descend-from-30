#!/usr/bin/env bash
# Records the frames that tools/flash_measure.py reads: one frame per game frame at the game's own 60 fps (a fixed time step, so the capture is exact
# game time whatever the machine's speed), of the two things that flash, with the "reduce flashing" option off or on.
#
#   tools/flash_capture.sh <seam|fuse|fire> <calm:0|1> <run:1|3> <out_dir>
#
#   seam  the Seam (flyer) is sent at Joe in the floor-12 corridor, shrieks, and is killed: its death burst, then its slash standing and fading (~6.7 s after the kill).
#         Run 3 is the night run and the lights are put out first (`lightsout`, then the Seam is spawned): the corridor is dark, so the Seam's own light is the only thing
#         changing and the same light is a bigger change on screen than it would be on a lit floor - the worst case for a flash.
#         The corridor has NO fire of its own in this capture (`ws:dev_hazard_mode:1` = barricades only): a floor's fire flickers too, and would be measured with the Seam.
#   fire  the same corridor (floor 12, with the fire the run gives it) and nothing else for ~9 s: the fire's own flicker, for a baseline (the option does not touch it).
#   fuse  the maintenance room (floor 21): three fuses are fitted at once - seated one after another, then the ~1.5 s surge, then the live box striking now and then (~8 s).
#
# Needs xvfb-run and godot (not --headless: it reads the rendered frames). Frames land in <out_dir>/f000.png ...; delete them when measured.
# Run at a low priority and one at a time (software rendering shares the machine). SEED (default 8) picks the world. PART=approach|nosprite|nolight (seam only): the Seam's approach and
# shriek alone (150 frames, no kill), whole / with its body taken away / with its light taken away.
set -euo pipefail
KIND=${1:?kind: seam, fuse or fire}; CALM=${2:?calm: 0 or 1}; RUN=${3:?run: 1 or 3}; OUT=${4:?out dir}
case "$CALM" in 0|1) ;; *) echo "calm must be 0 or 1"; exit 2;; esac
case "$RUN" in 1|2|3) ;; *) echo "run must be 1, 2 or 3"; exit 2;; esac
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SEED=${SEED:-8}
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/xdg_flash_capture}
rm -rf "$OUT"; mkdir -p "$OUT"

case "$KIND" in
  seam)
    steps="newgame,w:20,ws:survivor_rule:0,ws:god_mode:1,ws:dev_hazard_mode:1,floor:12,run:$RUN,ws:spawn_source:stair,ws:stair_direction:down,scene:res://scenes/building_floors.tscn,w:60,x:585,w:4,hud:hide_hud,setting:reduce_flashing:$CALM"
    [ "$RUN" = "3" ] && steps="$steps,lightsout"
    # 150 frames of the Seam coming in (the shriek's glow), the kill, then 400 frames: the whole burst, the slash forming, standing (4.5 s) and thinning (1.2 s)
    steps="$steps,chaser:110:clear:flyer"
    case "${PART:-}" in
      "")       steps="$steps,rec:150:1,hit:flyer,rec:400:1"; want=550 ;;
      # PART=approach / nosprite / nolight: the approach and the shriek only (150 frames, no kill), whole / with its body taken away / with its light taken away: what is left is
      # what that part does not account for
      approach) steps="$steps,rec:150:1"; want=150 ;;
      nosprite) steps="$steps,prop:flyer:AnimatedSprite2D:visible:0,rec:150:1"; want=150 ;;
      nolight)  steps="$steps,prop:flyer:SeamLight:enabled:0,rec:150:1"; want=150 ;;
      *) echo "PART must be approach, nosprite or nolight"; exit 2 ;;
    esac
    ;;
  fire)
    steps="newgame,w:20,ws:survivor_rule:0,ws:god_mode:1,floor:12,run:$RUN,ws:spawn_source:stair,ws:stair_direction:down,scene:res://scenes/building_floors.tscn,w:60,x:585,w:4,hud:hide_hud,setting:reduce_flashing:$CALM,nodead,rec:550:1"
    want=550
    ;;
  fuse)
    steps="newgame,w:20,ws:survivor_rule:0,ws:god_mode:1,floor:21,run:$RUN,ws:is_scavenge_mode:1,scene:res://scenes/maintenance.tscn,w:60,hud:hide_hud,setting:reduce_flashing:$CALM,give:020,give:020,give:020,w:30"
    # a few quiet frames first (the baseline), the three fuses go in, and 8 s are recorded: the seats, the surge, the live box striking
    steps="$steps,rec:20:1,eval:_fit_fuses,rec:480:1"
    want=500
    ;;
  *) echo "unknown kind: $KIND (seam, fuse or fire)"; exit 2;;
esac

log="$OUT.log"
(cd "$ROOT" && timeout 900 nice -n 10 xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 60 res://tools/scene_capture.tscn -- \
    --out="$OUT" --tutorial=0 --seed="$SEED" --steps="$steps" > "$log" 2>&1) || true
if grep -q "SCRIPT ERROR\|unknown step\|has no field" "$log"; then echo "capture reported an error, see $log"; exit 1; fi
n=$(ls "$OUT" | wc -l)
[ "$n" -ge "$want" ] || { echo "only $n frames captured (need $want), see $log"; exit 1; }
echo "$KIND calm=$CALM run=$RUN: $n frames in $OUT"
