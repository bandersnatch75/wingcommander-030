#!/bin/bash
# Test of the AI and of the combats in 68030 (src/ia.i, src/combat.i) against the model (ia.py), on
# states of real games and forced variants : test_ia68.py writes the cases in lots (memory
# of the Falcon : build/data/iat_lots) ; for each lot, IAT.PRG computes the cases in Hatari and writes
# C:\IAT.BIN (data segment after each call) ; test_ia68.py then compares with the model.
# Usage : scripts/ia68_test.sh [SEED [OPS]] (OPS : numbers of operations separated by
# commas, see test_ia68.py) ; STATES=1 : capture the states again (capture_combat.py, ~4 min) ;
# VBL : maximum duration of a lot (default 400000 ; Hatari stops at the end of the computation : NatFeats).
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
  make -s build/tests/IAT.PRG IAT_OPTS=-DHATARI_STOP=1 || exit 1
  rm -f emu/hd/IAT.BIN
  SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
    --sound off --fast-forward on --natfeats on --run-vbls "${VBL:-400000}" \
    --auto "C:\\IAT.PRG" >/dev/null 2>&1
  mv emu/hd/IAT.BIN $LOTS/OUTPUT$n.BIN 2>/dev/null
done
$PY tools-py/wc/test_ia68.py compare
