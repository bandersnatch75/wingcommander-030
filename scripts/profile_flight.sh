#!/bin/bash
# Profil de VOL.PRG en vol (profileur de Hatari) : commandes simulees (-DAUTOTEST=1 -DPROFILE : sans
# Echap au tour 400), VBL DEBUT a FIN (defaut 600 a 1100 : apres le demarrage d'EmuTOS et le
# lancement) ; cycles, instructions et defauts du cache d'instructions par routine
# (tools-py/profile_symbols.py), puis les N adresses les plus couteuses.
# Usage : scripts/profile_flight.sh [DEBUT [FIN [N]]] ; OPTS : options d'assemblage en plus.
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
DEBUT="${1:-600}"; END="${2:-1100}"; N="${3:-20}"; T="$(mktemp -d)"
make -s build/data/images.bin build/data/flight_state.bin build/data/mission.bin || exit 1
# shellcheck disable=SC2086
tools/bin/vasmm68k_mot -m68030 -Ftos -quiet -I src -I build/data -DAUTOTEST=1 -DPROFILE=1 $OPTS \
  -o emu/hd/PROFIL.PRG src/flight_game.s || exit 1
printf 'b VBL = %s :once :file %s/begin.ini\n' "$DEBUT" "$T" > "$T/init.ini"
printf 'symbols prg\nprofile on\nb VBL = %s :once :file %s/over.ini\n' "$END" "$T" > "$T/begin.ini"
printf 'profile save %s/prof.txt\nprofile cycles %s\nquit\n' "$T" "$N" > "$T/over.ini"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
  --parse "$T/init.ini" --run-vbls $((END + 100)) --auto 'C:\PROFIL.PRG' > "$T/log.txt" 2>&1 &
H=$!
for _ in $(seq 150); do sleep 1; grep -q "addresses listed" "$T/log.txt" 2>/dev/null && break; done
sleep 1; kill $H 2>/dev/null
tools/venv/bin/python tools-py/profile_symbols.py "$T/prof.txt" 30
sed -n '/> profile cycles/,/addresses listed/p' "$T/log.txt" | cut -c1-140
[ -n "$GARDE" ] && cp "$T/prof.txt" "$GARDE"
rm -rf "$T" emu/hd/PROFIL.PRG
