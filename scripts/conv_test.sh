#!/bin/bash
# Test of the 68030 converter (src/convert.i) : CONVT.PRG run in Hatari (fast forward) reads the player's
# copy on drive C: (emu/hd/WC.EXE, emu/hd/GAMEDAT\) and writes emu/hd/CONV\*.DAT ; each one compared to
# the bit with the file made by the Python tools (emu/hd/WCDATA\*.DAT, make_datafiles.py).
# Usage : scripts/conv_test.sh [VBL]   (VBL : length of the run, default 1500)
source "$(dirname "$0")/hatari-common.sh"
rm -rf "$ROOT/emu/hd/CONV"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
  --conout 2 --run-vbls "${1:-1500}" --auto "C:\\CONVT.PRG" 2>&1 | grep -a "CONVT\|missing\|version" | tr -d '\r'
ok=0; bad=0
for f in "$ROOT"/emu/hd/CONV/*.DAT; do
  [ -e "$f" ] || { echo "no file written"; exit 1; }
  n=$(basename "$f")
  if cmp -s "$f" "$ROOT/emu/hd/WCDATA/$n"; then echo "$n : identical"; ok=$((ok+1))
  else echo "$n : DIFFERENT ($(cmp "$f" "$ROOT/emu/hd/WCDATA/$n" | head -1))"; bad=$((bad+1)); fi
done
echo "$ok identical, $bad different"
[ $bad -eq 0 ]
