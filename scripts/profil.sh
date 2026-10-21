#!/bin/bash
# Profil du rendu d'un pas du prototype (cycles et defauts du cache d'instructions, profileur de
# Hatari) : le pas PAS rendu sans fin (-DPROFIL_PAS), profil de 1500 VBL.
# Usage : scripts/profil.sh [PAS [NOMBRE]] ; OPTS : options d'assemblage (defaut : 16 bits, ROT, SALE).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
PAS="${1:-125}"; N="${2:-30}"; T="$(mktemp -d)"
# shellcheck disable=SC2086
tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I src -I build/data ${OPTS:--DMOTEUR=16 -DROT=1 -DSALE=1} \
  -DPROFIL_PAS="$PAS" -o emu/hd/PROFIL.PRG src/proto.s || exit 1
printf 'profile on\nb VBL = 1500 :once :file %s/fin.ini\n' "$T" > "$T/init.ini"
printf 'profile stats\nprofile cycles %s\nprofile i-misses %s\nquit\n' "$N" "$N" > "$T/fin.ini"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
  --parse "$T/init.ini" --run-vbls 1600 --auto 'C:\PROFIL.PRG' > "$T/log.txt" 2>&1 &
H=$!
for _ in $(seq 120); do sleep 1; grep -q "addresses listed" "$T/log.txt" 2>/dev/null && \
  [ "$(grep -c 'addresses listed' "$T/log.txt")" -ge 2 ] && break; done
kill $H 2>/dev/null
sed -n '/Normal RAM/,/used cycles/p' "$T/log.txt" | head -14
sed -n '/> profile cycles/,$p' "$T/log.txt" | cut -c1-140
rm -rf "$T" emu/hd/PROFIL.PRG
