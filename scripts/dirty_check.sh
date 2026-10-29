#!/bin/bash
# Verifie les rectangles sales du prototype (-DDIRTY=1) : pour chaque pas n, les pas 0 a n sont
# rendus a la suite dans les deux ecrans (-DFREEZE=n -DSEQUENCE=1), avec et sans DIRTY ; captures
# comparees au pixel pres (identiques attendues). Usage : scripts/dirty_check.sh [PAS...]
# OPTS : options communes (defaut : -DENGINE=16 -DROT=1).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
make -s >/dev/null || exit 1
OPTS="${OPTS:--DENGINE=16 -DROT=1}"
D=shots/sale; mkdir -p $D/ref $D/sale
wrong=0
for n in ${@:-3 51 125 200 249}; do
  for v in ref sale; do
    o=""; [ $v = sale ] && o="-DDIRTY=1"
    # shellcheck disable=SC2086
    tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I src -I build/data $OPTS $o \
      -DFREEZE=$n -DSEQUENCE=1 -o emu/hd/DIRTYV.PRG src/proto.s || exit 1
    scripts/shot.sh DIRTYV.PRG $((500 + 2 * n)) $D/$v/step$n.png >/dev/null || exit 1
  done
done
rm -f emu/hd/DIRTYV.PRG
tools/venv/bin/python tools-py/compare_png.py $D/ref $D/sale
