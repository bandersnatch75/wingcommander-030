#!/bin/bash
# Test de l'IA et des combats en 68030 (src/ia.i, src/combat.i) contre le modele (ia.py), sur des
# etats de parties reelles et des variantes forcees : test_ia68.py ecrit les cas par lots (memoire
# du Falcon : build/data/iat_lots) ; pour chaque lot, IAT.PRG calcule les cas dans Hatari et ecrit
# C:\IAT.BIN (segment des donnees apres chaque appel) ; test_ia68.py compare ensuite au modele.
# Usage : scripts/ia68_test.sh [GRAINE [OPS]] (OPS : numeros d'operations separes par des
# virgules, voir test_ia68.py) ; ETATS=1 : recapturer les etats (capture_combat.py, ~4 min) ;
# VBL : duree maximale d'un lot (defaut 400000 ; Hatari s'arrete a la fin du calcul : NatFeats).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
PY=tools/venv/bin/python
if [ -n "$STATES" ] || [ ! -f build/data/states_combat.npz ]; then
  $PY tools-py/wc/capture_combat.py 8 1000 || exit 1
fi
$PY tools-py/wc/test_ia68.py case "${1:-1}" ${2:+"$2"} || exit 1
LOTS=build/data/iat_lots
for ((n = 0; n < $(cat $LOTS/LOTS.TXT); n++)); do
  cp $LOTS/LOT$n.BIN build/data/iat.bin
  rm -f build/tests/IAT.PRG
  make -s build/tests/IAT.PRG IAT_OPTS=-DARRET_HATARI=1 || exit 1
  rm -f emu/hd/IAT.BIN
  SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
    --sound off --fast-forward on --natfeats on --run-vbls "${VBL:-400000}" \
    --auto "C:\\IAT.PRG" >/dev/null 2>&1
  mv emu/hd/IAT.BIN $LOTS/LEAVE$n.BIN 2>/dev/null
done
$PY tools-py/wc/test_ia68.py compare
