#!/bin/bash
# The TT's sound as the game makes it (VOLTTAL : VOLTTAC with the AdLib on the 68030, -DO68_LOG : the writes the 68030 took and the
# bytes given to the DMA) against opl2.Tt fed with the same writes before the same blocks (tools-py/wc/test_opl68.py live) : every
# byte. Usage : scripts/opl68_live.sh [VBL] (default 1500)
MACHINE=tt
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
V="${1:-1500}"; D="$ROOT/build/opl68live"; mkdir -p "$D"
make -s build/tests/VOLTTAL.PRG >/dev/null || exit 1
run() {
  SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
    --parse "$D/b.ini" --run-vbls $((V+5)) --auto 'C:\VOLTTAL.PRG' > "$D/log.txt" 2>&1
}
printf 'm $3e0-$3f0\n' > "$D/cmd.ini"                                   # (first : where the logs are, how far)
echo "b VBL = $V :once :quiet :trace :file $D/cmd.ini" > "$D/b.ini"
run
read -r W O WA OA < <(grep -a -m1 "^000003E0:" "$D/log.txt" | awk '{print $2$3$4$5, $6$7$8$9, $10$11$12$13, $14$15$16$17}')
[ -n "$OA" ] || { echo "no log at VBL $V"; exit 1; }
printf 'savebin %s/LOG.BIN $%s %d\nsavebin %s/OUT.BIN $%s %d\n' "$D" "$WA" $((16#$W-16#$WA)) "$D" "$OA" $((16#$O-16#$OA)) > "$D/cmd.ini"
rm -f "$D/LOG.BIN" "$D/OUT.BIN"
run
tools/venv/bin/python tools-py/wc/test_opl68.py live "$D"
