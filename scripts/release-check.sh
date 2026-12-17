#!/bin/bash
# Before every release: the program of the release run under Hatari in the 4 key configurations
# (Falcon 16 MHz / 68030 32 MHz + fast RAM, RGB / VGA ; TT=1 : WINGTT.PRG on the TT too), to catch the
# obvious bugs (wrong colours, a palette left over, a crash, a black screen). A copy of emu/hd (the
# converted WCDATA) gets the release's WINGFALC.PRG ; no key : the sound's choice (10 s), the
# introduction, the title, the attract demo (a flight). Captures every STEP VBLs, one contact sheet per
# configuration in shots/rcheck/. Look at them all. (32 MHz + fast RAM : Hatari's captures may show a
# stale frame : a doubt is checked with breakpoints, not with a capture.)
# Usage: scripts/release-check.sh [RELEASE_FOLDER] (default: build/release/WINGCOM)
cd "$(dirname "$0")/.."
ROOT="$PWD"
REL="${1:-$ROOT/build/release/WINGCOM}"
V0="${V0:-400}"; N="${N:-12}"; STEP="${STEP:-500}"
OUT="$ROOT/shots/rcheck"; mkdir -p "$OUT"; rm -f "$OUT"/*.png
T="$(mktemp -d)"; mkdir "$T/hd"
cp -R "$ROOT/emu/hd/WCDATA" "$T/hd/" || exit 1
cp -R "$REL/DATA" "$T/hd/" || exit 1
cp "$REL/WINGFALC.PRG" "$REL/WINGTT.PRG" "$T/hd/" || exit 1
CONFIGS=("f16-rgb|||WINGFALC" "f16-vga|MONITOR=vga||WINGFALC"
         "f32fast-rgb|CPUCLOCK=32|--ttram 64 --addr24 off|WINGFALC"
         "f32fast-vga|MONITOR=vga CPUCLOCK=32|--ttram 64 --addr24 off|WINGFALC")
[ -n "$TT" ] && CONFIGS+=("tt-vga|MACHINE=tt||WINGTT")
for c in "${CONFIGS[@]}"; do
  IFS='|' read -r name vars extra prg <<< "$c"
  echo "== $name"
  env $vars HATARI_EXTRA="$extra" HD="$T/hd" \
    scripts/series.sh $prg.PRG $V0 $N $STEP "$T/$name" > /dev/null || echo "   FAILED: $name"
  tools/venv/bin/python -I - "$T/$name" "$OUT/$name.png" "$name" <<'EOF'
import sys, glob, os
from PIL import Image, ImageDraw
src, out, name = sys.argv[1:4]
files = sorted(glob.glob(os.path.join(src, "v*.png")))
if not files: sys.exit(0)
W, H, C = 320, 200, 4
rows = (len(files) + C - 1) // C
sheet = Image.new("RGB", (C * W, rows * (H + 12) + 14), (40, 40, 40))
d = ImageDraw.Draw(sheet); d.text((4, 1), name, fill=(255, 255, 0))
for i, f in enumerate(files):
    im = Image.open(f).convert("RGB").resize((W, H))
    x, y = (i % C) * W, 14 + (i // C) * (H + 12)
    sheet.paste(im, (x, y)); d.text((x + 4, y + H), os.path.basename(f)[1:5] + " VBL", fill=(200, 200, 200))
sheet.save(out)
EOF
done
rm -rf "$T"
echo "contact sheets in $OUT"
