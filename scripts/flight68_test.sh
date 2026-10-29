#!/bin/bash
# Test of src/flight.i (flight logic, 68030) against the Python model (tools-py/wc/flight.py, ia.py) :
# VOLT.PRG computes the cases of build/data/volt.bin in Hatari and writes C:\VOLT.BIN, then compared
# case by case with the model. Usage : scripts/flight68_test.sh [N [SEED]] (N cases per operation) ; VBL :
# maximum duration (default 3000).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
tools/venv/bin/python tools-py/wc/test_flight68.py case "${1:-500}" "${2:-1}" || exit 1
rm -f build/tests/VOLT.PRG
make -s build/tests/VOLT.PRG || exit 1
rm -f emu/hd/VOLT.BIN
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --run-vbls "${VBL:-3000}" --auto "C:\\VOLT.PRG" >/dev/null 2>&1
tools/venv/bin/python tools-py/wc/test_flight68.py compare
