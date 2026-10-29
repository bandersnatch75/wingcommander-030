#!/bin/bash
# Mesure de src/echelle.i (reduction tournee, 16 bits, ECHB) par plage d'echelles : pour chaque
# plage, N cas tires (tools-py/wc/test_echelle.py), temps moyen par image (us, Hatari).
# Usage : scripts/echelle_mesure.sh ["PLAGES"] (defaut "8 48,48 128,128 256" ; echelle 8.8) ;
# OPTS : options de plus pour l'assemblage (variante a comparer).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
IFS=',' read -ra LP <<< "${1:-8 48,48 128,128 256}"
for plage in "${LP[@]}"; do
  tools/venv/bin/python tools-py/wc/test_echelle.py cas "${N:-150}" 7 $plage >/dev/null || exit 1
  # shellcheck disable=SC2086
  tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I src -I build/data -DSCL_BPP=2 -DBENCH=1 \
    $OPTS -o emu/hd/ECHMES.PRG src/echt.s || exit 1
  r=$(SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off \
    --fast-forward on --conout 2 --run-vbls 8000 --auto 'C:\ECHMES.PRG' 2>/dev/null \
    | tr -d '\r' | grep -a -o '[0-9]* us')
  echo "echelles $plage : $r par image"
done
rm -f emu/hd/ECHMES.PRG
rm -f build/tests/ECHT.PRG build/tests/ECHT16.PRG build/tests/ECHB.PRG   # (cas changes)
