# Wing Commander 030 : Wing Commander -> Atari Falcon030 / TT030

Port (distributed without anything of the original : the player brings the GOG copy) of Wing Commander (PC DOS VGA, Origin Systems 1990 ; reference : the GOG version) to
the Atari Falcon030 (then TT030, CT60), tested under Hatari on macOS. Project built with
the atari-port-kit (`~/Projets/atari-port-kit`, the owner's) : the method is in its `FRAMEWORK.md`.
Code, comments, docs and commit messages in English ; explain the choices to the owner in French.
Old (French) names -> new : `docs/english-names.txt`.

## Commands
- `make` : assembles `src/*.s` -> `build/DEMO.PRG` (the kit's skeleton) and `build/tests/*.PRG` (test
  variants, tools), data generated in `build/data/` ; everything is copied to `emu/hd/` (= drive
  C: of the Falcon, flat).
- **Bring your own GOG copy** (docs/decisions.md 2026-10-31) : `VOL.PRG` contains nothing of the original ; it
  reads `WCDATA\STATE.DAT`, `MISSION.DAT`, `IMAGES.DAT`, `MUSIC.DAT`, `SM2.DAT` (+ `GEOMTAB.DAT` : DSP variants ; `DATA\PAULA.DAT` : only if Paula is chosen) at the
  start (`src/datafiles.i`) ; missing : the first start converts the player's `WC.EXE` and `GAMEDAT\` (next to
  the program) on the 68030 (`src/convert.i`, ~45 s under Hatari on a Falcon 16 MHz) and writes them. On the Mac, `make` also writes them
  (`make_datafiles.py` : `emu/hd/WCDATA/`, sizes in `build/data/datasizes.i`). Tables of the converter :
  `make_convtab.py` -> `build/data/convtab.i` (addresses, constants : our knowledge only). Test :
  **`scripts/conv_test.sh [VBL]`** (`CONVT.PRG` : `CONV\*.DAT` and blocks of 10 files against the Python's, to
  the bit ; ~2 min) ; the installation itself : move `emu/hd/WCDATA` away and run `VOL.PRG`. Recognition of
  the copy (`cv_check`) : size and CRC32 of the files read (`make_convtab.READS` : update it if a converter
  opens a new file). **`make audit`** (`tools-py/audit_release.py [--head] [FILE...]`) : nothing of `orig/gog`
  (32-byte windows, decompressed blocks too) in the git history nor in the files ; **`scripts/release.sh
  VERSION`** : archive for the testers `build/release/wingcommander-030-VERSION.zip` (WINGFALC.PRG = VOL.PRG, WINGTT.PRG,
  README.TXT, LICENSE.TXT, LGPL.TXT ; clean tree, readme.txt of that version, audit of HEAD and of the archive), then
  `git tag -a vVERSION`, then **`scripts/publish.sh VERSION NOTES.md`** : master pushed to main on the remote
  `origin` (github.com/bandersnatch75/wingcommander-030) with the tag, and the GitHub Release with the archive. The
  history is public since 2026-12-24, cleaned of the game's quotes (docs/decisions.md) : **before any push,
  `tools/venv/bin/python tools-py/audit_release.py --since origin/main`** must find 0 window (publish.sh does it).
  Never push `refs/stash` : the local stash of 1.0.1 holds files of the game.
- `scripts/run.sh [PROG.PRG]` : Hatari in a window (interactive use) ; `JOYPAD=1` : joypad A
  emulated on the keyboard.
- `scripts/shot.sh [PROG.PRG] [VBL] [out.png]` : capture without a window after N VBLs (50/s), in
  `shots/`. **Always use it to check a visual change**, then read the PNG. The EmuTOS boot
  takes >200 VBLs : capture at 400 at least.
- `scripts/series.sh PROG.PRG VBL COUNT [STEP]` : series of captures (animation frame by frame,
  with an AUTOTEST variant).
