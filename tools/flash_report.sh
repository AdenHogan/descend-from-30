#!/usr/bin/env bash
# The whole reduce-flashing measurement in one go (docs/FLASHING.md): captures the Seam (dark corridor and lit), the fuse box (night and day) and the floor's own fire,
# each with "reduce flashing" off and on (the fire: off only), measures every capture with tools/flash_measure.py and prints one table row each.
#
#   tools/flash_report.sh <out_dir>        (~35 min on the cloud container: ~3.5 min of software rendering per capture; frames are deleted once measured unless KEEP=1)
#
# Reads and writes nothing of the player's (the capture tool uses the test sandbox).
set -uo pipefail
OUT=${1:?out dir}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$OUT"
python3 "$ROOT/tools/flash_measure.py" --selftest > "$OUT/selftest.txt" || { echo "the screen's own self-test failed: $(grep FAIL "$OUT/selftest.txt")"; exit 1; }
: > "$OUT/results.jsonl"
run_one() {   # kind calm run
  local name="$1_r$3_c$2" dir="$OUT/$1_r$3_c$2"
  if [ -s "$OUT/$name.json" ]; then echo "$name: already measured"; return; fi
  "$ROOT/tools/flash_capture.sh" "$1" "$2" "$3" "$dir" || { echo "$name: capture FAILED"; return; }
  python3 "$ROOT/tools/flash_measure.py" "$dir" --csv "$OUT/$name.csv" --map "$OUT/$name.map.png" > "$OUT/$name.txt"
  python3 "$ROOT/tools/flash_measure.py" "$dir" --json > "$OUT/$name.json"
  cat "$OUT/$name.txt"
  [ "${KEEP:-0}" = "1" ] || rm -rf "$dir"
}
for kind in seam fuse; do
  for run in 3 1; do
    for calm in 0 1; do run_one "$kind" "$calm" "$run"; done
  done
done
run_one fire 0 3
echo "FLASH-REPORT-DONE"
