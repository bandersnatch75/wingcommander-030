#!/bin/bash
# Measure of src/scale.i (turned reduction, 16 bits, ECHB) per range of scales : for each
# range, N cases drawn (tools-py/wc/test_scale.py), average time per image (us, Hatari).
# Usage : scripts/scale_measure.sh ["RANGES"] (default "8 48,48 128,128 256" ; scale 8.8) ;
# OPTS : additional options for the assembly (variant to compare).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
IFS=',' read -ra LP <<< "${1:-8 48,48 128,128 256}"
for range_ in "${LP[@]}"; do
  tools/venv/bin/python tools-py/wc/test_scale.py case "${N:-150}" 7 $range_ >/dev/null || exit 1
  # shellcheck disable=SC2086
  tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I src -I build/data -DSCL_BPP=2 -DBENCH=1 \
    $OPTS -o emu/hd/ECHMES.PRG src/scale_t.s || exit 1
  r=$(SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off \
    --fast-forward on --conout 2 --run-vbls 8000 --auto 'C:\ECHMES.PRG' 2>/dev/null \
    | tr -d '\r' | grep -a -o '[0-9]* us')
  echo "scales $range_ : $r per image"
done
rm -f emu/hd/ECHMES.PRG
rm -f build/tests/ECHT.PRG build/tests/ECHT16.PRG build/tests/ECHB.PRG   # (cases changed)
