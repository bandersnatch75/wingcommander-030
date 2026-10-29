#!/bin/bash
# Test de src/flight.i (logique du vol, 68030) contre le modele Python (tools-py/wc/flight.py, ia.py) :
# VOLT.PRG calcule les cas de build/data/volt.bin dans Hatari et ecrit C:\VOLT.BIN, compare ensuite
# cas par cas au modele. Usage : scripts/flight68_test.sh [N [GRAINE]] (N cas par operation) ; VBL :
# duree maximale (defaut 3000).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
tools/venv/bin/python tools-py/wc/test_flight68.py case "${1:-500}" "${2:-1}" || exit 1
rm -f build/tests/VOLT.PRG
make -s build/tests/VOLT.PRG || exit 1
rm -f emu/hd/VOLT.BIN
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --run-vbls "${VBL:-3000}" --auto "C:\\VOLT.PRG" >/dev/null 2>&1
tools/venv/bin/python tools-py/wc/test_flight68.py compare
