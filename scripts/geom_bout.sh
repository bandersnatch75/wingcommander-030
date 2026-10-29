#!/bin/bash
# Projection sur le DSP (docs/dsp_geometrie.md), de bout en bout dans Hatari : VOLA (commandes
# simulees, une image tous les IMG tours, defaut 2) sans puis avec -DDSP_GEOM, somme du DGROUP apres
# chaque tour (-DSOMME_ETAT -> C:\SOMME.BIN) : les deux suites doivent etre identiques.
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
make -s build/data/geom.dsp build/data/loader.boot build/data/geom_tab.bin || exit 1
for name in ref dsp; do
  opt=""; [ $name = dsp ] && opt="-DDSP_GEOM=1"
  tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I src -I build/data -DAUTOTEST=1 -DSOMME_ETAT=1 \
    -DIMAGE_SUR=${IMG:-2} $opt -o emu/hd/VOLS.PRG src/flight_game.s || exit 1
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
print(f"{len(a) // 4} et {len(b) // 4} turns : " + ("DGROUP identique a chaque turn" if not d and len(a) == len(b)
      else f"first gap au turn {d[0] + 1} ({len(d)} turns differents)" if d else "longueurs differentes"))
P
