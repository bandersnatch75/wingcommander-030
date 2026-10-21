#!/bin/bash
# Test de src/echelle.i (68030) contre tools-py/wc/echelle.py : ECHT.PRG (ou ECHT16.PRG avec
# BPP=2) dessine les cas de build/data/echt.bin dans Hatari et ecrit C:\ECHT.BIN, compare ensuite
# cas par cas au modele. Usage : scripts/echelle_test.sh [N [GRAINE]] (nouveaux cas : N tires) ;
# BPP=2 : sortie 16 bits (agrandissement compris) ; S="SMIN SMAX" : plage d'echelles des cas tires
# (8.8, ex. S="256 1024" : agrandissement) ; VBL : duree maximale (defaut 6000).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
if [ -n "$1" ]; then
  tools/venv/bin/python tools-py/wc/test_echelle.py cas "$1" "${2:-1}" ${S:-} || exit 1
  # (make compare les dates a la seconde : sans cela, un ECHT.PRG fait dans la meme seconde
  #  garderait les anciens cas)
  rm -f build/tests/ECHT.PRG build/tests/ECHT16.PRG build/tests/ECHB.PRG
fi
PRG=ECHT; [ "${BPP:-1}" = 2 ] && PRG=ECHT16
make -s "build/tests/$PRG.PRG" || exit 1
rm -f emu/hd/ECHT.BIN
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --run-vbls "${VBL:-6000}" --auto "C:\\$PRG.PRG" >/dev/null 2>&1
tools/venv/bin/python tools-py/wc/test_echelle.py comparer "${BPP:-1}"
