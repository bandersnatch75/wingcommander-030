#!/bin/bash
# Prepares the test kit for a real machine (docs/hardware-tests.md) in the kit shared by
# all the projects, ~/Projets/kit-test/WING/ (or FOLDER ; the whole kit : ~/Projets/kit-test.sh,
# never in the repository) : prototypes, flight (WC\), readme, list of the tests (CR/LF text) and
# VERSION.TXT (label of the kit, md5, git version). Tools BANCMEM, RASTEST : folder VIDEO of the kit.
# Usage : scripts/kit-test.sh [FOLDER]
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/../kit-test/WING}"
KIT_ID="${KIT_ID:-KIT $(date '+%Y-%m-%d %H:%M')}"	# (given by ~/Projets/kit-test.sh : the same everywhere)
GAME="${GAME:-DEMO}"; MAIN_SRC="${MAIN_SRC:-demo.s}"
VASM="$ROOT/tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I $ROOT/src -I $ROOT/build/data"
# (OPLT.PRG holds the last case of opl_test.sh : always the default one in a kit, test V34)
( cd "$ROOT" && tools/venv/bin/python tools-py/wc/test_opl.py case build/data/opl_writes.pkl 49 400 ) || exit 1
make -C "$ROOT" -s || exit 1
rm -rf "$OUT"; mkdir -p "$OUT"
cp "$ROOT/build/$GAME.PRG" "$ROOT/build/tests/BANCMEM.PRG" "$ROOT/build/tests/RASTEST.PRG" "$OUT/"
# name : options (variants of the main program for the real machine, e.g. measure bar)
VARIANTS=(
)
for v in "${VARIANTS[@]}"; do
  # shellcheck disable=SC2086
  $VASM ${v#*:} -o "$OUT/${v%%:*}.PRG" "$ROOT/src/$MAIN_SRC" || exit 1
done
cp "$ROOT"/emu/hd/*.DAT "$OUT/" 2>/dev/null
# prototype of the engine (docs/prototype.md) : contains data of the owner's GOG copy
# (personal kit, never distributed)
cp "$ROOT"/build/tests/PROTO16.PRG "$ROOT"/build/tests/PROTO8B.PRG "$ROOT"/build/tests/PROTO16B.PRG \
   "$ROOT"/build/tests/PROT816B.PRG "$ROOT"/build/tests/PROT16RB.PRG "$ROOT"/build/tests/PROT16SB.PRG "$OUT/" 2>/dev/null
# flight with the real cockpit (docs/hardware-tests.md section V) in WC\ : standalone programs
# (images.bin included : data of the owner's GOG copy, personal kit, never distributed)
mkdir -p "$OUT/WC"
cp "$ROOT"/build/tests/OPLT.PRG "$ROOT"/build/tests/VOLAD.PRG "$OUT/WC/" 2>/dev/null	# (the OPL2 on the DSP : V34, V35)
cp "$ROOT"/build/tests/SEQUENCE.PRG "$ROOT"/build/tests/BANCMEM.PRG "$OUT/WC/" || exit 1	# (V48 : the measures in a row -> RESULTS.TXT)
cp "$ROOT"/build/tests/VOL.PRG "$ROOT"/build/tests/WING8.PRG "$ROOT"/build/tests/VOLA.PRG "$ROOT"/build/tests/VOLB.PRG \
   "$ROOT"/build/tests/VOLD.PRG "$ROOT"/build/tests/BORDT.PRG \
   "$ROOT"/build/tests/VOLB8.PRG "$ROOT"/build/tests/VOLBD.PRG \
   "$ROOT"/build/tests/VOLBG.PRG "$ROOT"/build/tests/VOLBV.PRG "$ROOT"/build/tests/VOLG.PRG \
   "$ROOT"/build/tests/DSPT.PRG "$ROOT"/build/tests/RELVOLG.PRG "$ROOT"/build/tests/VOLRG.PRG \
   "$ROOT"/build/tests/VOLBS.PRG "$ROOT"/build/tests/VOLDG.PRG "$ROOT"/build/tests/VOLBEM.PRG \
   "$ROOT"/build/tests/VOLMF.PRG "$ROOT"/build/tests/VOLMF8.PRG \
   "$ROOT"/build/tests/VOLMFG.PRG "$ROOT"/build/tests/VOLMFGD.PRG \
   "$ROOT"/build/tests/VOLMFGN.PRG "$ROOT"/build/tests/DSPT.PRG \
   "$ROOT"/build/tests/VOLMFH.PRG "$ROOT"/build/tests/VOLMFB.PRG \
   "$ROOT"/build/tests/VOLI3.PRG "$ROOT"/build/tests/VOLMFI3.PRG \
   "$ROOT"/build/tests/VOLPF.PRG "$ROOT"/build/tests/VOLMFP.PRG "$ROOT"/build/tests/VOLDS.PRG "$ROOT"/build/tests/VOLMFR.PRG "$ROOT"/build/tests/VOLJN.PRG "$ROOT"/build/tests/VOLJL.PRG \
   "$ROOT"/build/tests/VOLC2.PRG "$ROOT"/build/tests/VOLC3.PRG "$ROOT"/build/tests/VOLC4.PRG \
   "$ROOT"/build/tests/VOLC5.PRG "$ROOT"/build/tests/VOLC6.PRG "$ROOT"/build/tests/VOLS4.PRG "$ROOT"/build/tests/VOLOF.PRG "$ROOT"/build/tests/VOLMD.PRG "$ROOT"/build/tests/VOLCN.PRG "$ROOT"/build/tests/VOLEN.PRG "$ROOT"/build/tests/VOLED.PRG "$ROOT"/build/tests/VOLSV.PRG "$ROOT"/build/tests/VOLLD.PRG "$ROOT"/build/tests/VOLME.PRG "$OUT/WC/" || exit 1
cp "$ROOT"/build/tests/WINGTT.PRG "$ROOT"/build/tests/VOLTTMF.PRG "$ROOT"/build/tests/VOLTTMS.PRG "$ROOT"/build/tests/VOLTTMA.PRG "$ROOT"/build/tests/TTCOPYT.PRG "$OUT/WC/" || exit 1	# (the TT : section T)
mkdir -p "$OUT/WC/WCDATA"                 # (the data of the copy, read at the start : src/datafiles.i)
cp "$ROOT"/emu/hd/WCDATA/*.DAT "$OUT/WC/WCDATA/" || exit 1
mkdir -p "$OUT/WC/DATA" && cp "$ROOT/emu/hd/DATA/PAULA.DAT" "$OUT/WC/DATA/" || exit 1
sed 's/$/\r/' > "$OUT/WC/LISEZMOI.TXT" <<'END'
Wing Commander - flight of the TrainSim with the real cockpit (tests V of TESTS.TXT)
Standalone programs (no other file needed), Falcon 14 MB, RGB/TV then VGA.
True colour screen by default (VOLB8 : 8 bits).

First, since 2026-12-05 (evening) :
V49 WING8.PRG : the band of coloured dashes jumping over the introduction (V48's video) : the 8-bit palette is now
    written at the start of the VBL, never during the picture. The introduction (stars, "Design by..."), the menu,
    a fight, in RGB then VGA : no more band, colours right (red flash on a hit too) ? Alt X : clean desktop.

Done (2026-12-05) :
V48 The 8-bit screen now converted by Kalms's routine (30 % cheaper) : which screen is faster ? SEQUENCE.PRG runs
    alone (~4 min, touch nothing) VOLB, VOLB8, VOLMF, VOLMF8 and BANCMEM one after the other and writes their
    results in RESULTS.TXT (this folder), then "Sequence done" : a key. Bare Falcon (CT60 off), RGB : run it, rename
    RESULTS.TXT to RES030.TXT ; with the CT60 : run it again, rename it RES060.TXT ; bring back both.
    Then WING8.PRG, a fight : the picture right (no block of 16 pixels shifted or left behind) ?

Since 2026-11-07 (kit of the evening) :
V47 WING8.PRG : the game (= VOL.PRG) with the 8-bit screen (256 colours) in place of the true colour ; the same
    data (WCDATA). Machine screen "VERSION - 256 COLOURS" ; play the same fight as with VOL.PRG : more fluid, the
    same, or slower ? Colours, red flash on a hit, radio texts right ? Then RGB and VGA ; Alt X : clean desktop.
V46 VOL.PRG, key 2 : the AdLib 3 x louder, a limiter on the peaks : same volume setting as another game ; the
    introduction, its fireworks over the logo, a fight : as loud as the other games ? No crackle, no harsh distortion ?
V45 VOL.PRG : the flight 15 % slower on a bare Falcon (owner's choice, VOLS15 : now the game) : as VOLS15, music,
    cinematics and menus at their pace. With the CT60 : the pace of the original, as before.
V34 OPLT.PRG (~30 s to 2 min, nothing on the screen, back to the desktop) : bring back OPLT.BIN (written in
    this folder) : the AdLib's load on the real DSP, ~50 % expected.

V7  VOLB.PRG : measure (~30 s : 300 turns drawn, then up to 300 without a frame). Note the
    two MEASURE lines (turn + conversion ; turn without a frame) and the displays, then a
    key. Last record (kit 2026-10-25 00:46) : 50.90 + 3.10 = 54.0 ms ; without a frame 17.16.
V8  The variants, same measure as V7 (note the two MEASURE lines of each one) :
    VOLBG.PRG : projection of the objects computed by the DSP (the 68030 sends, the DSP computes).
    VOLB.PRG : score and time of the TrainSim above the cockpit (default) ; VOLBV.PRG : in the view,
    like the original. Estimate (memprof) : VOLB ~40 ms per drawn turn ; VOLBV ~44.
V12 VOLBS.PRG : VOLB with the MT-32's player (director, sound effects, Timer A, MIDI) ; same
    measure as V7, MT-32 plugged in or not. Hatari : turn 22.98 (VOLB) -> 24.25 ms (VOLBS).
V9  DSPT.PRG : bench of the DSP (nothing on the screen, ~1 to 2 min), goes back to the desktop by itself. Send back
    the file DSPT.BIN written in this folder (exactness and time of the host port of the DSP).
V10 RELVOLG.PRG : runs the flight with the DSP twice in a row (VOLRG.PRG, simulated commands,
    end by itself at turn 400, ~30 s each). Expected : two flights, two "End of the flight", then
    "TWO RUNS DONE" (a key : desktop). A hang at the 2nd flight = DSP badly given back.
V11 VOLG.PRG : game with the DSP (like VOL.PRG) : fly 1 min, Esc ; then go back to the desktop
    and run VOL.PRG again : it must work normally.

V23 VOLMF.PRG then VOLMF8.PRG : the measure in the fight of Enyo 1 (automatic, ~1 min each : the autopilot
    to the enemies, red brackets and "Enemy Near", then 120 turns drawn and 120 without a frame) ; true colour / 8 bits.
    Then VOLMFG.PRG : the same with the projection of the objects by the DSP (Falcon 18:39 : stuck, the cockpit
    without movement) ; VOLMFGD.PRG : VOLMFG with a limit on each wait of the DSP : back to the desktop with
    "Exception 4, PC +x" : photo of the message (or of the MEASURE lines if it goes through).
    Kit 19:10 : stuck at the first answer of the DSP. Now VOLMFG and VOLMFGD clear the host port's ICR after
    loading the DSP ; VOLMFGN does not (as before). Run VOLMFGD then VOLMFGN : photo of each result (the
    "address" of the message = the registers of the host port).
    Kit 19:28 : both stuck, ICR 00 ISR 06 (the DSP has read everything, has sent nothing). Now the DSP shows its
    progress in the ISR (third byte of "address") : run VOLMFGD only, photo of the message.
    Kit 20:29 : ISR 06, the DSP never reached its loop : the loader eats everything. Now the loader's boot is
    padded to 512 words : run VOLMFGD (MEASURE lines or the message), then VOLMFG (MEASURE lines).
    Kit 20:40 : the DSP starts (ISR 0E) but no answer comes back. Run VOLMFGD only : photo of the message
    ("address" : words received, ISR, object).
    Kit 20:52 : ISR 16 : the DSP is stuck computing the first object. Run DSPT.PRG (~1 min) : the DSP computes
    3 000 cases of each operation, compared with the 68030 ; photo of the line "DSPT : ..." (differences per
    operation, or "no answer, stage s, op o"), then bring back DSPT.BIN if it is written.
    Kit 21:05 : no answer at stage 5 (the first projection). Now the stuck DSP is asked where it is (host
    command) : run DSPT.PRG (photo of the line, with "DSP PC ..."), then VOLMFGD (photo : "address" =
    PC of the DSP, ISR, object).
    Kit 21:18 : the DSP's operations are exact (0 difference), it waits in read1 ($40-$43). Run DSPT.PRG only :
    photo of all the lines (the DSP's registers now on two lines : LC, R0, LA, SP, R3, R7).
    Kit 21:30 : found (BQ, a variable of the DSP never cleared : answers suppressed). Run DSPT (photo of the last
    line : "op 1 0 op 2 0 op 3 0 ..., DSPT.BIN written" ; bring back DSPT.BIN), then VOLMFG (MEASURE lines).
    Kit 21:39 : the DSP exact and -2 ms. Now WINGFALC.PRG (the game) on the 68030 : the DSP projection and the
    instruments one frame in two. Run VOLMFH.PRG (the same fight measure, like the game now) : photo of the
    MEASURE lines ; then play a fight with the game (WC/VOL.PRG of the kit = WINGFALC.PRG) : is aiming better ?
    Batch of kit 22:22+ : (1) VOLMFH then VOLMFB (the copy of the view by blocks of 32 pixels : Hatari no gain,
    the machine decides) : photos of the MEASURE lines ; (2) the game VOL.PRG with the joypad in a fight
    (Pause only if seen twice : does the joypad answer like the keyboard now ? did a "pause" box flash before ?).
    Kit 23:50+ : the joypad sampled at each VBL (VOL.PRG).
    VOLI3.PRG : the game with the instruments one frame in three (radar, gauges ~6 times a second) ; VOLMFI3.PRG :
    its measure in the fight (photo of the MEASURE lines ; VOLMFH : 54.6 ms per drawn turn).
    VOLDS.PRG : the game with the introduction's demo at the original's pace (the late images skipped) : watch the
    demo (the fight, the logo, the credits) with VOL.PRG then VOLDS.PRG : which is closer to the original ?
    Kit 2026-11-01 afternoon : VOL.PRG with the view's copy twice cheaper, the stars and the vector length cheaper,
    the red flash short, the right screen (target, navigation : its texts) one instruments' frame in two (the radar
    and the gauges as before). VOLMFR.PRG : its measure in the fight (photo of the MEASURE lines ; VOLMFH : 54.6 ms,
    VOLMFI3 52.1) ; then play a fight with VOL.PRG : more fluid ? the right screen's lag bearable ?
    Kit 2026-11-01 evening : VOL.PRG with the red flash faster (by groups of 4 pixels). VOLJN.PRG : VOL.PRG with the
    joypad's Pause ignored : fly the same fight with the joypad in VOL.PRG then VOLJN.PRG : does the joypad answer
    like the keyboard in VOLJN ? (if yes : false Pauses read from the joypad)
    Kit 2026-11-01 15:00 : no more "branch not modelled 80" (the repairs : "Ion drive FIXD" on the left screen).
    The red flash simplified, two ways : VOLFH.PRG (the whole view red, one line in two) and VOLFC.PRG (a red frame
    along the view's edges) : take hits in a fight with each : which one, is the filling still seen ?
    Owner's choice : the frame (VOLFC) : now in VOL.PRG (68030 ; the CT60 keeps the whole red view).
    VOLJN : no better (the joypad's directions worse than its buttons). VOLJL.PRG : the game recording what the joypad
    gives at each step. In a flight (the first mission, as soon as the view is there) : with the JOYPAD hold right
    ~5 s, release ~2 s, left ~5 s, release, up ~5 s, release, down ~5 s ; then the same with the KEYBOARD's arrows ;
    then Esc (several presses) back to the desktop : bring back PADLOG.BIN (written in this folder).
    Note all the MEASURE lines of both (a photo) : the cost of a fight and the gain of the 8-bit screen.
V24 The campaign after Enyo (since 2026-11-01 : the 40 missions in WCDATA\MISSION.DAT, the Rapier, Scimitar and Raptor
    cockpits ; the first start converts the copy again : WCDATA bigger, ~7 MB). Each one starts at the first mission
    of a series, with its briefing (Space : next line, Esc : skip), the take-off, then the flight ; after a landing
    the campaign goes on (debriefing, bar, barracks, the next mission) :
    VOLC2.PRG McAuliffe (Scimitar), VOLC3.PRG Gateway (Hornet), VOLC4.PRG Gimle (Raptor, Rapier),
    VOLC5.PRG Brimstone (Scimitar), VOLC6.PRG Chengdu (Hornet). Fly each mission to its end if you can (CT60 :
    land, debriefing, next mission). Note : the cockpit, the enemies, a "Branch not modelled n" (n), a freeze.
    Since 2026-11-01 every mission of these series should play to its end : the capital ships (Fralthi, the
    carriers) fire their lasers and flak, ships jump in, ambushes appear ; a "Branch not modelled n" : note n.
    The end of a series (since 2026-11-01) : the medal ceremony, the cinematic of another system, then the next
    series ; after series 12 or 13 the end of the campaign (V29).
V33 VOL.PRG (a mission, or the TrainSim) : D : the damage report ("NO INTERNAL DAMAGE", or after being hit "n Units
    Damaged" then each system and its level, a line to its part of the fighter) ; D again : the next one ; G twice
    (Scimitar, Raptor : two kinds of guns) : the next guns ; T twice with ships in view : the next target.
V32 VOL.PRG, a mission of the campaign : Help (the PC's F12) : the game frozen until F9 ; L : the target locked or
    not (a sound) ; Ctrl + (several times), Ctrl - : "n FRAMES SKIPPED." in the view, fewer images ; Ctrl V : the box
    "WING COMMANDER VER. F3.1" until a key. Note : a freeze, a message.
V31 VOLME.PRG : the barracks, the mouse on "View your medals" (the window above the bunks) : Return : the dress
    uniform and its subtitle ; a key : the barracks again.
V30 VOLSV.PRG : the barracks, the mouse on slot 0's "Save this campaign" (the nearest bunk's foot) : Return, type a
    name, Return : the bunk taken (a pilot asleep), WC\GAMEDAT\SAVEGAME.WLD written (the game goes on, no freeze).
    Then VOLLD.PRG (the mouse on the same bunk's "Awaken") : Return, Y : "Loading Game...". Then VOL.PRG : the menu
    shows "Continue Campaign" (C) : the barracks, a bunk's pillow, Y, "Mission Hangar" : the saved game's mission.
    Note : a freeze or a message while the disk writes. (Your PC's SAVEGAME.WLD loads too.)
V29 VOLEN.PRG / VOLED.PRG : the end of the campaign at once (the victory / the defeat), the dress uniform (a key),
    "The End" (fireworks after the victory), "For Now...", then the introduction again.
V28 VOLCN.PRG : a cinematic of the end of a series at once (McAuliffe's), then the bar : "Meanwhile..." fading in, the
    Kilrathi marines and the scientists, the lines under the picture, music. Space : next line.
V27 VOLMD.PRG : the medal ceremony at once (the Silver Star), then the bar of McAuliffe : the hangar's doors, the
    colonel reading the citation, the medal zooming in onto the uniform, the colonel saluting (blue sleeve), the
    applause, music. Space : next line.
V26 VOLOF.PRG : the colonel's office at once (like after Enyo 2 won with a promotion), then the bar of McAuliffe :
    the door, the office and its stars, the colonel, Blair, music. Space : next line.
V25 VOL.PRG : the campaign from the menu. Lose Enyo (objectives missed, e.g. the Drayman lost in Enyo 2 ; land after
    each mission) :
    after Enyo 2 the campaign goes on to Gateway 1 (Hornet). Win Enyo : the colonel's office, then McAuliffe 1.
VOLBEM.PRG : VOLB with the hands and the faces (-DEMS_ON ; the game : 68040 / 68060 only ; their cost : VOLBEM against VOLB).
VOLDG.PRG : the game with the exception traps (3 s of red, green, blue bands at the start). If VOL.PRG
    freezes (frozen screen, the music going on),
    play the same with VOLDG.PRG : on an exception it goes back to the desktop with "Exception : see
    VOLDIAG.TXT" ; send back VOLDIAG.TXT (written in this folder).
V2  VOL.PRG : game. Keys 1 to 4 in the first 2 seconds (opponent), Get Ready,
    then fly 1 min : arrows / keypad = stick, Space = fire, + / - = speed,
    Backspace = speed 0, Tab = afterburner, mouse. Esc = end.
    Expected : cockpit, view, texts and instruments like on the PC, no image leftovers.
    Since the kit of 2026-10-24 (white screen) : show_screen at each frame ; VOL.PRG now runs
    the introduction, the demo, the title menu, the bar and the barracks before the flight.
E3  VOL.PRG with a Roland MT-32 (or CM-32L / CM-64) on MIDI OUT : machine screen, "PREPARING
    THE ROLAND MT-32" 1 to 76 in ~6 s, then the music of the introduction and the sound
    effects in flight ; Ctrl S / Ctrl M : sound effects / music off and on.
E3b Without an MT-32 : Esc on the machine screen skips the start. E4, E5 : see TESTS.TXT.
V3  V7 and V2 on a VGA monitor.
VOLA.PRG : like VOL.PRG, simulated commands, automatic Esc at turn 400.
V4  VOLD.PRG : diagnosis of the display (see TESTS.TXT). V5  BORDT.PRG : colour of the border.
T6  On a TT (other programs of this folder : not for a TT) : WINGTT.PRG, a fight : playable ? Then the measures, a photo
    of the MEASURE lines of each, a key after each : VOLTTMF.PRG (the fight in TT-RAM, ~1 min), VOLTTMS.PRG (the same
    in ST-RAM), TTCOPYT.PRG (the copy to the screen, a few seconds ; not counted in the others). Without TT-RAM : VOLTTMS
    and TTCOPYT are enough. Note the TT-RAM fitted, the ST-RAM, the TOS. See T1-T9 of TESTS.TXT.
    T9 : the introduction's fades, a hit, the death, the funeral : never a frame in the wrong colours.
V40 VOLPF.PRG : the performance trial (far ships decided one step in two, half the
    dust, lighter explosions ; instruments as in VOL.PRG). Play the same fight with VOL.PRG then VOLPF.PRG.
    VOLMFP.PRG then VOLMFR.PRG : their measures in a fight (photo of the MEASURE lines).
END
# the testers' archive (scripts/release.sh : WINGFALC.PRG = VOL.PRG, WINGTT.PRG, README.TXT, LICENSE.TXT,
# LGPL.TXT, the same folder WINGCOM), without the copy : tests A7 / A8, the installation the way a tester does it
rm -rf "$OUT/WINGCOM"; mkdir -p "$OUT/WINGCOM"
cp "$ROOT/build/tests/VOL.PRG" "$OUT/WINGCOM/WINGFALC.PRG" || exit 1
cp "$ROOT/build/tests/WINGTT.PRG" "$OUT/WINGCOM/WINGTT.PRG" || exit 1
mkdir -p "$OUT/WINGCOM/DATA" && cp "$ROOT/emu/hd/DATA/PAULA.DAT" "$OUT/WINGCOM/DATA/" || exit 1	# (the Paula sound, read when chosen)
sed 's/$/\r/' "$ROOT/readme.txt" > "$OUT/WINGCOM/README.TXT"
sed 's/$/\r/' "$ROOT/LICENSE" > "$OUT/WINGCOM/LICENSE.TXT"
sed 's/$/\r/' "$ROOT/LICENSE-LGPL" > "$OUT/WINGCOM/LGPL.TXT"
sed 's/$/\r/' > "$OUT/A8.TXT" <<'END'
A8  The tester's whole experience, before the release (folder WINGCOM = the release archive, nothing else).
    Read only WINGCOM\README.TXT, as a tester would : anything unclear or missing in it is a result too.
    1. A clean folder on the hard disk (no WCDATA, no old WINGCOM.PRG) : copy the folder WINGCOM, then WC.EXE
       and the whole folder GAMEDAT of the GOG version into it (on the Mac : Wing Commander.app/Contents/
       Resources/game). Nothing else (not the WCDATA of the folder WC of this kit).
    2. Run WINGFALC.PRG : the machine's screen (your machine, TOS, monitor, memory right ?), the sound's
       choice ; "Checking your copy", then the conversion into WCDATA : time each step (Hatari : ~45 s).
    3. The first start right after : the introduction, the demo, the title menu, "Start Vega Campaign",
       the TrainSim, the bar, the barracks, a save on a bunk, the briefing, Enyo 1 to its landing.
    4. Alt X : clean desktop (resolution, colours, mouse, key click). Run WINGFALC.PRG again : no conversion,
       "Continue Campaign" loads the save.
    5. In VGA if you can, and with the MT-32 if plugged : the same start.
    6. WINGTT.PRG on the Falcon : refused, names WINGFALC.PRG.
    Note : the times, anything that surprised you, any message on the screen (a photo).
END
sed 's/$/\r/' "$ROOT/docs/hardware-tests.md" > "$OUT/TESTS.TXT"
[ -f "$ROOT/readme.txt" ] && sed 's/$/\r/' "$ROOT/readme.txt" > "$OUT/README.TXT"
( cd "$OUT" && echo "$KIT_ID" > VERSION.TXT; md5 -r *.PRG WC/*.PRG WINGCOM/*.PRG >> VERSION.TXT; git -C "$ROOT" describe --tags --always --dirty >> VERSION.TXT )
ls -la "$OUT" "$OUT/WC" "$OUT/WINGCOM"; du -sh "$OUT"
