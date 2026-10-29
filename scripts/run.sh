#!/bin/bash
# Runs a program in Hatari (interactive window).
# Usage : scripts/run.sh [PROG.PRG]   (default DEMO.PRG)
source "$(dirname "$0")/hatari-common.sh"
PRG="${1:-DEMO.PRG}"
make -C "$ROOT" -s || exit 1
# Sound : emulation synchronised on the sound card and buffer of 20 ms (without them, crackles in real
# time, mostly during the intro ; the sound produced by the emulated Falcon is clean, checked by
# recording : scripts/sound.sh)
# SOUND_OPTS replaces these settings (latency trials), e.g. :
#   SOUND_OPTS="--sound-sync on --sound-buffer-size 20" scripts/run.sh DEMO.PRG
read -r -a SND <<< "${SOUND_OPTS:---sound-sync on --sound-buffer-size 20}"
# JOYPAD=1 : joypad A (STE/Jaguar) emulated on the keyboard (keys of [Joystick2] in hatari.cfg :
# arrows, A = right Ctrl, B, C, digits) ; the arrows then no longer go to the Atari keyboard.
JOY=(); [ -n "$JOYPAD" ] && JOY=(--joy2 keys)
# Mouse grabbed in the window (bar, barracks : otherwise the cursor leaves the window) ; AltGr+M
# (right Option + M on a Mac) releases it / grabs it again ; NO_GRAB=1 : not grabbed.
GRAB=(--grab); [ -n "$NO_GRAB" ] && GRAB=()
exec "$HATARI" "${HATARI_OPTS[@]}" --zoom 2 "${SND[@]}" "${JOY[@]}" "${GRAB[@]}" \
  --auto "C:\\$PRG"
