#!/bin/bash
# Key sequence test : runs a program without a window, in real time (no fast forward), with key
# presses (down, then up 0.15 s later) at t seconds after the start, and captures every STEP VBLs.
# Usage : scripts/keyseq.sh PROG.PRG "t:code t:code ..." VBL_FIRST COUNT STEP OUTDIR
#   code : ST key code in decimal (31 = S, 28 = Return) ; captures OUTDIR/vNNNNN.png
#   SOUND=1 : with the sound (the DSP's output played : Paula, the AdLib) ; LOG=file : Hatari's output ;
#   DBG="VBL|cmd;cmd" : debugger commands at that VBL (their output in LOG)

source "$(dirname "$0")/hatari-common.sh"
PRG="$1"; SEQ="$2"; V0="$3"; N="$4"; STEP="$5"; OUT="$6"
mkdir -p "$OUT"; rm -f "$OUT"/*.png; OUT="$(cd "$OUT" && pwd)"   # (Hatari changes its directory)
T="$(mktemp -d)"; F="$T/fifo"
: > "$T/i.ini"
for k in $(seq 0 $((N-1))); do v=$((V0 + k*STEP)); printf 'screenshot %s/v%05d.png\n' "$OUT" "$v" > "$T/s$k.ini"
  printf 'b VBL = %s :trace :once :file %s\n' "$v" "$T/s$k.ini" >> "$T/i.ini"; done
if [ -n "$DBG" ]; then printf '%s\n' "${DBG#*|}" | tr ';' '\n' > "$T/dbg.ini"
  printf 'b VBL = %s :trace :once :file %s\n' "${DBG%%|*}" "$T/dbg.ini" >> "$T/i.ini"; fi
LAST=$((V0 + N*STEP + 20))
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$HATARI" "${HATARI_OPTS[@]}" \
  $([ -n "$SOUND" ] && echo "--sound 49170" || echo "--sound off") --fast-forward off --cmd-fifo "$F" --parse "$T/i.ini" \
  --run-vbls $LAST --auto "C:\\$PRG" > "${LOG:-$T/log}" 2>&1 &
PID=$!
for i in $(seq 1 50); do [ -p "$F" ] && break; perl -e 'select(undef,undef,undef,0.1)'; done
perl -e '
  use Time::HiRes qw(time sleep);
  my ($f, $seq) = @ARGV; my $t0 = time;
  open(my $h, ">", $f) or exit 1; select((select($h), $|=1)[0]);
  for my $e (split / /, $seq) { my ($t, $c) = split /:/, $e;
    my $w = $t0 + $t - time; sleep($w) if $w > 0;
    print $h "hatari-event keydown $c\n"; sleep(0.15); print $h "hatari-event keyup $c\n"; }' "$F" "$SEQ"
wait $PID
ls "$OUT" | wc -l
rm -rf "$T"
