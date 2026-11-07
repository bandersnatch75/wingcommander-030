#!/bin/bash
# Installs the GOG copy of the game (orig/gog) on the C: drive of Hatari (emu/hd), as the
# player would : WC.EXE, SM2.EXE and GAMEDAT\ next to WINGFALC.PRG. Gitignored.
# Usage : scripts/gog_hd.sh [game_folder]   (default : orig/gog)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-$ROOT/orig/gog}"
[ -f "$SRC/WC.EXE" ] || { echo "WC.EXE missing from $SRC" >&2; exit 1; }
mkdir -p "$ROOT/emu/hd/GAMEDAT"
cp "$SRC/WC.EXE" "$SRC/SM2.EXE" "$ROOT/emu/hd/"
cp "$SRC"/GAMEDAT/* "$ROOT/emu/hd/GAMEDAT/"
echo "GOG copy installed in emu/hd ($(ls "$ROOT/emu/hd/GAMEDAT" | wc -l | tr -d ' ') files in GAMEDAT)"
