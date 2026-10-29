#!/bin/bash
# Test of the functions of an object of src/flight.i (68030) against the model, on states of real
# games : VOLO.PRG computes the cases of build/data/volo.bin in Hatari (C:\VOLO.BIN), then compared
# with the model. Usage : scripts/flight68_object.sh [SEED] ; STATES=n : capture again n states per
# opponent (build/data/states_real.npz, else reused) ; VBL : maximum duration (default 20000).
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
