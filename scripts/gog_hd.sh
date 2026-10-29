#!/bin/bash
# Installe la copie GOG du jeu (orig/gog) dans le disque C: de Hatari (emu/hd), comme le ferait
# le joueur : WC.EXE, SM2.EXE et GAMEDAT\ a cote de WINGCOM.PRG. Gitignore.
# Usage : scripts/gog_hd.sh [dossier_game]   (defaut : orig/gog)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-$ROOT/orig/gog}"
[ -f "$SRC/WC.EXE" ] || { echo "WC.EXE absent de $SRC" >&2; exit 1; }
mkdir -p "$ROOT/emu/hd/GAMEDAT"
cp "$SRC/WC.EXE" "$SRC/SM2.EXE" "$ROOT/emu/hd/"
cp "$SRC"/GAMEDAT/* "$ROOT/emu/hd/GAMEDAT/"
echo "Copie GOG installee inside emu/hd ($(ls "$ROOT/emu/hd/GAMEDAT" | wc -l | tr -d ' ') files inside GAMEDAT)"
