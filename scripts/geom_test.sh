#!/bin/bash
# Study of the DSP as a coprocessor (docs/dsp_geometry.md) : src/geom.a56 (fmul, fdiv, length) against
# the model (flight.py) in Hatari, and time of the DSP (round trip) and of the 68030 on the same cases.
# Usage : scripts/geom_test.sh [N [SEED]] (N cases per operation, default 3000) ; VBL : maximum duration.
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
tools/venv/bin/python tools-py/wc/test_geom.py case "${1:-3000}" "${2:-1}" || exit 1
rm -f build/tests/DSPT.PRG
make -s build/tests/DSPT.PRG || exit 1
rm -f emu/hd/DSPT.BIN
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  --sound off --fast-forward on --run-vbls "${VBL:-6000}" --auto "C:\\DSPT.PRG" >/dev/null 2>&1
tools/venv/bin/python tools-py/wc/test_geom.py compare
