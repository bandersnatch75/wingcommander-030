#!/bin/bash
# DSP profile under Hatari between two VBLs: instruction counts and cycles per address, saved
# then summed per routine (labels of the a56 source) by tools-py/dspprof.py.
# Usage: scripts/dspprof.sh PROG.PRG VBL0 VBL1 [src.a56]   (default src/opl.a56; Velocity's PROTOD under
# Hatari: one frame per VBL, the per-frame figures are real-Falcon ms)
# Hatari's DSP runs twice as fast as the real one (DSPSPEED): real time = Hatari time x 2.
source "$(dirname "$0")/hatari-common.sh"
PRG="$1"; V0="$2"; V1="$3"; SRC="${4:-$ROOT/src/opl.a56}"
make -C "$ROOT" -s || exit 1
D="$(mktemp -d)"
echo "dspprofile on" > "$D/on.ini"
echo "dspprofile save $D/prof.txt" > "$D/off.ini"
printf "b VBL = %s :trace :once :file %s\nb VBL = %s :trace :once :file %s\n" \
  "$V0" "$D/on.ini" "$V1" "$D/off.ini" > "$D/init.ini"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off \
  --fast-forward on --parse "$D/init.ini" --run-vbls $((V1 + 2)) --auto "C:\\$PRG" > "$D/log.txt" 2>&1
[ -s "$D/prof.txt" ] || { tail -20 "$D/log.txt" >&2; rm -rf "$D"; exit 1; }
"$ROOT/tools/venv/bin/python" "$ROOT/tools-py/dspprof.py" "$D/prof.txt" "$SRC" $((V1 - V0))
rm -rf "$D"