- `scripts/keyseq.sh PROG.PRG "t:code ..." VBL N STEP FOLDER` : keys pressed at t seconds (real
  time), N captures every STEP VBLs (e.g. the new campaign : "12:31 30:46 ..."). A one-character code is
  the character (`1` : the key 1) : Esc is `01`. The real time drifts against the VBLs : for a short
  window, rather the debugger (`w $address $ff` at `b VBL = n`, address of `keys` + code : BSS of
  `info basepage` + the offset of a `-L` listing). `SOUND=1` : with the sound (Paula, the AdLib : the DSP's output) ;
  `LOG=file` : Hatari's output ; `DBG="VBL|cmd;cmd"` : debugger commands at that VBL (e.g. `r;d pc` : where it hangs).
  Test variants for it : `VOLPD.PRG` (the game's options, Enyo 1 at once, the player dead at turn 150 : `"7:4 9:4 11:4"`
  chooses Paula ; the funeral then the introduction again), `VOLV2.PRG` to `VOLV4.PRG` (Venice 2 to 4, series 12,
  briefing, take-off, invulnerable : `-DCHEAT_ON`). `VOLKT.PRG` (AUTOTEST, the fight of Enyo 1 : Ctrl K, the target
  destroyed, every 40 turns from 200 ; `ZONE='$3f0-$3f8' scripts/memtrace.sh` : presses, target, its type, state).
  `VOLRB.PRG` (VOLKT + INSTR_HALF, RIGHT_EVERY, `-DRADAR_TRACE` ; `ZONE='$3e0-$3e8' scripts/memtrace.sh` : the target's radar
  point drawn off / on). The point blinks on the turn's parity (0x231de) ; with instr_half the radar is drawn one turn in two, so a
  machine that draws every turn froze it (never on : a fast 030 without `machine_full`, VGA) : its own phase `rb_phase` there.
  `VOLML.PRG` (AUTOTEST, Enyo 1 flown 6 times in a row, `-DMISSION_LOOP=n` ; `ZONE='$3f6-$3fe' scripts/memtrace.sh`
  : flights, near and far heaps after each cockpit (`$F326`, `$8120` each time), cockpits loaded). The heaps
  (`alloc_near` / `alloc_far`, departure.i) are given back at each cockpit (`heap_near0`) ; 1.0.10 and before
  (`-DHEAP_LEAK`) : the Hornet's table of the views ($EC2) leaked at each mission, from the third of a launch
  written over the DGROUP (the tester's crashes and radar's dots after missions failed and games loaded).
- `scripts/keyhold.sh NAME "OPTIONS" "VBL..." "t:key ..." LAST` : a test build with real presses (held 0.25 s ; `altx`), captures in `shots/esc/NAME/`. `keypress` of the FIFO is too short for the programs reading the keys' state. Keys of the game : Esc skips a scene, ends a TrainSim, closes the radio's menu, else nothing ; Alt X quits (`quit_poll`, `-DQUIT_KEY`). `-DSTART_TRAINSIM` : the mouse on the TrainSim in the bar, on the first ship in its choice (`new_campaign` with `nc_bar`, `ts_sel_*`).
- `scripts/keytest.sh PROG.PRG CODE` : holds a key down (decimal ST code, 77 = right) and
  captures 2 frames. Always make a control run with a key without effect (30 = A).
- `scripts/freeze.sh [folder]` : reference captures (`-DFREEZE=n`) ; `tools-py/compare_png.py ref
  other` : same rendering to the pixel ?
- `scripts/bench.sh PROG.PRG` : measure written to the TOS console (Hatari `--conout 2`).
  **Profile before optimising.**
- `scripts/sound.sh PROG.PRG [VBL] [out.wav]` : records the sound (Hatari AVI -> WAV).
- `scripts/memtrace.sh PROG.PRG VBL...` : memory `$3e0-$3ff` of a `-DDEBUG_MEM` version.
- `scripts/kit-test.sh` : folder WING of the shared kit `~/Projets/kit-test/` (the whole kit : `~/Projets/kit-test.sh`, to export in one go) ; **tests on real hardware :
  `docs/hardware-tests.md`, to extend with each feature that depends on the hardware**.
- `scripts/amiga.sh` : the original in FS-UAE (if Amiga) ; F12 > Save state for the analysis.
- `scripts/setup-tools.sh` : reinstalls the tools (vasm, vlink, a56, EmuTOS, Python venv).
- `scripts/gog_hd.sh [folder]` : installs the GOG copy (`orig/gog` by default) in `emu/hd`, like
  the player (`WC.EXE`, `SM2.EXE`, `GAMEDAT\` next to the program).
- `scripts/dosbox.sh [CYCLES] [wc|sm2]` : the original in GOG's DOSBox, in a window (default 4000 cycles,
  like GOG) ; C: = `emu/dosbox/c` (working copy), captures in `emu/dosbox/capture`
  (Ctrl+Option+F5 : AVI) ; Ctrl+F11/F12 : cycles -/+ 1000.
- `tools-py/wc/manifest.py FOLDER [output]` : names, sizes, md5 of a copy of the game ->
  `data/gog_manifest.txt` (versioned : fingerprints only).
- Analysis of the PC version (`tools-py/wc/`, details in `docs/analysis.md`) : `container.py FILE...`
  (blocks ; `-x FOLDER` : extraction), `lzw.py` (Origin's LZW), `images.py FILE [sheet.png]`
  (RLE images -> PNG sheet, palette `GAME.PAL`), `x86.py FILE START LENGTH` (16-bit x86
  disassembly ; image of WC.EXE at `0x1200`).
  `overlays.py` (VROOMM overlays of WC.EXE), `calls.py ADDRESS...` (callers of a function).
  `supertm.py` (original scaling code of SUPERTM.DRV executed in Unicorn : exact
  reference), `scale.py [N]` (reimplementation compared with the original, N cases per domain : 0 gap
  expected ; ~1 min for 5000 ; with the clearing of SUPERTM and the images without scale of TM.DRV),
  `enlarged_cut.py` (clipped drawings of the turned enlargement). View of the flight : `view.py` (sort
  0x8818, clearing 0x8897, drawing 0x8939), **`check_view.py [-i FOLDER] [OPPONENT] [STEP
  [SEED]]`** (~1 min / 100 steps : DGROUP and buffer of the view compared with the original at each call,
  0 gap expected ; `-i` : images of the model and of the gaps). Cockpit, texts, instruments :
  `cockpit.py`, `instruments.py`, `wctext.py`, `pilots.py`, `pc.py` ; **`check_pc.py [-p] [-t] [-w]
  [-n] [-r] [-k N:KEY,...] [-s SCRIPT] [-i FOLDER] [OPPONENT] [STEP] [SITE...]`** (~2 s per step : memory of the PC,
  screen, DAC compared after each piece of the original ; `-p` from the preparation, `-t` the mouse
  aims and fires, `-w` pauses between the waves, `-n` player placed at the chosen navigation point every
  100 steps, `-r` radio message forced every 60 ; 0 gap expected ; docs/analysis.md "Cockpit").
  `check_text.py [scroll|para|scroll68|para68|all] [N [SEED]]` : the text area's scrolling and the paragraph
  (justified included) : original / model, 68030 / model, random cases, 0 different expected. Exits :
  "Data error n" (`DATAERR` : the files not those expected), "Internal error n" (`INTERR` : the port).
  **`bench.py [TICKS] [-s script] [-p states.npz] [-i folder]`** : the whole WC.EXE in Unicorn
  (minimal DOS/BIOS, deterministic 60 Hz clock, scripted keyboard and mouse, VGA captures) ;
  `-p` : DGROUP at each flight step, read by `state.py states.npz [STEP...]` ; path up to the
  combat of the TrainSim : `-s tools-py/wc/scripts/simulator.txt` (docs/analysis.md "Bench of
  the original"). Disk : fresh copy of `orig/gog` in `emu/bench/c` at each launch.
  Flight logic : `flight.py` (model of the motion, fixed point to the bit), **`test_flight.py [N
  [STEP [SEED]]]`** (~15 s : original functions called in the bench + real steps of the combat of the
  TrainSim, 0 gap expected) ; `writers.py SCRIPT [N]` (who writes position / speed / axes),
  `step_calls.py SCRIPT [DEPTH]` (tree of the calls of a step). AI : `ia.py` (decision,
  function by function, from the root `0x4310f` to the shots), **`check_ia.py [-t] [-c] [-m MANOEUVRE]
  [salthi|dralthi|krant|gratha] [STEP [SEED]] [FUNCTION...]`** (`-t` : the player aims and fires, `-c` :
  forced impact against the opponent, `-m` : forced manoeuvre ; FUNCTION `5515` : full step, whole DGROUP
  compared at each step ; 30 s to 1 min : DGROUP and value returned by each
  modelled function compared with the original, 0 gap expected ; handles of the sound driver `0xb343`
  recorded then given back to the model ; `-p` : hooks placed before the click on the opponent,
  preparation of the mission and launch included (`tools-py/wc/mission.py`), plus the overall check
  of the TrainSim stage up to the first turn, ~15 s ; **`-s tools-py/wc/scripts/campaign.txt
  [-p]`** : first mission of the campaign (Enyo 1, series 1 mission 0 : briefing, take-off, flight ;
  ~4 min for 400 steps ; with `-p` : preparation, launch `0x3c0bb` and start of the loop
  compared with `mission.F_mission`, the flight is checked without `-p`) ; `STAGE=f.pkl` : state of the
  head of the stage and boundaries saved). **`start_state.py STAGE.pkl... [-n TURNS]`** : bytes of
  the starting state read before being written by the stage and the loop, compared with WC.EXE ;
  `start_state.state_initial(exe, opponent, seeds)` : state of the head of the stage built
  from WC.EXE (docs/decisions.md, stage B).
  **68030 port of the logic** (`src/flight.i`, flight state in 68000 order at the addresses of the DGROUP :
  `state68.py`) : **`scripts/flight68_test.sh [N [SEED]]`** (VOLT.PRG in Hatari, cases drawn by
  `test_flight68.py`, compared with the model : 0 gap expected ; `docs/decisions.md` 2026-10-23) ;
  **`scripts/flight68_object.sh [SEED]`** (VOLO.PRG : functions of an object on states of real
  games, `STATES=n` : capture again n states per opponent) ; **`scripts/ia68_test.sh [SEED
  [OPS]]`** (~8 min ; IAT.PRG : AI and combats, `src/ia.i`, `src/combat.i`, full step included,
  on the states of `capture_combat.py` and forced variants ; whole DGROUP compared with the
  model, in lots ; Hatari stopped by NatFeats ; `STATES=1` : capture again ; operation 21 : full step
  continuous, `STEP=n` steps per game, compared at each step : `STEP=500
  scripts/ia68_test.sh 1 21`, ~16 min ; operation 22 : turns of the flight loop `0x6ec3`
  (`src/loop.i` : commands, step, minimal rendering) with scripted inputs, `TURNS=n` :
  `TURNS=300 scripts/ia68_test.sh 1 22` ; operation 23 : TrainSim stage from WC.EXE then
  `TURNS` turns, `src/mission.i` ; operation 24 : campaign mission (series 1, mission 0 :
  Enyo 1) from WC.EXE, launch `0x3c0bb`, then `TURNS` turns ; the flight states of the campaign
  (`test_ia68.states_campaign`) carry the forced cases of the wingman, of order 3 and of the big
  ships).
  **Flight loop on the Falcon** : `VOL.PRG` (`src/flight_game.s`, interactive : 25 steps/s on clock50,
  keyboard and mouse by `src/inputs.i` the way of the input module `0xcfc`, display of
  the original in 68030 : view, cockpit, texts, instruments (`src/pilots.i`, `text.i`, `cockpit.i`,
  `instruments.i`, `departure.i`, `scale.i` in 8 bits ; screen in index converted by `src/display.i`,
  marked lines : true colour (default) or 8 bits in planes by `c2p8.i` with `-DSCREEN8`
  (`VOLB8.PRG`) ; images, fonts and tables : `make_images.py` ->
  `build/data/images.bin`) ; `-DNO_DISPLAY` : minimal rendering of the projected objects ; starts from the head of a TrainSim stage built from WC.EXE
  (`make_vol.py`, `make VOL_STATE="capture n" -B build/data/flight_state.bin` : a captured state),
  starts on the title menu (`src/title_menu.i`, loop `title_menu` : "Start Vega Campaign" ->
  new campaign, `new_campaign` : TrainSim imposed, Game Over, name, scores (`src/trainsim.i`), then
  the bar (`src/bar.i`, `bar_play` ; `BAR=1 aff68.py`) : the door -> the barracks (`src/barracks.i`,
  `barracks_play` ; `BARRACKS=1 aff68.py` ; `-DSTART_BARRACKS` : VOL.PRG starts in the barracks) :
  "Mission Hangar" -> the briefing, "Return to the Bar" -> the bar ; the saved games (the bunks :
  `src/savegame.i`, model `savegame.py`, GAMEDAT\SAVEGAME.WLD in the PC's format ; `SAVE=1 aff68.py`,
  `check_save.py` against the original ; `VOLSV.PRG` / `VOLLD.PRG` : the barracks with the mouse on slot 0's
  "Save" / "Awaken", Return clicks ; "View your medals" : the dress uniform, `check_medals.py`, `VOLME.PRG` ; "Continue Campaign" on the menu when a slot is used) ; Shotglass, the pilots : their
  conversation (`bar_talk` ; `check_anim.py -b k` : against the original ; `-DSTART_BAR` : VOL.PRG
  starts in the bar, mouse on Shotglass ; with `-DSTART_BOARD` : on the killboard,
  `bar_killboard`) ; the TrainSim -> a flight ; in flight, the radio (C, 1-9 : `src/radio.i`, model
  `radio.py`), keys H, B, V, M, F8, views F1-F7 and F9 (`loop.i`, `p_view_target`,
  `p_view_tactical`), the navigation map N (`navmap.i` `map_fl_*`, VOL.PRG `map_play` ;
  `MAP=n [MAP_ESC=1] KEYS="t:31" aff68.py c` : n turns of the map) ; the introduction before the menu
  (`src/intro.i`, model `intro.py`, `check_intro.py [-n]` against the original, `INTRO=1 aff68.py 0 1` ;
  `-DNO_INTRO` : without), then the attract demo (`src/attract.i`, model `attract.py`, `DEMO=n aff68.py 0 1` :
  a key at the n-th check ; `check_ia.py -q -s tools-py/wc/scripts/demo.txt N` against the original) ; `KEYS="t:code,..." aff68.py` : keys at turn t ("c1f" : with Ctrl ; Ctrl S, Ctrl M : sound effects,
  music off / on) ; `check_ia.py -r "step:key"` (`-v N` : every N steps the player at the chosen navigation point, like aff68 NAV ; `-n N` : near the carrier at step N, it as target, no clearance : `NEAR_GAP`, 8 000 ; `NEAR_VISIT=k,...` points visited ; `SHOT=file.png` : the bench's screen at the end ; landing requested : `-n 20 -r "45:c,55:2,65:1"`),
  `check_pc.py -k "step:key"` (bench.KEYS : f1-f12...) ; the sound on a Roland MT-32 : model
  `tools-py/wc/music.py` (the sequencer and the sound effects of WC.EXE, the Roland driver of STRAX.DRV),
  `check_music.py [-s SCRIPT] [-6] TICKS` against the original (the bench's MPU-401, `BENCH_CFG="v r904 z"` ;
  `-6` : `src/music.i` too, in Unicorn, `music68.py`) ; the AdLib (GOG's card) : `check_music.py -a` (the game's calls into
  the driver), model of the driver `tools-py/wc/adlib.py` (STRAX.DRV block 1), **`check_adlib.py [-s SCRIPT] TICKS`** (the
  bench, `bench.opl` : the OPL's writes and the driver's state, 0 gap expected), **`test_adlib.py [-6] [N [SEED]]`** (the
  driver alone in Unicorn, random calls, ~2 s for 20 000 ; `-6` : `src/adlib.i` too, `adlib68.py`), `check_music.py -a -6`
  (music.i + adlib.i against the original's OPL writes) ; `VOLAD.PRG` (`-DADLIB` : 772C = 2, the writes of `ad_buf` to `src/opl.a56`, the DSP,
  the DAC ; no geometry ; `scripts/sound.sh VOLAD.PRG 2000 out.wav`) ; the OPL2 : `tools-py/wc/opl2.py` (`test`, `capture`, `render` ; `Opl2` : the chip, **`check_opl2.py`** against Nuked-OPL3 in
  `tools/nuked-opl3/`, a test tool, 0 different expected ; `Light` : for the DSP), `src/opl.a56`, **`scripts/opl_test.sh [FIRST [LAST]]`**
  (`OPLT.PRG` : the DSP against `Light`, 0 different expected, its load and the worst block's ; a third argument : other writes, `test_opl.py fuzz OUT.pkl TICKS [SEED]` random ones), **`scripts/opl_realtime.sh [VBL [LOAD [RING]]]`** (VOLAD at the real DSP's speed : the ring's underruns, 0 expected), `scripts/dspprof.sh PROG VBL0 VBL1 src/opl.a56` (profile per routine) ; the choice at the start (`-DSND_MENU`, VOL.PRG only : `screen_sound`, hardware.i,
  `snd_card` ; no key, 10 s : the AdLib on a Falcon ; the AdLib : no geometry on the DSP) ; in VOL.PRG (`-DMT32`, unless `-DNO_MUSIC` or
  AUTOTEST) : `src/sound.i` (772C = `snd_card`, the MIDI ACIA by interrupt, Timer A at 60 Hz, the MT-32's start ;
  the game's sound calls : `call_snd` / macros `SND`, `SFX` of ia.i ; data `make_music.py` ->
  `build/data/music.bin`) ; `VOLMU.PRG` (`-DDEBUG_MEM`) : counters at `$3e0` and the bytes sent
  (`scripts/memtrace.sh`) ; `SOUND=1 aff68.py ...` : 772C = 1, the sound's calls of the 68030 compared
  with the model's ;
  `-DLOOK_SCENERY=n` (with START_MISSION) : from turn n the player faces each planet of the series in turn ;
  `-DSTART_MISSION=n` : VOL.PRG starts with mission n of series 1 (1 : Enyo 1), without briefing ; `-DSTART_SERIES=s
  -DSTART_CLASS=c` : of series s, ship_class c flown ; `VOLC2.PRG` to `VOLC6.PRG` : the game from series 2 to 6, briefing,
  take-off ; `VOLOF.PRG` (`-DSTART_OFFICE`) : the colonel's office at once, briefing.office, `check_anim.py -o`,
  aff68 `OFFICE=2FFA=1,...` ; `C244b=2` : a byte) ; `VOLMD.PRG` (`-DSTART_MEDAL=k+1`) : the medal ceremony at once,
  briefing.medal, `check_anim.py -m k`, aff68 `OFFICE=3006=k` ; `VOLCN.PRG` (`-DSTART_CINE=c+1`, `-DCINE_V=v`, `-DCINE_CAMP=p` for the Secret Missions : c 4-5 p 1, c 6-8 p 2) : a
  cinematic of a series' end at once, briefing.cinematic, `check_anim.py -c c:v`, aff68 `MISSION=0 LANDING=30
  OFFICE=3008=c,300A=v` ; `VOLEN.PRG` / `VOLED.PRG` (`-DSTART_END=1/2`) : the end of the campaign, ending.py /
  ending.i, aff68 `SERIES=12 (13) MISSION=3 LANDING=30 SERIES_END=30000`, `check_end.py -v/-d` against the original ;
  campaign missions in the model and aff68 : `SERIES=s MISSION=m` (world.CAMPAIGN ; series 1 to 6 checked) ;
  **rate of the flight** : the original's, variable (`fly`, `turn_cost`, `src/rate.i` made by
  `tools-py/wc/rate_fit.py collect NAME SCRIPT|ENEMY STEPS` then `fit NAME...` ; `-DFIXED_RATE`, implied by AUTOTEST :
  25 fixed steps/s ; `VOLRT.PRG` + `ZONE='$3f0-$3f8' scripts/memtrace.sh` : turns and ticks ; `RATE=1 check_ia.py` :
  the original's steps per second) ;
  the take-off (`src/scramble.i`, after the briefing ; `-DSTART_SCRAMBLE` with START_MISSION : `VOLSC.PRG`) ;
  the pause (P : `disp_62af`, `pause_wait` ; `VOLPZ.PRG` : P at turn 40, waiting) ; `VOLEX.PRG` : the exception traps ;
  keys 1 to 4 : TrainSim against opponent n ; Esc : exit ; `MENU=1 aff68.py` : menu compared
  with the model `title_menu.py`) ; without display : opponent chosen by 1 to 4 in the first 2
  seconds, or 5 : mission 1 of the campaign
  (Enyo 1, cockpit of the Hornet, launch tube ; `-DCAMPAIGN` : forced ; `VOLAC.PRG` : with
  `-DAUTOTEST`, `scripts/shot.sh VOLAC.PRG 360` : tube, 450 : flight towards Nav 1 ; radio forced at turn 100 : 560,
  player at the point at turn 300 : 966 "Objective Reached", its wave, then the end (Esc, turn 400) ; `VOLAS.PRG`
  (`-DFIELD`) : also at the next point at turn 350, asteroid field of Nav 2 (`scripts/series.sh
  VOLAS.PRG 1000 16 50` : asteroids from 1050 to 1550), Esc at turn 700 ; `VOLAU.PRG` (`-DAUTOPILOT`) : key A at turn 30, auto
  pilot (`scripts/series.sh VOLAU.PRG 400 16 25` : cinematic, then the cockpit around 775) ; `VOLMO.PRG` (`-DDEATH=200`) : player
  dead at turn 200 (AE = 4 forced), cinematic of the death and fade to black (`src/death.i` ; `scripts/series.sh VOLMO.PRG 600
  24 25`), then end of the mission and funeral (`src/funeral.i` ; `scripts/series.sh VOLMO.PRG 900 40 50`) ; `VOLEJ.PRG` (`-DEJECTION=200`) : ejection at turn 200 (AE = 2 forced ; `src/ejection.i` ;
  `scripts/series.sh VOLEJ.PRG 600 48 40`) ; `VOLAN.PRG` (`-DLANDING=200`) : at turn 200 player
  in front of the carrier, landing, debriefing in the hangar, summary, debriefing of the commander
  (`src/landing.i`, `src/debriefing.i`, `src/mission_end.i`, `briefing.i` ;
  `scripts/series.sh VOLAN.PRG 600 40 40`, `VOLAN.PRG 1500 16 40`) ; before the mission of the
  campaign, animated briefing (scenes, map, subtitles ; 7 steps of 70 Hz every 5 VBLs) :
  `src/briefing.i`, Space / Esc ; `VOLBR.PRG` : VOLAC with the briefing, `scripts/series.sh
  VOLBR.PRG 500 24 150` : the whole briefing), preparation of the
  mission and launch in 68030 : `src/mission.i`, data `make_mission.py` -> `mission.bin`) ;
  `VOLA.PRG` (`-DAUTOTEST=1` : simulated commands, Esc at turn 400 : `scripts/shot.sh VOLA.PRG
  600`, end message around VBL 1250) ; `VOLB.PRG` (`-DBENCH=1` : 300 turns in a row, time of the turn
  and of the conversion, then turns without a frame, then of each display : `scripts/bench.sh VOLB.PRG 6000` ;
  budget 40 ms). Skipped frames : when several turns are due, all but the last pass without a frame
  (`disp_skip`, `cockpit.i` ; `world.py` : `m.skip`) ; `-DIMAGE_EVERY=n` : one frame every n turns
  (test) ; `SKIP=n tools-py/wc/aff68.py ...` : check ; `-DCHECK_TC` (VOL) : true colour frame compared
  with the screen in index at each frame, wrong pixels in the end message (BENCH : `MEASURE TC n`) ;
  `-DNO_SC_FAST` : the scenery's images through tm_image (`sc_draw` / `sc_erase`, pilots.i) ;
  `-DFLASH_PAINT=1 / 2` : the red flash painted in the true colour screen (1 one line in two, 2 a frame : the game,
  68030 only with INSTR_HALF) ;
  aff68 `DAMAGE=t:i:v,...` : damage of the player's system i (byte D24C + i) set to v at turn t (repairs) ;
  `-DRIGHT_EVERY=n` (with INSTR_HALF ; the game : 2) : the right screen one instruments' frame in n, the radar
  every one (`screens_part`, `right_logic`) ; aff68 `DEFS=INSTR_HALF,RIGHT_EVERY=2`, `STATE_LOG=file` ;
  `-DCHECK_VW` : after each copy of the view, the screen against the view (BENCH : `MEASURE VW n`, 0 ; the only check
  of the marks : aff68, CHECK_TC and CHECK_RT do not see a missing mark) ; `-DNO_SU_MARK` : the ships' original box first ;
  `-DNO_RT` : the view's copy in true colour by su_copy's loop (`rt_build` / `rt_copy`) ; `-DCHECK_RT` : the old
  copy after rt_copy, what it still writes in `MEASURE RT n` (0 ; aff68 does not cover rt_copy) ; `flight_fast` (set by the
  program except on 68060 ; `FAST=0` in aff68) : 64-bit `mulu.l` / `divu.l` in flight.i and ia.i (`fm_r`) ;
  `flight_factors_ready` (to call at the launch, a5 = state) : table of the factors of flight_factor ;
  **`CACHE=1 tools-py/wc/memprof68.py [OPP [TURNS [SKIP]]]`** : cost per routine and per display
  (Unicorn, data cache of the 68030 simulated over 8 placements ; 12.4 cycles per word + 4.9 per
  instruction, fitted on the real 030 ; `SUB=r1,r2` : subroutines, `MISSES=n` : cache conflicts) ;
  Hatari's profile underestimates.
  Score of the TrainSim (all versions of VOL, since 2026-10-28) : on the wall above the view,
  only the changed ends redrawn (`SCORE_SCREEN`, set by flight_game.s) ; `-DSCORE_VIEW` : in the view like
  the original (`VOLBV.PRG` : measure) ; aff68 / memprof68 assemble without it (reference rendering compared with the
  model) : `DEFS=SCORE_SCREEN` for the variant.
  The game (VOL.PRG = WINGFALC.PRG) : `-DDSP_GEOM=1 -DINSTR_HALF=1`, active on the 68030 only (instruments one frame in
  two, `instr_half` ; docs/decisions.md 2026-10-31) ; VOLMF / VOLMF8 / VOLMFG / VOLMFH : the measure in the fight of Enyo 1.
  Features of a PC with EMS (the faces of the radio messages : AE0, cockpit.i `face_*` ; the pilot's hands) : on an
  accelerated machine (`machine_full`, falcon.i : 68040 / 68060, or >= 28 MHz measured with fast memory ; `ems_on`, set by flight_game.s ; `-DEMS_ON` : always ; `EMS=0 aff68.py` : the 68030's game ;
  `VOLACE.PRG` : VOLAC with the faces, `VOLBEM.PRG` : VOLB with them, their cost).
  The pace on a bare Falcon (`-DRATE_SLACK=15`, VOL.PRG : the flight 15 % slower than the reference PC unless `machine_full` ; `fly`, `rate_tick` ; docs/decisions.md 2026-11-07).
  Projection on the DSP (`-DDSP_GEOM`, `src/geom.a56` loaded by `src/loader.a56`, docs/dsp_geometry.md) :
  `VOLG.PRG`, `VOLAG.PRG`, `VOLBG.PRG` ; `scripts/geom_test.sh [N]` (DSPT.PRG : computations and projection of the DSP
  against the model, time), `scripts/geom_tip.sh` (sums of the DGROUP per turn, with / without DSP, `-DSUM_STATE`),
  `DEFS=DSP_GEOM aff68.py` (host port emulated by the model). a56 : `jclr #n,x:addr` with a short address.
  Relaunch (DSP by Dsp_ExecBoot, stop command 8 at the exit) : `RELVOLG.PRG` (twice `VOLRG.PRG`,
  `-DNO_WAIT`). Internal P of the DSP : hot routines before `end_int` (< $200, checked by dsp.py).
  `scripts/profile_flight.sh [START [END [N]]]` : Hatari's profiler in flight (`-DPROFILE`).
  **68030 display against the world of the Falcon in Python** (one run at a time : it assembles into `build/u68`, two runs
  overwrite each other's binary and show false gaps) : `tools-py/wc/aff68.py [OPPONENT
  [TURNS [SEED]]] [-i FILE.png]` (Unicorn, ~15 s for 1 000 turns : DGROUP, screen, view, heap,
  DAC compared with `world.py` after the stage and each turn ; `KEEP=start-end` : writes into the
  DGROUP with the routine ; campaign : `AUTO=n` key A at turn n (images of the cinematics compared ;
  `CINE=folder` : PNG), `EJECT=n` Ctrl E at turn n (ejection ; `LOST=1` : pilot lost), `LANDING=n` landing (and debriefing, end of mission ; `SERIES_END=n` : end of the series ; `WINGMAN_DEAD=p` : wingman p dead, his funeral), `NEAR=n` (+ `NEAR_VISIT`, `KEYS="45:2e,55:3,65:2"`, `QUIET=1` : no random input) : landing requested by the radio, `NAV=n` /
  `RADIO=n` force arrivals and radio messages,
  `NAV_CASE=n` : n forced arrivals called directly ; `BRIEFING=1` : lines of the briefing step by step).
  Briefing against the original : `tools-py/wc/check_briefing.py [-d] [SERIES NUMBER]` (-d : debriefing of the commander) (bench, ~30 s : each
  subtitle to the pixel), `tools-py/wc/check_scenes.py [-d]` (~1 min : first image of each
  scene), `tools-py/wc/check_map.py [-i FOLDER]` (~40 s : navigation map, `navmap.py`),
  `tools-py/wc/check_anim.py [-d] [-i FOLDER]` (~1 min 30 : animations, image by image) ; `BRIEFING_PNG=folder` with `BRIEFING=1` : screens of the 68030. To run after each change of
  the display or of the logic.
  `zmbv.py FILE.avi [-p FOLDER]` : DOSBox video (ZMBV) -> changed frames per second (and one
  PNG image per second) : measure of the frame rate of the original.
- Prototype of the engine (`src/proto.s`, `docs/prototype.md`) : `PROTO8` / `PROTO16` / `PROTO816`
  (`-DENGINE=8|16|816`, interactive), `PROTO8B` / `PROTO16B` / `PROT816B` (`-DBENCH=1` :
  `scripts/bench.sh PROTO16B.PRG 4000`) ; `make PROTO_OPTS=-DFREEZE=n -B build/tests/PROTO16.PRG`
  then `scripts/shot.sh PROTO16.PRG 450` and `tools-py/proto_ref.py n capture.png 16` (reference
  rendering, 0 pixel of gap expected) ; `tools-py/proto_orig.py n...` : the reference compared with the scene
  drawn by the original code (SUPERTM.DRV in Unicorn). Data : `tools-py/make_proto.py` (GOG copy).
  `-DROT=1` (`PROT16R`, `PROT16RB`) : reduced ships turned by `src/scale.i` ; `-DDIRTY=1`
  (`PROT16S`, `PROT16SB`, 16 bits) : dirty rectangles (clearing and cockpit limited to the ships) ;
  **check : `scripts/dirty_check.sh [STEP...]`** (steps 0 to n rendered in a row, `-DSEQUENCE=1`,
  captures with and without DIRTY identical expected).
- Profile : `scripts/profile.sh [STEP [N]]` (Hatari's profiler on step STEP rendered endlessly,
  `-DPROFILE_STEP`, `OPTS` : variant ; cycles and instruction cache misses per address).
  **Profile with it before optimising** : the 256-byte instruction cache often decides.
  Prototype, measures without the TOS at the VBL : `-DNO_FLOPPY=1` (`flock`), `-DVBL_BARE=1` (VBL
  reduced to the counters ; screen no longer changed by the TOS : measures only) : ~0.5 ms per frame.
- Rotation and scaling on the 68030 : `src/scale.i` (`scl_draw` : all the cases of
  SUPERTM ; `rot_reduced` ; `scale_enl.i` + `scale_dec.i` : turned enlargement and its clipped
  drawings, 16 bits ; `scale_straight.i` : 0/90/180/270 ; `SCL_BPP` 1 or 2 ; `-DSCL_PROFILE=1` : without
  the pixel loops of the reduction). Prototype : `-DANGLE0=1` (angle 0 by `rot_straight`).
  **Check : `scripts/scale_test.sh [N [SEED]]`** (Hatari : `ECHT.PRG`, `BPP=2` :
  `ECHT16.PRG` ; cases drawn by `tools-py/wc/test_scale.py`, compared with `scale.py`, 0 gap
  expected ; `S="SMIN SMAX [1]"` : range of scales, right angles) ; fast, on the host :
  `tools-py/wc/scale68.py [N [SEED [BPP [SMIN SMAX [STRAIGHT]]]]]` (the routine in
  Unicorn ; `SCL_SRC=file` : another version). Measure : `scripts/bench.sh ECHB.PRG` ; per range
  of scales : `scripts/scale_measure.sh ["8 48,48 128"]` (`OPTS=-D...` : variant ; cases drawn by
  `test_scale.py case N SEED SMIN SMAX`).
  **Program names in 8.3** : a name of 9 letters is truncated by GEMDOS (another program
  launched).
- Variants : `DEMO.PRG` (skeleton of the kit : gradient + square, arrows/Space/Esc), `DEMOT.PRG`
  (`-DAUTOTEST=1`) ; tools `BANCMEM.PRG`, `RASTEST.PRG` (list kept up to date : name, options, what it is for).

## Tools
- Assembler : vasm (Motorola syntax, `tools/bin/vasmm68k_mot`), direct TOS output (`-Ftos`).
- DSP56001 : a56 (`tools/bin/a56`), through `tools-py/dsp.py`. a56 : no local labels,
  `movec` for the `m` registers, an address register is usable one instruction after it is
  loaded (pipeline).
- Emulator : `/Applications/Hatari.app` (v2.6.1). Options in `scripts/hatari-common.sh` :
  Falcon 16 MHz, 14 MB, RGB PAL 50 Hz, EmuTOS 1.4 FR. `MONITOR=vga`, `MACHINE=tt`,
  `CPULEVEL=6 CPUCLOCK=32` (68060), `MEMSIZE=4`, `HATARI_EXTRA="--addr24 off --ttram 64"`.
- Python : `tools/venv/bin/python` (capstone, pillow, numpy, unicorn). Tools in `tools-py/`.
- Reference original : PC DOS, GOG version (WC1 + Secret Missions 1 and 2), copied into `orig/gog`
  (from `/Applications/Wing Commander.app/Contents/Resources/game`) ; played in the provided DOSBox
  (`dosboxWC.conf`, `cycles=4000`).
- Analysis help only (never executed nor delivered) : Amiga CD32 ("Dangerous Streets & Wing
  Commander", Europe), the owner's disc image (not versioned) ; FS-UAE.
- Analysis of the original : `docs/analysis.md` (to keep up to date).

## Layout
- `src/` : 68030 assembler sources (`falcon.i`, `ikbd.i`, `lzb.i` : base of the kit)
- `scripts/` : build, run, captures, measures
- `tools-py/`, `tools-c/` : analysis, conversion and compression tools
- `docs/` : analysis of the original, decisions, measures, tests on real hardware
- `data/` : versioned files without data of the game (manifest)
- `orig/`, `assets/extracted/`, `assets/state/`, `emu/amiga/` : data of the original game, saved
  states, ROM - **gitignored, never commit**

## Architecture decisions (to follow)
1. **Game logic at a fixed 50 Hz**, independent of the display : one "tick" per 50 Hz VBL
   (`clock50`). All speeds, timers and animations in 50 Hz ticks (the values of the original are
   kept as they are). Never write logic "per displayed frame".
2. **Rendering separate from the logic**, organised by layer : the logic produces a state, the
   rendering draws it. Going from 25 to 50 fps must remain work on the rendering only.
3. **Engine** : measured prototype (`docs/prototype.md`) : worst screen of the flight in direct 16-bit
   true colour 25.4 ms (Hatari), 8 bits + conversion to planes 83.4 ms (discarded). **Provisional decision
   (2026-10-21) : 16-bit true colour (RGB565), direct drawing** ; to review after the tests on a real
   Falcon (bus stealing of the Videl not emulated : `docs/hardware-tests.md` P1-P5). Chunky variant kept
   (option `CHUNKY`) for the TT (planes) and the CT60.
4. **Roadmap** : first a version faithful to the original (14 MB, few compromises),
   "Quality" reference rendering identical to the pixel ; 4 MB : the same program, images in a cache of blocks
   (`pilots.i`, `docs/decisions.md` 2026-11-06 ; `DEFS=IMG_STRESS=size aff68.py`, `scripts/mem_test.sh`,
   `tools-py/wc/image_cache.py`) ; then 50 fps, TT, CT60.
   Do not close these doors (data that can be precomputed at loading time, rendering by layer).
5. **The player brings his GOG copy** (`docs/decisions.md` 2026-10-20) : the program and the repository
   contain neither data nor code of the original ; the Falcon recognises the version (manifest),
   converts the data itself (68030 converter identical byte for byte to the Python model),
   reads the tables of the game in the player's files (never copied into our sources) ; logic
   reimplemented from `docs/analysis.md`, no transcribed disassembly in the sources.
6. **Rate of the flight : 25 fixed steps/s, one step every 2 ticks of 50 Hz** (`docs/decisions.md`
   2026-10-21). The original advances by one step per frame, without a clock (~23 steps/s in GOG's DOSBox
   at 4000 cycles, 11 to 35 according to the load) : the values per step (speeds, durations, Time counter
   of the simulator...) are kept as they are. The durations of the original in ticks of 60 Hz
   (interface, messages, blinking, double click) are converted to ticks of 50 Hz (x 5/6) to
   keep their real duration.

## VGA monitor, TT030, CT60
Common base (`falcon.i`, see the kit) : the game is written for RGB/TV PAL 50 Hz, converted at
startup for VGA (`screen_mode`, `vga_margin`, `clock50` on `$4ba`/4, `vsync` skips one VBL
in 6). Desktop in NTSC (real Falcon, original TOS 4.04) : `VsetScreen(.., 3, mode)` keeps the PAL bit
of the desktop (60 Hz : logic and music 20 % too fast) ; `set_pal_mode` (falcon.i : VsetMode after
each VsetScreen that changes the mode) brings 50 Hz back. Safety net : `measure_vbl` (at startup) counts 25 VBLs
on Timer C and sets `vbl_60` as in VGA (`vbl_measured` ; `-DVBL_60`, `-DNO_VBL_MEASURE`,
`-DTEST_VBL_MEASURE` : result at `$3e0`, `scripts/memtrace.sh` : 100 in RGB, ~84 in VGA). TT : **`WINGTT.PRG`** (`TT_OPTS` of the Makefile : `-DTT_GAME -DSCREEN8`, window 320, header flags 7 ; sound : none, the AdLib on the 68030 (`src/opl68.i` = `opl2.Tt` to the bit,
tables `make_opl68.py` -> `build/data/opl68tab.i` ; sound.i `snd_dma_send` : ad_buf's writes each Timer A tick, the DMA's ring at
12 517 Hz ; `scripts/opl68_test.sh [FIRST LAST [WRITES.pkl]]` : OPLT68.PRG against the model, 0 difference, its load ;
`scripts/opl68_live.sh [VBL]` : VOLTTAL, the game's writes and DMA bytes against the model ; `VOLTTMA` : VOLTTMF with it, its
cost ; docs/decisions.md 2026-12-24) or the MT-32 ; `VOLTTAC`, `VOLTTAN`, `VOLTTMO`, `VOLTTBR` : its AUTOTEST paths ; `VOLTTMF`, `VOLTTMS` : the fight's measure in TT-RAM, in ST-RAM, `TTCOPYT` : the copy to the screen, not in those measures (T6) ; `MACHINE=tt scripts/shot.sh`), each program refusing the other's machine (`hardware.i`, on `TT_GAME` ; `WING8.PRG` : the Falcon game in 8 bits, VOL's options + `-DSCREEN8` without FLASH_PAINT, V47) ; `machine_tt` (cookie `_MCH`), drawn in 320x200 and copied in TT low
(`tt_show`), palette through `palette_addr` (never `$ff9800` directly) ; a palette of disp_convert given with its screen (`tt_pal_staged` -> tt_show -> `pal_stage` -> tt_vbl, T9). CT60 : `flush_caches`,
`cpusha dc` before each screen change, no instruction missing from the 68060 (64-bit `mulu.l`,
`movep`...). Never give the Videl the address of a buffer in fast memory (`fast_to_st`).

## Limits of Hatari (Falcon) to know
Videl rendered in one block per frame : no raster effect (palette or address changed during the frame
has no effect), `$ff820e` ignored, `VWRAP` taken as the displayed width, no bus stealing by the video
(optimistic measures), speed of a 68060 not representative, joypad not simulated (port A). The
engine renders each frame in software ; the rest is checked on real hardware (`RASTEST.PRG`,
`BANCMEM.PRG`, `docs/hardware-tests.md`).

## Falcon conventions
- Visible window : 320x200 full screen, like the VGA mode 13h of the PC (to confirm according to the reference
  version) (`WIN_X0`, `WIN_W`, `WIN_H` of `falcon.i`) ; all drawing is
  clipped to the window.
- 8-bit 320x200 video : interleaved planes (8 words per group of 16 px, 320 bytes per line), VsetMode
  mode `$23` (BPS8|PAL), palette saved/restored. Screens in ST-RAM (Mxalloc mode 0), aligned
  on 256 ; data in any memory (mode 3).
- Each program does `include "falcon.i"` and defines `main` (a6 = screen, supervisor).
- Keyboard and joystick : `src/ikbd.i` (ACIA interrupt) : `joy1`, `keys`, `joy_all`. The TOS
  path (`Kbdvbase`/`joyvec`) received nothing in Hatari + EmuTOS.
- Constants shared by Python and the assembler : generated in `build/data/*.i`, never copied.
- numpy data for the Falcon : always `.astype(">u2")` (a scalar or an `np.concatenate`
  goes back to little-endian).
- Data by table (compressed `.DAT`, `lzb.i`), read during the loading screens like
  the original ; the code reaches it through pointers.
- make compares the dates to the second : a file regenerated in the same second as its target
  does not make it rebuilt (`scripts/scale_test.sh` deletes its .PRG after drawing the cases).
- vasm : **do not use `elseif`** (always taken as true) ; an expression of several
  symbols defined further down may be computed wrongly (check in a `-L` listing) ; avoid
  labels that are directives (`image`...) ; check that a variant differs (`md5` of the .PRG).
- Video address : write `$ff8201`, `$ff8203`, then `$ff820d` (otherwise the low byte is reset to 0).
- TOS's key click and repeat (conterm `$484`, bits 0, 1) : off from the start, back at the exit (`falcon.i`) : a key held at `install_ikbd` would repeat for ever.
- MFP under TOS : software end of interrupt (`bclr #n,$fffffa0f/11`).
- Source code in plain ASCII (tool compatibility), **in English** (since 2026-10-29 : comments,
  labels, names of functions, variables and files ; old names in `docs/english-names.txt`).
  Falcon-side file names (PRG, DAT, BIN, TXT read or written on the Falcon : `VOL.PRG`,
  `MESURES.TXT`, `SOMME.BIN`, `VOLDIAG.TXT`...) keep their old names. Docs in English ;
  explanations to the owner in French.
