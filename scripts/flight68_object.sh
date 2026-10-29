#!/bin/bash
# Test des fonctions d'un objet de src/flight.i (68030) contre le modele, sur des etats de parties
# reelles : VOLO.PRG calcule les cas de build/data/volo.bin dans Hatari (C:\VOLO.BIN), compares
# ensuite au modele. Usage : scripts/flight68_object.sh [GRAINE] ; ETATS=n : recapturer n etats par
# adversaire (build/data/states_real.npz, sinon reutilise) ; VBL : duree maximale (defaut 20000).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
PY=tools/venv/bin/python
if [ -n "$STATES" ] || [ ! -f build/data/states_real.npz ]; then
  $PY tools-py/wc/test_objet68.py states "${STATES:-6}" || exit 1
fi
$PY tools-py/wc/test_objet68.py case "${1:-1}" || exit 1
rm -f build/tests/VOLO.PRG
make -s build/tests/VOLO.PRG || exit 1
rm -f emu/hd/VOLO.BIN
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --run-vbls "${VBL:-20000}" --auto "C:\\VOLO.PRG" >/dev/null 2>&1
$PY tools-py/wc/test_objet68.py compare
