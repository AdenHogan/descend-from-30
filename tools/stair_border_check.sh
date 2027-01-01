#!/bin/bash
# DEV TOOL - the stairwell's HARD BORDER, measured on REAL rendered frames (round 53n; docs/Y_PLANES.md "THE POST").
#
# The owner's rule: nothing of Joe may be drawn over a stairwell's louvred wall / newel post while he climbs or descends - he goes BEHIND it. The headless
# tests (tests/stair_transition_test.gd) prove the pan SETS the right limit on every frame; this proves what the renderer DRAWS: it runs the four real crossings
# (the descent, the climb and the banister's jump, at the right-hand and the left-hand stairwell), tints the player over-bright magenta, reads back every frame drawn while a pan runs
# (`borderwatch:` in tools/scene_capture.gd) and measures every key-coloured pixel against the post's inner edge in WORLD x. Exit 0 = every crossing CLEAN
# (no figure pixel beyond the edge, and the figure was seen); exit 1 = a LEAK, a BLIND watch (it never saw him - that proves nothing) or a script error.
#
#   tools/stair_border_check.sh [seed [crossing ...]]     (about 50 s a crossing; needs xvfb-run + a GL driver - not part of the headless gate;
#                                                          crossings: descent_right descent_left climb_right climb_left vault_right vault_left vault_soft_right vault_soft_left rope_right rope_left, default all ten)
#
# CAST=vivianne|alex|amina draws the player as that character for the run (round 61: a coat and long hair are wider than he is; they climb and fall with his own strips, so the same post has to hold them).
#
# WORN=014 [WORN2=004] crosses with that weapon put away on the back and the other at the hip (round 71).
#
# BABY=1 has the baby of quest 003 on the player's back (round 77).
#
# The frames of each crossing's worst leak are kept in the crossing's folder under $OUT (default /tmp/stair_border) as leak_worst.png.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SEED=${1:-8}
shift
ONLY=" $* "
OUT=${OUT:-/tmp/stair_border}
rm -rf "$OUT"; mkdir -p "$OUT"
export XDG_DATA_HOME=$OUT/xdg_data XDG_CONFIG_HOME=$OUT/xdg_cfg XDG_CACHE_HOME=$OUT/xdg_cache
LOAD="newgame,healthy,floor:%d,scene:res://scenes/building_floors.tscn,w:60,clear,x:%d,face:%s"
[ -n "${CAST:-}" ] && LOAD="$LOAD,cast:$CAST"
[ -n "${WORN:-}" ] && LOAD="$LOAD,give:$WORN,give:${WORN2:-004},sel:0,ws:is_scavenge_mode:true"
[ -n "${BABY:-}" ] && LOAD="${LOAD/newgame,/newgame,ws:survivor_rule:1,quest:baby:carry,}"
status=0
cross() {   # name floor x face side edge(down|up) [presses: 1 = the stairs, 2 = the banister's jump (a deliberate second press)] [god: 1 = god mode on, the jump costs nothing]
	local name=$1 floor=$2 x=$3 face=$4 side=$5 edge=$6 presses=${7:-1} god=${8:-0}
	[ "$ONLY" != "  " ] && [[ "$ONLY" != *" $name "* ]] && return
	local steps; steps=$(printf "$LOAD" "$floor" "$x" "$face"),god:$god,borderwatch:$side:$edge,w:20,a:move_up
	[ "$presses" -ge 2 ] && steps="$steps,w:4,a:move_up"      # (soon: the second press has 4 s of REAL time, and a busy machine takes longer than that over 20 drawn frames - the watch was BLIND)
	[ "$presses" -eq 0 ] && steps="${steps/,god:/,give:018,god:},w:80"      # a rope in the pack: one press ties it (two and a half seconds) and climbs down (round 87)
	steps="$steps,rec:270:30"
	local log="$OUT/$name.log"
	(cd "$ROOT" && timeout 420 xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 30 res://tools/scene_capture.tscn -- --out="$OUT/$name" --tutorial=0 --seed="$SEED" --steps="$steps" > "$log" 2>&1)
	local code=$?
	local line; line=$(grep "^borderwatch: [A-Z]" "$log" | head -1)
	if grep -q "SCRIPT ERROR\|Parse Error\|unknown step\|nobody called that" "$log"; then line="SCRIPT ERROR - see $log"; code=1; fi
	[ -z "$line" ] && line="no borderwatch line - see $log" && code=1
	printf "%-14s exit=%d  %s\n" "$name" "$code" "$line"
	[ "$code" -ne 0 ] && status=1
}
#     name           floor x    face   side   edge
cross descent_right  15  1185 right  right  down     # floor 15's down stair is at the right end, the arrival is floor 14's up stair (louvre on the right)
cross descent_left   16  168  left   left   down     # floor 16's down stair is at the left end
cross climb_right    14  1150 right  right  up       # floor 14's up stair is at the right end
cross climb_left     15  200  left   left   up       # floor 15's up stair is at the left end
cross vault_right    15  1162 right  right  down  2  # the jump over the banister lands on the same arrival (floor 14's up stair), without the turn: a real jump costs health, so he lands on his backside (round 53s)
cross vault_left     14  188  left   left   down  2
cross vault_soft_right 15 1162 right right  down  2 1  # the same two jumps in god mode, which costs nothing: the landing is the squat (round 53r) - the fall that does not hurt
cross vault_soft_left  14 188  left  left   down  2 1
cross rope_right 15 1162 right right  down  0 1      # down a rope tied to the banister (round 87)
cross rope_left  14 188  left  left   down  0 1
# NOT watched, on purpose: the floor the jump LEAVES (measured: the figure steps up to the banister in front of an open rail and a dark well - no louvred wall to be behind, the same arm that is 6 px over the rail's
# post there is simply in front of it) - and the floor a climb ARRIVES on and the floor a descent LEAVES (no post is defined there; docs/Y_PLANES.md "THE POST"). The lobby's and the hallway's own stairs are not run either.
[ "$status" -eq 0 ] && echo "STAIR BORDER: every crossing CLEAN${CAST:+ ($CAST)}" || echo "STAIR BORDER: FAILED (see above)"
exit $status
