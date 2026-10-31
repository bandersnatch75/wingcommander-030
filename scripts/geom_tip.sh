#!/bin/bash
# Projection on the DSP (docs/dsp_geometry.md), end to end in Hatari : VOLA (simulated
# commands, one frame every IMG turns, default 2) without then with -DDSP_GEOM, sum of the DGROUP after
# each turn (-DSUM_STATE -> C:\SOMME.BIN) : both sequences must be identical. OPTS : options of both
# (e.g. "-DCAMPAIGN=1 -DAUTOPILOT=1 -DAP_REPEAT=1") ; OPTS_B : of the second (default -DDSP_GEOM=1).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
make -s build/data/geom.dsp build/data/loader.boot build/data/geom_tab.bin || exit 1
for name in ref dsp; do
  opt="$OPTS"; [ $name = dsp ] && opt="$OPTS ${OPTS_B:--DDSP_GEOM=1}"
  tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I src -I build/data -DAUTOTEST=1 -DSUM_STATE=1 \
    -DIMAGE_EVERY=${IMG:-2} $opt -o emu/hd/VOLS.PRG src/flight_game.s || exit 1
  rm -f emu/hd/SOMME.BIN
  SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
    --run-vbls "${VBL:-6000}" --auto "C:\\VOLS.PRG" >/dev/null 2>&1
  mv emu/hd/SOMME.BIN build/somme_$name.bin || exit 1
done
rm -f emu/hd/VOLS.PRG
tools/venv/bin/python - <<P
import struct
a = open("build/somme_ref.bin", "rb").read(); b = open("build/somme_dsp.bin", "rb").read()
n = min(len(a), len(b)) // 4
x, y = struct.unpack(">%dL" % n, a[:4 * n]), struct.unpack(">%dL" % n, b[:4 * n])
d = [i for i in range(n) if x[i] != y[i]]
print(f"{len(a) // 4} and {len(b) // 4} turns : " + ("DGROUP identical at each turn" if not d and len(a) == len(b)
      else f"first gap at turn {d[0] + 1} ({len(d)} different turns)" if d else "different lengths"))
P
