#!/bin/bash
# Lance un programme dans Hatari (fenetre interactive).
# Usage : scripts/run.sh [PROG.PRG]   (defaut DEMO.PRG)
source "$(dirname "$0")/hatari-common.sh"
PRG="${1:-DEMO.PRG}"
make -C "$ROOT" -s || exit 1
# Son : emulation calee sur la carte son et tampon de 20 ms (sans eux, des craquements en temps
# reel, surtout pendant l'intro ; le son produit par le Falcon emule est propre, verifie par
# enregistrement : scripts/sound.sh)
# SON_OPTS remplace ces reglages (essais de latence), ex. :
#   SON_OPTS="--sound-sync on --sound-buffer-size 20" scripts/run.sh DEMO.PRG
read -r -a SON <<< "${SOUND_OPTS:---sound-sync on --sound-buffer-size 20}"
# JOYPAD=1 : joypad A (STE/Jaguar) emule au clavier (touches de [Joystick2] dans hatari.cfg :
# fleches, A = Ctrl droit, B, C, chiffres) ; les fleches ne vont alors plus au clavier Atari.
JOY=(); [ -n "$JOYPAD" ] && JOY=(--joy2 keys)
# Mouse grabbed in the window (bar, barracks : otherwise the cursor leaves the window) ; AltGr+M
# (right Option + M on a Mac) releases it / grabs it again ; NO_GRAB=1 : not grabbed.
GRAB=(--grab); [ -n "$NO_GRAB" ] && GRAB=()
exec "$HATARI" "${HATARI_OPTS[@]}" --zoom 2 "${SON[@]}" "${JOY[@]}" "${GRAB[@]}" \
  --auto "C:\\$PRG"
