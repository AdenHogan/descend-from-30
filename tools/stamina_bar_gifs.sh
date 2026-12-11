#!/bin/bash
# THE STAMINA BAR, SEEN (round 54d): a captioned contact sheet of every look the bar has, and a GIF of one spell of play through it, from the REAL scripts/hud_stamina.gd drawn by the engine's own
# renderer (xvfb + GL) - so a colour, a size or a pulse is judged on the pixels the player gets, not on a drawing of them.
#
#   tools/stamina_bar_gifs.sh OUT_DIR
#
# writes OUT_DIR/stamina_bar_sheet.png and OUT_DIR/stamina_bar.gif (and the raw 1x pixels beside them: sheet.png, sheet_calm.png, t0000.png ..., which you can delete).
# tools/stamina_bar_sheet.gd draws and saves the bars at 1x; tools/stamina_bar_compose.py magnifies them x5 (nearest) and writes the captions; ffmpeg builds the GIF. Needs xvfb-run, godot, ffmpeg, Pillow.
set -u
OUT=${1:?usage: tools/stamina_bar_gifs.sh OUT_DIR}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/xdg_stamina_bar_gifs}
mkdir -p "$OUT"
rm -f "$OUT"/t[0-9]*.png "$OUT"/sheet.png "$OUT"/sheet_calm.png
echo "== drawing the bars (a fixed 25 fps, so the spell of play is exact game time)"
(cd "$ROOT" && timeout 420 xvfb-run -a -s "-screen 0 1152x648x24" godot --rendering-driver opengl3 --fixed-fps 25 res://tools/stamina_bar_sheet.tscn -- --out="$OUT" --mode=both > "$OUT/capture.log" 2>&1)
if grep -q "SCRIPT ERROR\|Parse Error" "$OUT/capture.log"; then echo "   the capture reported an error, see $OUT/capture.log"; exit 1; fi
[ -f "$OUT/sheet.png" ] && [ -f "$OUT/timeline.txt" ] || { echo "   nothing was written, see $OUT/capture.log"; exit 1; }
python3 -I "$ROOT/tools/stamina_bar_compose.py" "$OUT" sheet || exit 1
python3 -I "$ROOT/tools/stamina_bar_compose.py" "$OUT" frames || exit 1
echo "== the GIF"
ffmpeg -y -loglevel error -framerate 25 -start_number 0 -i "$OUT/frames/f%04d.png" \
  -vf "tpad=stop_mode=clone:stop_duration=1.0,split[a][b];[a]palettegen=max_colors=256:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
  -loop 0 "$OUT/stamina_bar.gif" || exit 1
ls -la "$OUT/stamina_bar.gif" "$OUT/stamina_bar_sheet.png" | awk '{printf "   %s  %.2f MB\n", $9, $5/1e6}'
echo "DONE (the raw frames are in $OUT/frames and $OUT/t*.png; delete them when you have the files)"
