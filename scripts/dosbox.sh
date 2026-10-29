#!/bin/bash
# Runs the PC original (GOG copy) in the DOSBox provided by GOG, in a window, to watch and
# record it. Drive C: = emu/dosbox/c (copy of orig/gog : the saves do not touch it),
# captures (Ctrl+Option+F5 : AVI ; Ctrl+F5 : image) in emu/dosbox/capture.
# Usage : scripts/dosbox.sh [CYCLES] [wc|sm2]   (default : 4000, like GOG ; wc)
#   Ctrl+F11 / Ctrl+F12 : cycles -/+ 1000 during the game (shown in the title of the window).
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
# settings of GOG (sound, machine...), then ours (the last configuration wins)
DYLD_LIBRARY_PATH="$APP/dosbox/" exec ./dosbox/dosbox -conf game/dosboxWC.conf -conf "$D/wc.conf"
