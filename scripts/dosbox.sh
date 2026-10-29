#!/bin/bash
# Lance l'original PC (copie GOG) dans le DOSBox fourni par GOG, en fenetre, pour l'observer et
# l'enregistrer. Disque C: = emu/dosbox/c (copie de orig/gog : les sauvegardes n'y touchent pas),
# captures (Ctrl+Option+F5 : AVI ; Ctrl+F5 : image) dans emu/dosbox/capture.
# Usage : scripts/dosbox.sh [CYCLES] [wc|sm2]   (defaut : 4000, comme GOG ; wc)
#   Ctrl+F11 / Ctrl+F12 : cycles -/+ 1000 en cours de jeu (affiches dans le titre de la fenetre).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="/Applications/Wing Commander.app/Contents/Resources"
CYCLES="${1:-4000}"; GAME="${2:-wc}"
D="$ROOT/emu/dosbox"
mkdir -p "$D/capture"
[ -f "$D/c/WC.EXE" ] || { mkdir -p "$D/c"; cp -R "$ROOT/orig/gog/GAMEDAT" "$ROOT/orig/gog/"*.EXE "$ROOT/orig/gog/"*.CFG "$D/c/"; }
cat > "$D/wc.conf" <<CONF
[sdl]
fullscreen=false
autolock=false
[dosbox]
captures=$D/capture
[cpu]
cycles=$CYCLES
[autoexec]
mount C "$D/c"
c:
loadfix -1 $GAME
exit
CONF
cd "$APP"
# reglages de GOG (son, machine...), puis les notres (la derniere configuration l'emporte)
DYLD_LIBRARY_PATH="$APP/dosbox/" exec ./dosbox/dosbox -conf game/dosboxWC.conf -conf "$D/wc.conf"
