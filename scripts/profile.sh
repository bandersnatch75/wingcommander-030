#!/bin/bash
# Profil du rendu d'un pas du prototype (profileur de Hatari, VBL 1000 a 2000 : pas le demarrage
# d'EmuTOS) : le pas PAS rendu sans fin (-DPROFILE_STEP) ; cycles, instructions et defauts du cache
# d'instructions par routine (tools-py/profile_symbols.py), puis les N adresses les plus couteuses.
# Usage : scripts/profile.sh [PAS [N]] ; OPTS : options d'assemblage (defaut : 16 bits, ROT, DIRTY).
# GARDE=fichier : copie du profil complet (adresses).
source "$(dirname "$0")/hatari-common.sh"
cd "$ROOT" || exit 1
STEP="${1:-125}"; N="${2:-20}"; T="$(mktemp -d)"
# shellcheck disable=SC2086
tools/bin/vasmm68k_mot -m68030 -Ftos -quiet -I src -I build/data ${OPTS:--DENGINE=16 -DROT=1 -DDIRTY=1} \
  -DPROFILE_STEP="$STEP" -o emu/hd/PROFIL.PRG src/proto.s || exit 1
printf 'b VBL = 1000 :once :file %s/begin.ini\n' "$T" > "$T/init.ini"
printf 'symbols prg\nprofile on\nb VBL = 2000 :once :file %s/over.ini\n' "$T" > "$T/begin.ini"
printf 'profile save %s/prof.txt\nprofile cycles %s\nquit\n' "$T" "$N" > "$T/over.ini"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" --sound off --fast-forward on \
  --parse "$T/init.ini" --run-vbls 2100 --auto 'C:\PROFIL.PRG' > "$T/log.txt" 2>&1 &
H=$!
for _ in $(seq 150); do sleep 1; grep -q "addresses listed" "$T/log.txt" 2>/dev/null && break; done
sleep 1; kill $H 2>/dev/null
tools/venv/bin/python tools-py/profile_symbols.py "$T/prof.txt" 25
sed -n '/> profile cycles/,/addresses listed/p' "$T/log.txt" | cut -c1-140
[ -n "$GARDE" ] && cp "$T/prof.txt" "$GARDE"
rm -rf "$T" emu/hd/PROFIL.PRG
