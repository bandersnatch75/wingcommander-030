#!/bin/bash
# Etude du DSP en coprocesseur (docs/dsp_geometrie.md) : src/geom.a56 (fmul, fdiv, longueur) contre
# le modele (flight.py) dans Hatari, et temps du DSP (aller-retour) et du 68030 sur les memes cas.
# Usage : scripts/geom_test.sh [N [GRAINE]] (N cas par operation, defaut 3000) ; VBL : duree maximale.
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
tools/venv/bin/python tools-py/wc/test_geom.py case "${1:-3000}" "${2:-1}" || exit 1
rm -f build/tests/DSPT.PRG
make -s build/tests/DSPT.PRG || exit 1
rm -f emu/hd/DSPT.BIN
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --run-vbls "${VBL:-6000}" --auto "C:\\DSPT.PRG" >/dev/null 2>&1
tools/venv/bin/python tools-py/wc/test_geom.py compare
