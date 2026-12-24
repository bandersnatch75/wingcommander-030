# Log of the decisions

Each structuring decision, dated, with its reasons and the measures that motivated it (and the
abandoned trials : they avoid going down the same path again). The most important ones are repeated
in `CLAUDE.md` (Architecture decisions).

## YYYY-MM-DD : title
- Context :
- Options measured :
- Decision :
- Consequences / doors left open :

## 2026-10-20 : creation of the project
- Context : new port, created by `new-port.sh` (kit v0.2), tools copied from
  `tempest-falcon` ; program `WINGCOM.PRG` (7 letters : short name, see the TOS 1.62 trap of the
  long paths) ; skeleton checked (`DEMO.PRG` at 400 VBLs : gradient + square).
- Open (for the owner) : reference version (PC DOS or Amiga CD32, see `docs/analysis.md`),
  copy of the original in `orig/`, engine (8 bits planes + chunky->planes, or 16-bit true colour :
  to measure on a prototype of the combat), rate of the logic (the PC original may have no
  fixed clock).

## 2026-10-20 : PC (GOG) version as the reference, the player brings his copy
- Context : choice of the owner. Unlike the previous ports (data converted on the
  Mac and delivered with the game, hence not distributable), the port must be distributable : **the
  program contains no data nor any code of the original** ; the player copies his version
  bought on GOG onto the disk of the Falcon and the program takes from it what it needs (model of
  ScummVM, OpenRCT2, devilutionX). This is not legal advice : it is the usual model of these
  projects ; names and logos of Origin/EA not to be used on our screens.
- What the player provides : the `game` folder of GOG (`WC.EXE`, `SM2.EXE`, `GAMEDAT\` : 85
  files, 6.9 MB, 8.3 names), copied as it is next to `WINGCOM.PRG` (proposal, to confirm).
- Consequences :
  1. **Recognition of the version** : versioned manifest `data/gog_manifest.txt` (name, size,
     md5 : fingerprints, no data ; `tools-py/wc/manifest.py`). On the Falcon : sizes +
     fast checksum (md5 too slow over 6.9 MB ? to measure), table generated from the
     manifest ; unknown version -> clear message, no crash. `SAVEGAME.WLD` and the `.CFG`
     change at the player's : outside the check.
  2. **Conversion on the Falcon** : what the kit usually does in Python (`make_assets.py` ->
     `.DAT`) must run in 68030, at the first launch (installation that writes our compressed
     `.DAT`, with a progress screen) or at loading time. The Python stays the **reference
     model** : the 68030 converter must produce files identical byte for byte
     (md5 comparison under Hatari, like the log of the replay of Tempest).
  3. **Tables of the game** (characteristics of the ships, texts, AI...) : read from the files of the
     player (including `WC.EXE` if they are there), never copied into our sources ; our sources
     only have offsets and formats.
  4. **Logic rewritten** from the analysis (the x86 code cannot run on the 68030) ; no
     transcription of the disassembly in the distributed sources : the behaviour is described in
     `docs/analysis.md`, and reimplemented.
  5. **Amiga version (CD32)** : analysis help only (68000 code more readable for us, to
     check : same data formats ? same algorithms ?), never executed nor delivered, since
     the player provides the PC version.
  6. Distribution : the kit (`scripts/kit-test.sh`) and the archive only contain our programs ;
     `readme.txt` explains where to find the files (GOG installation on Windows or Mac,
     `innoextract` for the offline installer : to check).
  7. Memory : 6.9 MB raw ; the 4 MB variant requires reading the data on demand (the PC
     did it too, in 640 KB).
- Open : engine (prototype of the combat), rate of the logic (clock of the PC to find).

## 2026-10-21 : rate of the flight, 25 fixed steps/s
- Context : the flight loop of the original (`0x6ec3`, `docs/analysis.md` "Flight loop") advances
  by one step per frame, without waiting or a clock : its speed depends on the processor. Measured in
  GOG's DOSBox at `cycles=4000` (setting of GOG, ~ a PC of 1990) : 11 to 35 steps/s according to the load,
  ~23 on average (Time counter of the simulator, `tools-py/wc/zmbv.py`) ; at 8000 cycles the game goes
  clearly faster (seen by the owner). There is therefore no "official" rate.
- Options : one step per tick (50 steps/s : twice too fast) ; one step every 2 ticks (25 steps/s) ;
  every 3 ticks (16.7 steps/s : slower than the average) ; variable rate imitating the original
  (contrary to decision 1, irregular).
- **Decision (owner) : 25 fixed steps/s, one step every 2 ticks of 50 Hz.** Close to the
  measured average, regular (no slowdown in the dogfights, where the original went down to
  11-20 steps/s) ; compatible with decision 1 (logic on `clock50`).
- Consequences :
  - values per step of the original kept as they are (speeds, rotations, durations counted in
    steps, Time counter of the simulator) ;
  - durations of the original counted in ticks of 60 Hz (counter `[0x84B4]`/`[0x84B8]` : interface,
    messages, blinking at 20 Hz, double click of 20 ticks) : converted to ticks of 50 Hz
    (x 5/6) to keep their real duration ;
  - rendering : 25 fps aimed at (one frame per step) ; if the Falcon does not keep up, the logic stays at
    25 steps/s and the rendering skips frames (decision 2) ; a 50 fps variant could interpolate
    later ;
  - the reference "Quality" = the original at 25 steps/s : the frozen captures (`-DFREEZE`) count in
    steps.

## 2026-10-21 : prototype of the flight engine (decision waiting for the real Falcon)
- Context : worst screen of the flight (front cockpit, 6 ships including one at scale 2.2 filling the
  view, 100 stars ; 320x105 strip of the windows redrawn at each frame), budget 40 ms
  (25 fps). Details and figures : `docs/prototype.md`.
- Measure (Hatari, worst step) : 8 bits + conversion to planes 83.4 ms (the conversion alone : 66 ms) ;
  **direct 16-bit true colour 25.4 ms** ; chunky + 16-bit conversion 31.6 ms.
- Discarded : the 8 bits in planes with a full conversion (12 fps at worst).
- Recommended (to validate) : 16-bit true colour with direct drawing, the chunky variant kept for the
  TT (planes) and the CT60 ; **to confirm on a real Falcon** (`docs/hardware-tests.md` P1-P5) :
  Hatari does not emulate the bus stealing of the Videl, heavier in true colour.

## 2026-10-21 : flight engine in 16-bit true colour (provisional decision)
- Decision of the owner, without a real Falcon for now : **16-bit true colour (RGB565),
  direct drawing** into the screen (`ENGINE=16` of the prototype ; 25.4 ms at the worst step under Hatari).
- **Provisional** : to review as soon as the tests P1-P5 (`docs/hardware-tests.md`) have been done on
  a real Falcon (bus stealing of the Videl in true colour, not emulated by Hatari). If the margin disappears :
  new 8-bit prototype without a full conversion (`docs/prototype.md`, Recommendation).
- Doors left open : the drawing keeps a chunky variant (index in a buffer : option
  `CHUNKY`) for the TT (no true colour : planes) and the CT60 (buffer in fast memory) ; data
  in palette index (colours converted by a table of 256 words when drawing).

## 2026-10-23 : port of the flight logic to 68030, checked against the Python model
- Context : the Python model (`tools-py/wc/flight.py`, `ia.py`) replays the full step of the original
  (`0x5515`) to the bit (`docs/analysis.md` "Full step") ; it becomes the reference of the port.
- **Flight state** : a block of 64 KB at the same addresses as the data segment of the original
  (DGROUP), in 68000 order (big-endian). The 68030 code follows the model address by address ;
  `tools-py/wc/state68.py` converts a DGROUP of the original (map of the sizes of the fields, to
  complete along the port). Tables (cosine, arc cosine, tree of the hypotenuses : 90 nodes)
  read from the player's `WC.EXE`, never distributed.
- **Exactness** : each routine reproduces the algorithm of the original, overflows included (e.g. :
  long division of `0x89ec`, 32-bit remainder of the root `0x8cd1`). No instruction missing
  from the 68060 (64-bit products in 16-bit words, bit-by-bit divisions).
- **Rate** : unchanged (decision of 2026-10-21) : the logic runs on `clock50`, one step of
  the original every 2 ticks (25 steps/s), separate from the rendering.
- **Check** : `scripts/flight68_test.sh [N [SEED]]` : Python draws N cases per routine
  (`build/data/volt.bin`), `VOLT.PRG` computes them in Hatari, Python compares with the model. First
  stage (`src/flight.i`) : fmul, fdiv, hypotenuse factor, length, random, root, cosine /
  sine, arc cosine / sine, scalar and vector products, normalisation : 33 000 cases, 0 gap.
- Useful side effect : the test showed that the Python model of `0x8cd1` (exact root) was
  wrong by 1 or 2 on the big values ; the original, called in the bench, gives the values
  of the 68030 (32-bit remainder). Model fixed ; full step still at 0 gap.
- Second stage (same day) : **functions of an object** (`src/flight.i`) : rotations (`0x2b155`),
  motion (`0x2b1e0`, states 1, 3, 5, 6 ; sound of the afterburner, acceleration step of the
  player), actuator (`0x2ceb6`, state 8), set point (`0x2d09b`, `0x2d124`), afterburner
  (`0x2f80d`). Checked on **states of real games** : `scripts/flight68_object.sh [SEED]`
  (`STATES=n` : n snapshots per opponent captured in the bench, the player firing) ; each
  function applied to each object concerned, plus forced variants (state, timer, roll,
  `C364`) for the rare branches ; fields of the object and global state touched compared : 48 states,
  2 378 cases, 0 gap.
- Map of the state (`state68.py`) : raw copy of the segment (right bytes), then words and longs
  swapped ; **size of each array** to respect (62 objects, camera included ; 10 for the
  arrays of the ships : state, timer, aimed angles, flags, maximum speed, pilot,
  energy, `C364`) : an array too long swaps the start of the next one twice.
- Traps of the 68030 met : word index (`.w`) sign extended (addresses >= 0x8000 : long
  index) ; `flight_fmul` destroys d2-d6 (loop counters in d7).
- Third stage (2026-10-24) : **AI and combats** (`src/ia.i`, `src/combat.i`) : all of `ia.py`
  used by the flight step : perception, threats, targets, situation, choice and execution of the 47
  manoeuvres, orders 2, 4, 5, formations, shots, missiles, decoys, collisions, damage (shields,
  armour, systems of the enemies and of the player), destruction, victory, debris, lifetime,
  new wave, camera, and the **full step `0x5515`**.
  - Conventions : arguments in d0-d3 (objects : signed words, -1 included), a0-a1 (vectors) ;
    d4-d7, a2-a4, a6 kept ; local variables on the stack (`link a6`), because damage, explosions
    and collisions call each other in cascade. Primitives of `flight.i` wrapped (`m_fmul`...).
  - Outside the model, by hooks of the program : sound driver (sound, object, priority, volume ->
    handle), displays of the cockpit (offset of the original's function -> value), branches
    not modelled (`flight_not_modelled` : code, return to `nm_return`, stack `nm_sp`).
  - Check : `scripts/ia68_test.sh [SEED [OPS]]` : 133 states (16 games of the bench,
    `capture_combat.py`, half of them with forced impacts, plus a quarter of those of VOLO), 20
    operations (roots, subfunctions, full step) ; real states and forced variants with the
    functions of the model (cloned ships : escorts, leader, wingman, chase ; objects created :
    shots, missiles, decoys, mines, wrecks ; aiming mode, pilots, random generators...),
    always consistent with the original (an impossible forcing makes arrays overflow) ;
    cases the model does not finish discarded. Compared : whole DGROUP, value returned, sounds,
    displays, branch not modelled. Seeds 1 and 2 : ~30 000 cases each, 0 gap.
    Coverage of the model : all the lines used by the step except about fifteen (bounds
    of the arc cosine outside the table, distance exactly equal...) ; unreachable in the original
    (`0x444c9` beyond the ships, manoeuvre 39 without a target) or not modelled : noted.
  - Lots : the states (64 KB) and the cases do not fit in memory at once : a lot of 6 MB at
    most per run of Hatari, which stops at the end (NatFeats `NF_SHUTDOWN`, `--natfeats on`,
    `-DHATARI_STOP`) : ~8 min for 30 000 cases.
- **Map of the state** redone (`state68.py`) : **arrays per object of 64 entries** (not 62 : the
  next table starts at `base + 64 x size`), 10 for the ships ; animation scripts
  (pointed to by the field +0x18 of the classes, read from WC.EXE) ; records of the classes, of the pilots
  (0x2A) and of the waves / navigation points (0x4D) ; variables. Built without overlapping.
  `test_ia68.py` checks that each word and long read or written by the model is in it.
- **Overflows of the original** (`docs/analysis.md`, "Full step") : without effect in 68000 order
  when the value does not change (reads again by the model), reproduced else : low word of the long
  +0xC of the classes read as a word (+0xE in 68000) ; team of object -1 (high word of the energy of
  ship 9) ; team of the objects 10-14 (bytes of the stages of the manoeuvres, read backwards) ;
  byte written after a list of 10 weapons (in the next ship).
- Fourth stage (2026-10-24) : **continuous full step** (operation 21 of IAT.PRG) : from
  each real state, 500 steps `0x5515` in a row in 68030, each step recorded (changes of the
  DGROUP, displays, sounds) and compared with the model playing the same game : 133 states, with and without
  modified random generators, 266 games, **132 262 steps, 0 gap** (`STEP=500
  scripts/ia68_test.sh 1 21`, ~16 min ; `STEP=n` : length). A branch not modelled stops the
  game on both sides (3 games). Without rendering or commands : the player flies straight, the fields
  written by the drawing (position on the screen `ACC4`, vectors seen from the camera `CE9A`) keep their
  starting value. Found : a shot hitting the player with a zero camera vector (`0x27262`
  then writes neither azimuth nor elevation : uninitialised variables of the original) : branch not
  modelled, in the model as in 68030.
- Next : plug the logic into the loop of the game (rate, commands of the player, rendering that keeps
  `ACC4` and `CE9A` up to date).

## 2026-10-24 : flight loop in 68030 on the Falcon (VOL.PRG)

- **Loop** (`src/loop.i`, same names as the model `ia.py`) : turn `0x6ec3` = commands
  `0x6347` (event queue `0x5aed`, keyboard stick `0x5725` and mouse, rotation speeds
  `0x5a2e`, firing `0x59ea` / `0x2f726`, set point `0x2fe2e`, afterburner `0x2fe88`, decoy), step
  `0x5515`, minimal rendering `0x6ca0` / `0x6b06` (shaking `0x556c`, projection `0x28d7b` : `ACC4`,
  `AD44`, `CE9A`, `B862`, `B8F6`, views of the ships `0x29178` / `0x29246`), time of the TrainSim
  `0x6bfa`. Outside the model, by hooks : input module (`hook_entry`), drawing and cockpit,
  sounds. Space dust and flames of the engines (`0x2a9a6`, `0x2f8ea`, `0x2fab7`) read
  data outside the DGROUP : they stay boundaries, to do with the real rendering.
- **Decoy of the player** and **choice of the weapon** (`0x2244c`, `0x24fad`) modelled (they were
  outside the model) : 0 gap against the original (`check_ia.py -k`, 3 opponents ; the 4th, Dralthi,
  stops in the bench, with or without them, on a jump outside the code at ff40:0b60 : cause to find).
- **Check** (operation 22 of IAT.PRG) : each real state plays N turns in a row with
  scripted inputs (mouse inside and outside the view, buttons, double clicks, flight keys held and
  released, Ctrl / Alt / Shift, states of the commands), whole DGROUP, value, sounds and displays
  compared with the model at each turn : 133 games x 50 turns, **6 650 turns, 0 gap**, no
  branch not modelled ; full suite (seed 1) : 133 games x 300 turns, **39 900 turns, 0
  gap**, and all the other operations at 0 gap (~20 min). The input module itself is
  a boundary (the script replaces that of the original on both sides).
- **Input module of the Falcon** (`src/inputs.i`) : rebuilds the queue at each turn like `0xcfc`
  (disassembled, `docs/analysis.md`) from `keys` and the mouse of `ikbd.i` (relative packets,
  `enable_mouse` : the joystick command `$14` turns the mouse off). PC codes = Atari codes for
  the flight keys, except the numeric keypad (table `pc_atari`). Time at 60 ticks/s (clock50 x
  6 / 5 : delay of the double click). Joystick (class 6) : not yet.
- **Rate** : one turn every two ticks of `clock50` (25 steps/s, decision of 2026-10-21), 4
  turns caught up at most ; rendering at each VBL, separate (it reads `ACC4`, `AD44`, `B8F6`, the stick,
  the time). Starting state : a TrainSim state captured in the original (`make_vol.py`) ; later :
  the state built by the launch of the game.
- Measures (Hatari) : `VOLA.PRG` plays 400 turns (firing, stick, speed, roll), Esc at turn 400
  : "End of the flight : AE = 5, turns : 401" ; keys checked by `keytest.sh` (control A : stick at the
  centre ; up : pitch 9 ; right : yaw 8 ; Del : roll). Mouse : tried by hand
  in Hatari in a window (`scripts/run.sh VOL.PRG`) by the owner : correct ; the real machine remains
  (`docs/hardware-tests.md` F4).

## 2026-10-24 : preparation of a TrainSim mission modelled (stage A)

- Goal : have the Falcon build the state of the first turn instead of a captured state. Stage A :
  Python model (`tools-py/wc/mission.py`) of what the original does from the head of a TrainSim
  stage (`0x41adb`) to the first turn of the loop : preparation (`0x305c7` : missions
  file, objects reset, ships, navigation points), launch (`0x3b4ee`, 40 steps),
  start of the loop (`0x30e9f`, view `0x2a1bd`, scenery `0x2a893`). `docs/analysis.md`.
- **Boundaries** (writes recorded on the original then replayed, like the displays) :
  loading of the blocks of the files (`0x72db`, `0x10612`), images of the classes and of the cockpit
  (`0x307f9`, `0x30afb`, `0x3eeda`, `0x3f587`, `0x3e96f`, `0x3f068`, `0x3ea73`), memory
  (`0x70c4`), screen (`0x5415`, `0x3e516`), sound (`0x83f6`), navigation map (`0x229d5`). The
  model reads the data of the mission from the player's file (`GAMEDAT/MODULE.000`).
- **Check** (`check_ia.py -p`) : the hooks are placed before the click on the opponent.
  The overlays load and move during the preparation : their functions are
  recognised there at each instruction (24 bytes, without the segment of the far calls, relocated), and
  their returns by the stack pointer (the return address is corrected when the overlay moves).
  Overall check : DGROUP at the head of the stage and at the first turn, compared with the model played
  in one go (`mission.F_stage_trainsim`). **0 byte of gap against the 4 opponents** ; each
  function too (`0x305c7`, `0x3601a`, `0x3f51e`, `0x30627`, `0x31c3e`, `0x3b4ee`, 40 x `0x6d7d`,
  `0x30e9f`, `0x2a1bd`, `0x2a893`).
- `ia.F_30dfc` (start of a wave, in flight too) : the escorts are no longer a branch not
  modelled (unloading `0x30afb`, loading `0x307f9` : boundaries).
- Remaining : only the first stage is checked (the next ones require winning the
  previous one) ; stage B : the state before the choice of the opponent (menus, flight of the start of the
  campaign) ; stage C : 68030 port, and the fields of the boundaries read by the loop (view,
  cockpit, images of the classes) to be provided by the Falcon.

## 2026-10-24 : state before the TrainSim stage (stage B)

- Question : of the state left by the menus and the flight of the start of the campaign, what do the
  preparation of the mission and the loop read ? Measure (`tools-py/wc/start_state.py`, state of the head
  of the stage recorded by `STAGE=f.pkl check_ia.py -p`) : the model plays the stage then 400 turns
  (scripted inputs) in a memory that notes each byte **read before being written** :
  3 710 bytes, of which 3 287 equal to the DGROUP of WC.EXE (file ; uninitialised area `D6B0..` at
  0 ; no relocation involved), 423 different.
- The 423, tried family by family (put back to their value of the file, game replayed) :
  
- **without effect** over 300 to 400 turns : leftovers of old objects, `8A82`, `AE60`, `B84C`,
    `BB90`, `C310`... ;
  - **`8CF4`** only : `0x30627` looks for the first pilot record of type 8 beyond the 32
    of the mission (overflow of the original) ; no use in the TrainSim ;
  
- **depending on what was played before** : view vectors of the previous image
    (`9F5A..A52A`, read by `0x29246`), rest of the root (`3F4A..`) : they give the image angle
    `BEB2` of a ship, which then enters its flight (Krant : gap at turn ~357, Gratha
    ~49). The original depends here on the scripted flight of the start of the campaign (or of a mission played
    before). **Decision : set to 0**, as in a program just loaded ; the
    logic stays exact, only the starting point differs ;
  
- **necessary** : the chosen opponent (`3079` : 0 Salthi, 1 Dralthi, 2 Krant, 3 Gratha ; a
    stage won goes to the next one), the seeds of the three random generators (`3BD0`, `7728`,
    `87F2` : free), and seven values of the PC, of the input module and of the cockpit : video mode
    `80F8` = 0x13, delay of the double click `84C0` = 20, joystick absent `76D6` = -1, scale of the
    projection `3BE0` = 0xE8, rectangle of the view `A816..A81C` = (0, 0, 231, 80), offset of the
    cockpit `8DE6` / `8DE8` = (0x30, 0x8E), mode of the screen `BF32` = 1 (the last four are
    written by the functions of the cockpit `0x3ea73` / `0x3f068` : to be computed by the Falcon,
    stage C) ; plus the name of the missions file (the Falcon reads `MODULE.000` itself).
- **Check** : `start_state.state_initial(exe, opponent, seeds)` (WC.EXE + these fields) against
  the original whose history leftovers are reset to 0 : no byte read before being written
  differs, same games (401, 401, 401, 315 turns ; the 4 opponents) ; the only differences, at
  turn 0, are bytes not yet rewritten.
- Next : stage C, the 68030 port (initial state from WC.EXE, preparation, launch), and the
  values of the cockpit computed instead of recorded.

## 2026-10-24 : the TrainSim stage built and played by the Falcon (stage C)

- **Space dust** (`0x2a9a6`, at each rendered frame) : it draws at random (generators
  `3BD0`, `7728`) and puts back the scenery objects 0x22-0x30 ; left as a boundary, the random of the
  Falcon diverged from the first turn. Modelled (`ia.F_2a9a6`, with `0x2a78b` and the initial
  scenery `0x2a893`) : 0 gap against the original (4 opponents, ~3 600 calls in flight, 640 at the
  launch), then in 68030 (`loop.i`).
- **Boundaries the Falcon's way** (`tools-py/wc/boundaries.py`, `src/mission.i`) : the
  functions of images, of cockpit and of files do what the logic needs. Far pointers
  of the PC (loaded images) -> non-zero handles (file << 16 | block + 1) : the
  logic only tests them for zero (`0x2cacc` : neighbouring class if the image is missing) and
  copies them. The images of list `2D22` are loaded within the limit of the free memory of the PC
  (`[9D7E]` = 36 555 bytes in GOG's DOSBox) : only the first two (classes 57, 49)
  fit ; reproduced as it is (constant of the reference machine, like the video mode).
  Geometry of the view (`3BE0`.., rectangle `A816`..) read from the table of the views of the cockpit
  (`PCSHIP.V04`, block 6, `0x87c1`), start of the weapons (`8DE6`) from the tables `470C` / `64CE`,
  modes of the screens (`0x3efc2`).
- **Initial state** (`start_state.state_falcon`) : the DGROUP of WC.EXE, the opponent, the seeds,
  and four constants of the reference machine (video mode, double click, no joystick,
  free memory). Check : the stage and 400 turns played by the model from this state, with these
  boundaries, against the original (history leftovers at 0) : same games (4 opponents, same
  lengths), same fields of the logic ; the only differences are the pointers, the display and the state
  specific to the input module.
- **Accepted gap** : `8CF4` (first pilot record of type 8) : the original looks for it beyond
  the 32 records of the mission, until it wraps around the segment (thousands of words, whose
  byte order differs between the PC and the 68030) ; no use in the TrainSim. The Falcon looks for it
  among the 32 (-1 else).
- **68030** (`src/mission.i`, data `make_mission.py` -> `build/data/mission.bin` : the blocks
  of MODULE.000 of the 4 missions, the table of the views, the size of the image blocks, already in
  68000 order) : operation 23 of IAT.PRG (state built from WC.EXE, 4 opponents x 2 seeds :
  the stage then loop turns, whole DGROUP compared with the model at each turn) : 0 gap.
- **VOL.PRG** starts from this state (`make_vol.py`), opponent chosen by 1 to 4 at the launch,
  preparation, launch of 40 steps shown (one per turn), then the loop.

## 2026-10-24 : display of the original in 68030 in VOL.PRG (R3)
- **Rendering in index like the PC** : view (232 x 81) and screen (320 x 200) in buffers of one byte per
  pixel, lines of 320 bytes, same descriptors, tables of lines and far pointers as
  the original (segments of the PC translated by `far_addr` : A000 -> screen, VIEW_SEG -> view, 8000-8FFF
  -> far heap, DGROUP -> a5, handles -> images.bin). The routines of the display are
  ports of the functions of WC.EXE and of the drivers (SUPERTM, TM), to the pixel, on the state of the game in
  68000 order ; a PC word read at any address (cos / sin outside their table, like
  the original) goes through `pc_word` and the map of the bytes.
- **Reference** : the world of the Falcon in Python (`world.py`, itself equal to the original in the
  bench) ; the 68030 is compared with it in Unicorn (`aff68.py`), whole state and pixels, at each turn.
- **True colour display** by conversion of the marked lines (shadow copy, palette of the DAC),
  a single screen like the VGA ; copy of the view limited to the changed lines. 39 ms per turn under
  Hatari (budget 40) : margin to confirm on a real Falcon (test V1 ; if it is missing : 8-bit screen,
  `docs/prototype.md`).

## 2026-10-24 : skipped frames when the drawing does not keep up (VOL.PRG)
- Real 68030 : ~81 ms per drawn turn for 40 ms (25 turns per second) ; 68060 : ~28 ms. Choice
  of the owner : the logic keeps its 25 turns per second, the frame is skipped if needed (the
  68030 "acceptable", the 68060 the high reference), then the drawing is optimised.
- When several turns are due (`flight_game.s`, up to `TURNS_MAX` = 8), all but the last
  pass without a frame (`disp_skip`, `cockpit.i` / `disp_hook`) : the displays that only
  draw are skipped (view, objects, stars, texts, copy, strip) ; three displays nevertheless change
  the state of the game and keep that part : the instruments `0x24bba` (choice of the target
  `0x240b1`, damage `0x2deda`, which draw at random) and `0x23c9e` (locking of the missile
  `0x234a7` : timer `6638`, perception leaving `G_COS_J` read afterwards by the logic).
- Checked : `world.py` (`m.skip`) 1 000 turns, 4 opponents, one frame in 2, 3 or 4 : state of the
  game identical to the turns all drawn ; `aff68.py` with `SKIP=n` : 68030 = Python. On the screen
  (`-DIMAGE_EVERY=n` : one frame every n turns, imposed), cockpit correct ; same end of the game.

## 2026-10-25 : starting state of a campaign mission (Enyo 1)

- Same method as stage B of the TrainSim : state of the head recorded on the original
  (`STAGE=emu/stages/campagne_1_0.pkl check_ia.py -p -s tools-py/wc/scripts/campaign.txt 1` : the head
  is the entry of `0x305c7(1, 0)`, called by `0x40514`), then `start_state.py` : the preparation, the
  launch (`0x3c0bb`), the start of the loop and 400 turns (scripted inputs : 2 000 turns play
  without a branch not modelled) read before writing them 2 328 bytes, of which 204 differ from the loaded
  WC.EXE. Tried family by family (put back to the value of the file, 1 000 turns, 2 seeds) :
  
- **without effect** : leftovers of the root (3F53), 660B, 8A82, leftovers of old objects (AE60..,
    B8FC, B9FB.., BE22, C3B4.., C68C, C6D7..) ;
  
- **leftovers of the previous game** (the scripted flight of the start of the campaign) : view vectors of the
    previous image (9F5A..A52A) and shot delays of the objects 1 to 4 (BB8E + 2 i) : **set to 0**, as for
    the TrainSim ;
  
- **necessary** : the seeds, the constants of the machine (`MACHINE`), the table of the files ;
    the mission (series, number) is an argument of `mission.F_mission`, not a field of the state.
  `start_state.state_falcon(exe, None, seeds)` : the head of a campaign mission.
- **New for the Falcon** (done by the original in functions outside the model) : the scenery
  objects of the series (`0x3eeda` in the campaign : up to 4 planets / suns, table of CAMP.000 block 0,
  loaded by the original in the near heap ; `boundaries.f_3eeda`, `f_3ede9` : same writes as
  the original, except for the image pointers) ; the choice of the navigation point (`0x229d5`,
  `0x228ee`, `0x230d2`) moves into the model (`mission.py`), checked against the original by the stage
  (0 byte of gap).
- **Check** (`tools-py/wc/falcon_control.py STAGE.pkl [TURNS]`) : the original (leftovers at 0,
  boundaries recorded) and the Falcon (boundaries of the Falcon, silent displays) play the same 400
  turns, but the Falcon diverges from the first step of the launch : in the campaign, display
  functions write into the state of the game (instruments `0x24bba` : random damage at each step ;
  locking `0x23aa2` : object 7A6 ; stars `0x8818` : 3C25). The Falcon does them (world.py,
  instruments.i...), the overall check will therefore be done with the world of the Falcon and its displays
  of the campaign. IAT (68030 against the model, simulated displays) does not depend on it.

## 2026-10-26 : mission 1 of the campaign in 68030 (logic, IAT)

- **68030** : `mission.i` : `F_mission` (`0x305c7(a, b)` for any mission of the data, launch
  `F_3c0bb`, start of the loop) ; scenery objects of the series (`f_3eeda`, `f_3ede9`) ; choice of the
  navigation point (`F_229d5`, `F_228ee`, `F_230d2`) ; table of the views of the cockpit according to the class
  (`views_cockpit` : Hornet, PCSHIP.V00, 3 704 bytes ; also for `departure.i`). `ia.i` : wingman
  (order 4 of team 0 : `F_42466`, formation `F_422ac`, turn `F_423f4`, `F_42261`, `F_27f36`),
  order 3 (`F_42ee7`, `F_42ea2`, `F_45d23`, `F_4590e`, `F_282c9`), radio messages of the situation,
  big ships (`F_4334e`). `combat.i` : upkeep `F_6e09` (start of a wave when approaching).
  `loop.i` : keys of the campaign (`F_6347`), images of a big ship (`images_type13`).
- **Data** (`make_mission.py`) : missions identified by (series, number) : the 4 of the TrainSim and
  Enyo 1 ; tables of the views of both cockpits ; scenery objects (CAMP.000, block 0).
- **Map of the state** (`state68.py`) : the records of the navigation points (9156) are only words
  at +0 and +2 (the text follows : swapped as words, it was scrambled in 68030) ; field +0x2B of the
  waves ; table of the views of the Hornet according to the loaded cockpit ; image cache of the classes (D94) ;
  2E08, C686, 9D58, C0, 7680, 6645, right of object -1. **Trap** : the number of navigation
  points is the byte BD18 of the original, in the word BD18 (type of object -1) : in 68030,
  the low byte is at BD19 (`NAV_N`).
- **Check** : IAT, operation 24 (mission from WC.EXE, then 300 turns, 2 seeds) : 602 steps,
  **0 gap** ; flight states of the campaign played by the model (`states_campaign`, 10 snapshots)
  with forced cases of the wingman (modes 8 and 9, count, break, pilots), of order 3 (modes,
  designated ship, counter) and of the big ships : full suite, 35 808 cases and all the
  games, **0 gap** ; TrainSim unchanged (operation 23 ; aff68 : 0 gap).
- **VOL.PRG** (continued, same day) : key 5 at the start (or `-DCAMPAIGN`, variant `VOLAC.PRG`
  with the simulated commands) : mission 1 of the campaign played on the Falcon, launch shown
  step by step like that of the TrainSim (`F_mission_start`, `F_3c0bb_step` x 25, `F_mission_end` ;
  `F_mission`, `F_3c0bb` are made of them) ; Hatari : launch tube, then flight in the cockpit of the
  Hornet, COMP NAVIGATION towards Nav 1, distance decreasing, Tiger's Claw. aff68 (c, 300 turns ; 0,
  200 turns) : 0 gap after the splitting.
- Remaining (before the VOL.PRG line above) : the world of the Falcon and its displays of the campaign
  (cockpit of the Hornet, navigation screen, radio ; the instruments draw at random and write
  into the state of the game : `falcon_control.py`), then VOL.PRG with the mission ; a minimal briefing ;
  the rest of the mission (autopilot, map, navigation points, landing).

## 2026-10-26 : arrival at the navigation points and radio messages (model, 68030, VOL.PRG)

- **Model** (`instruments.py`, `cockpit.py` ; detail : `docs/analysis.md`, "Navigation points and
  radio") : arrival `0x22bb7` (messages "Objective Reached", "Already Visited", "Wait for ...",
  next objective `0x22ab4`, `0x22a5f`), messages of the screens of the cockpit (`0x219d1`, `0x21aa4`,
  `0x21b11` ; the message of the locking `77D`, before outside the model, benefits from it), radio `0x26230`
  (text of `COMMUNIC.DAT`, codes `$C $N $P $R`, text cut in the view `0x235b0`, end `0x26004`,
  clearing `0x2372e`). Against the original : `check_pc.py -n -r` (new forcings : player at the
  point, message waiting), 600 steps of campaign and 600 of TrainSim with firing : **0 gap**.
- **68030** : `cockpit.i` (`msg_*`, `radio_*`), `instruments.i` (`nav_22bb7`, `nav_22ab4`...),
  `departure.i` (`texts_radio` : `COMMUNIC.DAT` in `mission.bin`, 5th part ; texts in the far
  heap). Local variables of the original : area `LOCALS` = `FC00` of the DGROUP, in the map of the
  state (context, frame). `aff68.py` : `NAV=n`, `RADIO=n` (forcings), `NAV_CASE=n` (forced
  arrivals called directly, then the screens) ; clock 84B4 like VOL.PRG. Campaign 1 000 turns
  (with radio, one frame in 2), 2 000 forced arrivals, TrainSim 4 opponents : **0 gap**.
- **Starting state** (`start_state.record_player`) : records of the 8 pilots (file `180C` -> `9912`,
  `98CA`) and of the player (`C240` = `9A42` : default name and callsign of the original, "Blair" /
  "Maverick" ; in the original, the player gives them at the end of the first flight simulator) ; also in the state of the TrainSim (VOL.PRG starts from it for
  the campaign). Without them, `$R` read any rank and the endless copy overwrote the DGROUP.
- **Clock 84B4** (ticks of 60 Hz, interrupt of the original : blinking) : VOL.PRG keeps it
  at turns x 12 / 5 (25 turns/s).
- **Fixes found on the way** : `F_46068` (68030 : high word of d2 not cleared, wrong
  address if the caller left something there ; same pattern fixed further in `mission.i`) ;
  **buffer of the view of VOL.PRG** (`view_idx`) of 81 lines : the view of the Hornet has 105, its
  filling overflowed into the far heap (saves of the cockpit, then radio texts).
- **VOL.PRG** (`VOLAC.PRG`) : radio message forced at turn 100 ("SPIRIT: My honor is to obey." at the
  top of the view), player placed at the point at turn 300 ("Objective Reached", destination Nav 2).
  Just after, the wave of the point starts and stops on the images of the escorts (`0x30afb`,
  NONMOD 124) : next piece of the campaign.
- Remaining : waves of the navigation points (`0x30afb`, `0x307f9`), faces of the radio, scrolling
  of a message too long (`0xd996`), autopilot, map, keys of the radio, landing.

## 2026-10-26 : minimal briefing of the mission (VOL.PRG)

- **Choice** : the lines of `BRIEFING.000` as subtitles on a black screen, without the scenes
  (room, navigation map, animated faces) ; the subtitle is that of the original to the pixel
  (`check_briefing.py` : 24 out of 24 in the bench, codes `$C $T $D` included), the rate is approximated
  (max(duration of the file, 2 ticks of 60 Hz per letter of the phonetics), x 5/6 in VBLs of 50 Hz) ;
  Space : next line, Esc : end of the briefing. Detail : `docs/analysis.md`, "Briefing".
- **Model** `tools-py/wc/briefing.py` ; **68030** `src/briefing.i` (`brief_mission`,
  `brief_subtitle`, `brief_codes` : codes A and W not modelled) ; data : `mission.bin`, 6th part
  (lines and texts of the missions of the campaign, duration computed by `briefing.duration`) ; VOL.PRG :
  `briefing_play` before the mission of the campaign (key 5) ; `VOLBR.PRG` : with `-DAUTOTEST`
  (VOLAC without briefing, its time marks unchanged). `aff68.py` `BRIEFING=1` : 24 lines,
  **0 gap** ; Hatari : title "Mission Briefing, Enyo System, 06:00 hours, 2654.110.", "Maverick,
  you're leading Alpha wing.", end, then the flight.
- **Starting state** : date and time of the campaign (file `17FC` -> `C274`, pointers `9556`,
  `9558`).
- Remaining for the briefing : scenes and faces (images of `BRIEFING.VGA`... to study), navigation map
  ("Briefing Nav Map"), exact rate (animation of the lips).

## 2026-10-26 : scenes of the briefing, first image (stage A)

- **Choice** : each scene of the briefing shown by its first image, fixed (the animations : wall
  screen, heads of the audience, gestures, eyes and mouths, tracking shot, will come next) ; it is
  redrawn when the scene changes, as the dispatcher of the original does. Room and audience (0, 1,
  5), commander in front of the screen (2, 3), close-ups (20-30) : **16 scenes out of 16 identical to
  the original** (`check_scenes.py`, drawn pixels). Navigation map (4) : stage B (the previous image
  stays).
- **Falcon** : buffer of the scene = the screen from line 24 (descriptor 9ED6 : table of the
  lines `TABLE_VGA + 48`) instead of a copied off-screen buffer ; images in `images.bin`
  (BRIEFING.VGA blocks 0, 1, 2, 4, 5 ; TALKING.VGA 0, 1, 9) ; heads of the audience by `su_draw`
  (SUPERTM, scale and angle). `pilots.i` : marks of the lines to convert shifted by the first
  line of the table of a surface of the screen (`s_dy`), otherwise the lines 128-151 stayed without
  conversion to true colour. `aff68.py BRIEFING=1` (scenes and subtitles) : 0 gap ;
  `BRIEFING_PNG=folder` : the screen of the 68030 per line.

## 2026-10-26 : navigation map of the briefing (stage B)

- **Model** `tools-py/wc/navmap.py` (overlay `0x31940` : scale, areas of the waves, symbols of the
  points, names without overlapping, panel) and ellipse of TM.DRV (`pilots.tm_ellipse`) :
  **identical to the original to the pixel** (`check_map.py`). The same code will do the map in flight.
- **68030** : `src/navmap.i`, `pilots.i` (`tm_ellipse`) ; `briefing.i` : `brief_plan` (scene 4,
  redrawn at each line : the chosen point follows `[1659]`), `brief_prepare` (like the original at the
  start of the briefing : mission `0x3601a` and navigation points `0x31c3e`, which the map shows ; the
  preparation of the mission redoes them afterwards). The map is drawn on the screen from line 4
  (the original : off-screen buffer copied at y = 4) ; the final filling of the buffer of the scene by
  the original is not redone (it would clear the map on the screen). `aff68.py BRIEFING=1` : 24
  lines (scenes, map, subtitles), **0 gap** ; Hatari : the three states of the map (Nav 1, no
  point, Tiger's Claw) like the original.
- Remaining for the briefing : animations (wall screen, heads of the audience, gestures, eyes and mouths, tracking shot),
  exact rate (lips), close-ups with zoom or accessory (`[1659]` = 2, 8 ; `1661`).

## 2026-10-26 : animations of the briefing

- **Choice** : the animations of the original step by step : wall screen and heads of the audience (scene 0),
  gestures of the commander (2), tracking shot (3), audience standing up (5), mouths and eyes of the close-ups
  (20-30) ; **identical to the original image by image** (`check_anim.py` : 21 lines, 2 557
  images). A step of the original is a vertical retrace of the VGA (70 Hz) ; the durations of the lines
  are ticks of 60 Hz, converted into steps (x 7 / 6) : the logic stays at a fixed rate.
- **Falcon** : `brief_step` (`briefing.i`) does a step -> image, step without image, or end ; VOL.PRG
  (`briefing_play`) does 7 of them every 5 VBLs (`clock50`, credit of steps ; catching up of 10 VBLs
  at most) and shows the screen after the steps of a VBL if it has changed (the last state ; the gestures of the
  commander accumulate on the screen, each step is therefore executed). Replaces the approximate rate
  (`briefing.duration`, removed). `mission.bin` : lines of 12 bytes (text, phonetics,
  animation) ; `images.bin` : BRIEFING.VGA block 3 (gestures). `aff68.py BRIEFING=1` : 24 lines,
  2 390 images, **0 gap** (same sequence of steps). Hatari (`VOLBR.PRG`) : whole animated briefing in
  ~3 400 VBLs (~7 % more than the 4 381 steps x 5 / 7 of the model : catching up capped during the
  loadings and the expensive steps) ; a capture taken during the conversion of the screen shows two
  images (a single screen, as in flight).

## 2026-10-27 : waves of the navigation points (escorts, order 0)

- **Done** : escorts freed at the start of a wave (`0x30afb`, `f_30afb`), order 0 of the AI (attack :
  `0x427bb`, patrol and attack `0x4264a`, the group scatters `0x4567e`, mode 9 `0x421cd`, also
  for order 4). Model `ia.py`, `boundaries.py` ; 68030 `ia.i`, `mission.i`. Against the original
  (`check_ia.py -s`, path of the campaign with the autopilot : `A` after the take-off) :
  0 gap ; `0x4567e` / `0x421cd` never reached by the original in these paths, to confirm.
  `aff68.py c NAV=50` : 0 gap up to turn 102 (two arrivals and their waves, group that
  scatters) ; `VOLAC.PRG` : goes past "Objective Reached" up to the planned end (Esc, turn 400).
- **On the way** : `_record_ship` (model) copied the weapons of the class by a slice : beyond
  0xFFFF the source was empty and the memory shortened (wave cases of the IAT, masked until now
  by the NONMOD of `0x30afb`) : copy on 16 bits. Class outside the table (>= 0x3A, state68) in
  `0x307f9` / `0x30afb` : not modelled on both sides (NONMOD 143 ; forced cases of the IAT only).
  IAT : 24 operations, 0 gap.
- **Next** : the asteroid field (class 0x16, `0x307f9` : images of file 3, objects 10 to 60 of
  type 9), at turn 103 of `aff68.py c` (NAV=50).

## 2026-10-27 : asteroid fields

- **Done** : areas of the wave (`0x49150`), entry and exit (`0x49196`), objects created and followed
  around the player (`0x490b7` and the overlay `0x48610`), fragments and collisions (`0x2b816`, `0x4868f`,
  type 9), images of class 0x16 (`0x307f9`, `0x30afb`). Model `tools-py/wc/asteroids.py` (also
  `0x487be` / `0x4879a`, before in `mission.py`) ; 68030 `src/asteroids.i` (included by VOL.PRG,
  IAT.PRG, aff68). 68000 map : areas `CDF6`, speed `39A2`.
- **Checked** against the original (`check_ia.py -s`, campaign with the autopilot up to Nav 2) :
  0 gap over 1 500 steps in the field, entry into the area, shots (`-k`) ; `aff68.py c 1000` (NAV=50) :
  326 turns, 0 gap, from the take-off to the destruction of the player (AE = 4). Mines (`0x48f3e`) and `660E`
  (`0x49033`, NONMOD 144) : not met, to confirm.

## 2026-10-27 : autopilot (key A) and starting order 8

- **Done** : the autopilot (`0x210be`, `tools-py/wc/ia.py` ; 68030 `src/autopilot.i`,
  with DISPLAY : VOL.PRG, aff68) : refusal and its message, followers, cinematic of 120 steps in view 12
  (full screen view 4, frame "WING / COMMANDER"), jump, arrival ; starting order 8 (scripted
  ships, `0x3e769`) and 7, 10 (`0x31763`). Detail : `docs/analysis.md`, "Autopilot".
- **Falcon** : the cinematic runs inside a loop turn, like the original ; after
  each image, `hook_image` (VOL.PRG : `image_cine`, flight_game.s) converts and shows the screen and
  waits for its tick (one step every two ticks of 50 Hz), then the loop starts again from now ;
  during the cinematic all the images are drawn (`disp_skip` / `skip` at 0, model and
  68030). Full screen view : buffer of the view of 128 lines (`view_idx`, table FF00), copy by
  `tm_copy` (TM [7A5A], pilots.i / pilots.py). 68000 map : tables 3BEF / 3BFF (geometry of the views
  4 and 5), `2E06`, `9D76`, table of the lines of the view on 128 words.
- **Checked** : against the original, 0 gap (`check_ia.py -a 20`, see the analysis) ; `AUTO=30 aff68.py c
  300` : 300 turns, 0 gap, and the 120 images of the cinematic identical to the model (aff68 now compares
  the screen at each image of a cinematic ; `CINE=folder` : one in ten as PNG). Hatari :
  `VOLAU.PRG` (key A at turn 30). Fix on the way : order 0, stage 11, target lost without a
  new target : the 68030 started manoeuvre 10 instead of finishing the manoeuvre (0x45821).
- **Next** : the cinematics with `[AC]` = 2 (`0x3cb5a`, `0x3d7fc`, `0x3de42`) and their scripted
  ships (`0x3e81e`).

## 2026-10-27 : death of the player (cinematic 0x3b300, up to the black screen)

- **Done** : `0x3b300` and its dependencies (cockpit freed `0x3f459`, images of the escorts `0x30cea` /
  `0x30d29`, views 9 and 4 of `0x2a1bd` / `0x2988d`, fade `0xee9b`) : model `mission.F_3b300`,
  `mission.fade` ; 68030 `src/death.i` (with DISPLAY). VOL.PRG : in the campaign, at the end of the flight with
  AE = 4, the cinematic then the black screen, before the exit message. Detail : `docs/analysis.md`,
  "Death of the player".
- **Falcon** : images shown by `hook_image` (like the autopilot) ; the fade
  (`hook_fade` : `fade_screen`, flight_game.s) does the steps of the original (wait for the vertical
  retrace of the VGA, 70 Hz) at 7 steps every 5 ticks of 50 Hz, the screen converted and shown after those of
  each tick ; it works on `disp_dac` (kept, then given back at the end : `0xcc00`). Full screen view
  of 200 lines : the table of the lines of the view moves from FF00 (128 lines) to **FE70** (200 lines,
  up to FFFF : at FF00, the lines 128 and following wrapped to DS:0 in the model, as on the
  8086, and went out of the DGROUP on the 68030) ; `view_idx` 320 x 200. `images.bin` : PILOTANM.VGA
  block 0 (2.19 MB ; aff68 : script moved to $600000, it covered the end of the images).
- **Checked** : `NAV=50 aff68.py c 1000` (the player dies at turn 325) : the death, 68 images identical
  to the model, the state afterwards, and the 63 steps of the fade of the 68030 compared with `mission.fade` (itself
  identical to the original step by step, bench) : 0 gap. Hatari : `VOLMO.PRG` (AE = 4 forced at turn 200 ;
  `scripts/series.sh VOLMO.PRG 600 24 25`) : cockpit, pilot, chase and explosion, fade, black screen.
  The table of the views of the Hornet freed by `0x3f459` stays in place in the order of the 68030 :
  `state68.convert(views=True)` to compare it after the death.
- **Next** : the ejection (key E), the landing (AE = 1 : `0x3c22e`, debriefing `0x39c55`), the end
  of the mission and the funeral (`0x3a385`).

## 2026-10-27 : ejection (Ctrl E), pod, pilot lost

- **Done** : Ctrl E (`0x64c0`), the ejection `0x3b960`, `0x249ea`, the pilot lost `0x3be82` and their
  dependencies (scripted camera `0x4a3b0` / `0x4a6e5` / `0x4a68d`, views 10, 11, 13 of `0x2a1bd` /
  `0x2988d`, view 7 of the cockpit, centred text `0x3e665`) : model `mission.F_3b960`, `F_249ea`,
  `F_3be82`, `ia.F_4a6e5`... ; 68030 `src/ejection.i` (cinematics), `combat.i` (scripted camera,
  views), `loop.i` (Ctrl E), `departure.i` (view 7). VOL.PRG : in the campaign, AE = 2 -> ejection, then
  `0x249ea`, and AE = 3 -> pilot lost, before the exit message. Detail : `docs/analysis.md`,
  "Ejection".
- **Far calls of the overlays** : their segments are selectors (table of the segments of
  the header FBOV) : `overlays.py WC.EXE calls ADR` resolves them all (before : recorded dynamically).
- **Falcon** : the table of the views of the pod (COCKPIT.VGA block 8, 938 bytes, words) is in
  `mission.bin` (key 0x108, with the tables of the cockpits) and copied into the near heap (`alloc_near`,
  like the malloc `0x4adf` of the original) ; `state68` : tables of the pilot (`2530`, `253A`), script of the
  camera (`2544`), `255A`, `9E9E`, `3BCC`, `6628`, `9D7A` in 68000 order (without this : wrong image
  indices, NONMOD 60). `images.bin` : PILOTANM blocks 1 (pilot) and 2 (pod).
- **Checked** : against the original (`check_ia.py -g -q -e 20`, new option `-e N` : Ctrl E at step
  N) : 0 gap on all the functions of the ejection (pilot rescued). 68030 against the model
  (`EJECT=30 aff68.py c 100` ; `LOST=1` : AE = 3 forced after `0x249ea`) : 221 images (621 with the
  pilot lost), 0 different, identical state. Hatari : `VOLEJ.PRG` (AE = 2 forced at turn 200 ;
  `scripts/series.sh VOLEJ.PRG 600 48 40`) : pilot, abandoned Hornet exploding, pod ("BEACON
  ACTIVE"), chase, fade, "End of the flight : AE = 2".
- **Not checked against the original** : the pilot lost (the carrier must be destroyed) ; a key
  during the cinematic (shortens it : outside the model, like the death).
- **Next** : the landing (AE = 1 : `0x3c22e`, debriefing `0x39c55`), the end of the mission (and what
  follows the rescued pilot), the funeral (`0x3a385`).

## 2026-10-28 : landing (AE = 1)

- **Done** : `0x3c22e` (approach above the deck, hangar), sprites of the scenes (`0x39424`, `0x392a5`),
  `0x30d62`, commands 0, 1, 2, 9-12 of the scripted camera, view 15 : model `mission.F_3c22e`...,
  68030 `src/landing.i`, `combat.i` (commands, view 15), `mission.i`. VOL.PRG : in the campaign, AE = 1
  -> `0x3f459`, `0x3c22e`, before the exit message (the debriefing `0x39c55` : to do).
- **Scale (68030)** : the axis tables of the right angles (`scale_straight.i`, `dr_tx`...) had
  256 entries ; the deck (SCRAMBLE.VGA block 8 : 296 and 320 pixels wide) overflowed from one table into
  the other (piece of the deck on the left of the screen) : 512 entries. `scale68.py` (2 000 cases) : 0 gap.
- **VOL.PRG** : at the start of an end-of-flight cinematic, first image converted entirely
  (`disp_dac_change`) : the shadow of the conversion could differ from the screen shown (strip of the old
  cockpit above the view of the landing, under Hatari ; the DGROUP and the screen of the PC were right).
- **state68** : sprites (`2042`, 5 x 0x16), `9AAE`, `9AE6`, `9AE8`, tables `25C2`, `260A`-`2649` (260A and
  261C overlap : a single range), script `264A`.
- **Checked** : against the original (`check_ia.py -g -q -l 20`, new option `-l N` : player in front of
  the carrier at step N) : 0 gap on the functions of the landing ; 68030 against the model
  (`LANDING=30 aff68.py c 100`) : 185 images, 0 different, identical state. Hatari : `VOLAN.PRG`
  (`scripts/series.sh VOLAN.PRG 600 40 40`) : approach above the deck, hangar, "End of the flight : AE = 1".
- **Next** : the debriefing (`0x39c55` : scene of the hangar, "You got away pretty clean, sir!"), the end
  of the mission, the funeral (`0x3a385`).

## 2026-10-28 : debriefing in the hangar

- **Done** : `0x39c55`, `0x394d3`, `0x6f38`, `0x54aa`, `0x74e5` : model `mission.F_39c55`... ; 68030
  `src/debriefing.i` ; VOL.PRG : after the landing, AE = 0, `662E` = -1, debriefing (`F_landing`).
  `0x3f63c` (end of the mission, before the debriefing in the original) : to do.
- **Falcon** : like the briefing, the buffer of the scene (`9ED6`) is the screen from line 24
  (the original : off-screen buffer copied by `0x54f8` ; `world.py` : `0x542b`, `0x54f8`, `0x5490`) ;
  wait `0x7adb` : `hook_wait` (flight_game.s : `wait_db`, 300 ticks of 60 Hz or a key
  newly pressed : the keys held, or those of the autotest, do not count). `state68` :
  `A98E`, `A82A`, places of the debriefing, images, tables `2330`, `2338`, `237B`, damage (`20B0`).
  `images.bin` : SCRAMBLE.VGA blocks 1, 3, 5, 6, 9.
- **Checked** : against the original : `0x6f38` and the sprites, 0 gap ; `0x394d3`, `0x54aa`, `0x74e5`
  not recorded by `check_ia` (near calls of boundaries) : checked by the images (bench) and
  aff68. 68030 against the model (`LANDING=30 aff68.py c 100`) : 245 images (landing and
  debriefing), 0 different, identical state and final screen. Hatari : `VOLAN.PRG` (`scripts/series.sh
  VOLAN.PRG 1500 16 40`) : hangar, mechanic, subtitle 5 s, like the original (bench).
- **Next** : the end of the mission (`0x3f63c`, what follows the debriefing), the funeral (`0x3a385`).

## 2026-10-28 : end of the mission (release, records, summary)

- **Done** : `0x3f63c` (before the debriefing, like the original : the state of the fighter `0x6f38` is read
  after), `0x40143`, `0x40301` : model `mission.F_3f63c`, `F_40143`, `F_40301`... ; 68030
  `src/mission_end.i` ; VOL.PRG : landing, release, debriefing, records, summary.
- **State of the campaign** : the original loads the table of the series (CAMP.000 block 1) into the near heap
  (`DFCE`, `9A88`) at the start of the game, outside the flight ; here `campaign_state` (`mission.py`, `mission.i`)
  sets it at the start of the mission (`mission.bin`, key 0x200, already in 68000 order), with `C256`
  (series) and `C255` (mission). `state68` : records of the pilots (+0x1E, +0x20, +0x22), `9A88`, `C280`,
  `2FFA`-`2FFE`, `3000`/`3002`, `3006`-`300A`, fields of the table of the series.
- **Checked** : against the original (`check_ia.py -g -q -l 20`) : `0x40143`, `0x40120` (8 calls),
  `0x40301`, `0x4026e`, `0x402af` : 0 gap ; `0x3f63c` not recorded (its calls to `0x70c4` are not
  replayed ; `0x286e6`, `0x487be` checked elsewhere). 68030 against the model (`LANDING=30 aff68.py
  c 100` ; `SERIES_END=n` : last mission of the series, n points) : next mission, series lost
  (series 3), series won (series 2, class 2) : 0 gap.
- **Next** : the scenes after the summary (`0x35cf8`, ceremonies `0x33511`, end cinematics,
  funeral `0x3a385`, return to the bar `0x40c66`).

## 2026-10-28 : debriefing of the commander (conditions of the lines)

- **Done** : promotion (`0x406fa`), `0x35cf8`, conditions of the lines (`0x3455c`), scenes 10 and 11 of the
  debriefing : model `briefing.condition`, `rest`, `debriefing_start` / `_end`, `promotion`,
  `mission.end_before_debrief` / `end_after_debrief` ; 68030 `briefing.i` (`brief_condition`,
  `debrief_start`, `debrief_reply`, `debrief_end`, scenes 10 and 11 in `brief_step`),
  `mission_end.i` (`fm_before_debrief`, `fm_after_debrief`), `flight_game.s` (`replies_loop` shared
  by the briefing and the debriefing, `debriefing_cdr` after the landing).
- **Data** : `mission.bin` : missions of series 1 (Enyo 1 and 2) ; lines of 14 bytes (+ offset of the condition), seventh part
  : the debriefings (`debrief_mission`) ; `images.bin` : BRIEFING.VGA block 6. The previous scene of a
  line is that of the last one played (`br_last_scene` : the conditions skip lines).
- **Checked** : against the original : order of the lines and 13 subtitles out of 13 (`check_briefing.py
  -d`, new option) ; 68030 against the model (`LANDING=30 aff68.py c 100`) : 1 841 images, 0 gap ;
  Hatari (`VOLAN.PRG`, `scripts/series.sh VOLAN.PRG 1900 32 120`) : room, close-ups, subtitles,
  like the original.
- **Next** : ceremonies (`0x33511`), end cinematics of the campaign, funeral (`0x3a385`),
  return to the bar (`0x40c66`).

## 2026-10-28 : funeral (0x3a385)

- **Done** : funeral of the player (after the death : `0x3b300`, `0x3f63c`, `0x3a385(1)`) and of a wingman
  dead during the mission (`9E42`, after the debriefing of the commander, if the campaign goes on :
  `0x3a385(0)`) : model `tools-py/wc/funeral.py` (star field `0x3af36` / `0x3b07b`, image of
  the ceremony `0x3a15e`, course), `briefing.py` (scene 17 `0x3a314` ; scene beyond 0x3b, 255 :
  the previous one goes on ; colour of the speaker kept at `9886`, 0xff : that of the previous one) ; 68030
  `src/funeral.i`, `briefing.i` (`brief_play`, `brief_subtitle`, scene 17 in `brief_step`),
  `flight_game.s` (`funeral` : eulogies by `replies_loop`). `ej_text` takes the buffer (d1) :
  "THE END" in the scene.
- **Order of the end of the mission** : the next series and mission are only set (`0x4082a`) after
  the funeral of the wingman, whose conditions (operation 30 : wingman dead during this mission)
  read those of the mission played : `fm_after_debrief` (rank) and `fm_next` / `mission.end_next`
  (setting) separated.
- **Data** : `mission.bin`, 8th part : the 7 lists of eulogies of BRIEFING.000 block 0 (key (0, i) :
  offsets 8 i and 8 i + 4 of the header ; player : 1 + [239D + 2 series], then 0 ; wingman : 6, then 5) ;
  `images.bin` : BRIEFING.VGA block 9. `state68` : tables `2383`, `24D2`-`2512`, stars `9C86`, `9D06`,
  state of the ceremony (`9A8C`... `9B18`), `23B9`, `7732`, `652`, `9886`.
- **Falcon** : `772C` = 0 (no sound card) : the last loop ends after 160 images, like the original
  without music (with music : at its end, `0x7f2e` : NONMOD 203). The original then goes on to
  the introduction and the credits ; VOL.PRG goes back to the desktop.
- **Checked** : against the original (captures of the bench, scenario of the death) : the subtitles without a proper
  name ("It is always sad...", "He died...", "Fire!"...) identical to the pixel, the others only differ
  by the name of the pilot ; course and images matching. 68030 against the model : `NAV=50 aff68.py c
  1000` (death at turn 325, then funeral of the player : 1 476 images, fade 63 steps) and `LANDING=30
  WINGMAN_DEAD=1 aff68.py c 100` (funeral of Hunter : eulogy 5 to 8 and farewell sound) : 0 gap. Hatari :
  `scripts/series.sh VOLMO.PRG 900 40 50` : death, ceremony, eulogies, salute, volleys, "THE END", fade.
- **Next** : ceremonies (`0x33511`), `0x35e33`, end cinematics of the campaign, return to the bar (`0x40c66`).

## 2026-10-28 : title menu (0x3cb5a, second part)

- **Done** : the menu (buttons of TITLE.VGA block 4, mouse cursor of ARROW.VGA block 0 : image 1
  on a button, choice by click, S, C, Enter, Space ; message of the Secret Missions) : model
  `tools-py/wc/title_menu.py`, 68030 `src/title_menu.i` (first code written in English), interactive
  loop `title_menu` in `flight_game.s` : VOL.PRG starts on the menu (with the display, outside
  AUTOTEST) ; "Start Vega Campaign" -> mission 1 of Enyo (briefing) ; keys 1 to 4 -> the
  TrainSim against opponent n (trial, waiting for the bar) ; Esc : exit.
- **Choice** : without saved game (no saving on the Falcon yet), two buttons ; the Secret
  Missions are not ported : `9A8A` = 0, their message, like the original without the option `z` of
  WINGCMDR.CFG (that of GOG : "v a904 z" -> three buttons, "Continue" even without a saved game). The
  attract demo before the menu (scripted combat, logo, credits) and the calibration of the joystick (key
  J) : not done.
- **Falcon** : cursor drawn on a clean copy of the screen, shown when it moves ; relative mouse
  of `ikbd.i` (one pixel per unit) ; a key counts when pressed (held before : no).
- **Bench** : `BENCH_NO=F1,F2` (files removed from GAMEDAT), `BENCH_CFG="v a904"` (WINGCMDR.CFG
  replaced).
- **Checked** : against the original (bench) : menu with three buttons and cursor, menu with two buttons, message
  of the Secret Missions, menu redrawn : identical to the pixel. 68030 against the model (`MENU=1 aff68.py`) :
  four cases (Start, Continue, Secret Missions installed or not : message ; keys and clicks outside the
  buttons ; fade of 63 steps) : 0 gap (the text of the message, 280 bytes, overflows from the buffer A8A6 into
  A98E... as in the original). Hatari (`scripts/shot.sh VOL.PRG 500`, `keytest.sh VOL.PRG 31 / 57
  / 30`) : menu, campaign, message, without effect.
- **Next** : the new campaign (`0x404c3` : scripted TrainSim, Game Over, name, scores), the bar and the
  barracks.

## 2026-10-28 : score of the TrainSim above the view in all the versions

- **Decision** (owner) : the Performance variant of the score of the TrainSim (2026-10-25,
  `docs/prototype.md` : "Score / Time / 1 UP" on the wall above the view, only the changed ends
  redone ; ~44 -> ~40 ms per drawn turn, estimated) becomes the default of VOL.PRG and of all its
  variants : `SCORE_SCREEN` set by `flight_game.s` ; `-DSCORE_VIEW` : in the view, like the original
  (`VOLBV.PRG`, the reference measure of test V8). Nothing is lost in faithfulness : same text, same
  font, just above the frame. VOLP / VOLAP / VOLBP removed (VOL / VOLA / VOLB are them).
- aff68 and memprof68 assemble the modules without `flight_game.s` : reference rendering (score in the view),
  compared with the model ; `DEFS=SCORE_SCREEN` for the variant.
- **Checked** : Hatari `VOLA.PRG` (score above the cockpit), `VOLAC.PRG` (campaign : unchanged).

## 2026-10-28 : new campaign, start (TrainSim imposed, Game Over) - in progress

- **Done (model)** : `tools-py/wc/trainsim.py` : forced wave of the new campaign (`3004`, called
  by `mission.F_stage_trainsim`), "Victory" (`0x3b5c1`, fireworks `0x3ade0` / `0x3ae00`), "Game
  Over" (`0x3b755`). Analysis of the name entry and of the high score table : `docs/analysis.md`.
- **check_ia** : an open record whose call is finished (stack gone up above its entry ; a
  site, call of the graphics driver, of a previous step) is purged : otherwise, a missed return (overlay
  moved) hid all the following boundaries. `ia.Mem.display` : the message tells the boundary
  expected by the record.
- **Checked** against the original (`check_ia.py -g -q -s nc.txt 400 1 ...`, path : Esc x 3, "Start
  Vega Campaign") : `0x312dd` (forced wave) and `0x3b755` (Game Over, 80 steps) : 0 gap. "Victory" :
  not on this path (the time runs out at stage 3), to check.
- **Done next (model)** : reset of the campaign (`0x37869`, initial table `0x40ba8`, place of the
  score `0x40b68`...), entry of the name and callsign (`name_entry` : `0x411be`, `0x410cf`, editor
  `0x40e8a`), high score screen (`hs_start`, `hs_table`, `hs_scroll_start`, `hs_scroll_step`, `hs_end` :
  `0x412d2`, `0x408e8`, `0x40955`). The original draws the table and the strip "SQUADRON: TRAINSIM" into
  off-screen buffers (`0xdc35`) copied into the text area of the cockpit (`301E`) ; here, drawn
  directly on the screen clipped to that area (same pixels ; descriptors `9E02`, `9DE2` : the screen
  clipped) ; work buffers at `FC80` / `FC90` / `FCA0` (the original : its stack).
- **Checked** against the original : functions of the table (check_ia) : 0 gap ; entry (typing, valid name,
  callsign, Backspace) : area identical to the pixel (bench, captures) ; table : whole screen identical ;
  scrolling of the strip : identical at two moments (steps 32 and 46).
- **Done (68030)** : `src/trainsim.i` (Victory, Game Over, high score table, reset, entry by
  keys : `ts_ne_start` then `ts_ne_key`, high score screen : `ts_hs_*`), `ts_forced_wave` in
  `mission.i` ; VOL.PRG : the flight loop as a subroutine (`fly`) ; "Start Vega Campaign" ->
  `new_campaign` : reset, stages of the TrainSim (launch, flight), "Victory" / "Game Over", end
  of the stages (0x30cea, 0x3f459, 0x3f63c), score placed, name and callsign on the keyboard (characters :
  keyboard tables of the TOS, Keytbl), high score screen (12 s, then the strip every 3 ticks of 60
  Hz, until a key), then the campaign (briefing of Enyo 1, waiting for the bar).
- **C178 = 0x10** at the start of the new campaign : the original has there the value left by the title
  screen (`0x30e9f(0x10)`) ; the forced wave (`0x312dd`, record 660B + C178) then finds no
  wave and the time runs out until the death (bench : wave finished at step 101, death at step 125) ; with 0,
  wave 2 would come and the stage would be won. With 0x10 : identical (aff68 : AE = 4 in 55 turns).
- **Falcon** : after a cinematic, screen converted entirely (`disp_dac_change`) : the view is
  shown there directly in true colour. `images.bin` : TITLE.VGA block 0x11 (fireworks).
  `state68` : fields of the high score table (longs at odd addresses), contexts 9DA0 /
  9DD0, descriptors, sparks, pointers of the names of the pilots 9-14 (3039...), `MIRRORS` : templates
  copied (17C8 -> C240, 180C -> 9912) mapped as their copy.
- **Checked** : 68030 against the model (aff68) : `NEW_CAMPAIGN=1` (reset, place of the score, entry
  key by key with Backspace, Esc, space ; high score screen, 91 steps of the strip) ;
  `FORCED=1` (stage 2 imposed) ; `FORCED=1 TS_END=victory` / `game_over` (80 images each) : 0
  gap. Hatari (`scripts/keyseq.sh VOL.PRG "12:31 30:46 ..." 500 26 100 shots/nc`, new script :
  keys at given moments) : menu, Get Ready, Game Over, entry, scores, briefing. "Victory"
  against the original : still not checked (a stage 3 won).
- **Next** : the bar and the barracks (`0x36a71`, `0x38a1d`) ; the high score screen outside the new campaign
  (message `0x3113` / `0x3157`).

## 2026-10-29 : the bar, the scene and its exits (model)

- **Done (model)** : `tools-py/wc/bar.py` : `start` (0x36a71 up to its loop), `step` (a step of
  the animation, every 9 ticks of 60 Hz : part of the pilots redrawn, Shotglass with the
  stars behind the window, the pilots ; scripts of bytes, idle gestures of Shotglass drawn at
  random), `status` (status line : text of the zone under the mouse, like 0x7038, else " "),
  `click` (door 4, TrainSim 5 ; Shotglass, pilots, scores : later), `finish`. The original draws
  into an off-screen buffer (9ED6, `0xdc35`) and copies pieces of it ; here the scene is the screen
  (same drawings, same clippings). The two pilots of the bar : read from CAMP.000 block 2 (the original
  loads it at `9A86` in the near heap and frees it at once ; the world of the Falcon does not free its heap).
- `pilots.tm_image` : image beyond the block (a star of kind 15 : `[24F2 + 2 x 15]` reads the neighbouring
  table) : nothing, like `image_addr` of the 68030 (the model stopped).
- **Checked** against the original (bench : new campaign then Enter at the high score table ; state of the
  bench given to the model) : six images of the animation identical to the pixel (cursor included) ; hovering
  (TrainSim, door, killboard : status text, cursor) identical.
- **Done (68030)** : `src/bar.i` (`bar_start`, `bar_step`, `bar_status`, `bar_click`, `bar_finish`) ;
  VOL.PRG : `bar_play` (a step every 9 ticks of 60 Hz, mouse : status line and cursor, click,
  Enter, Space ; Esc : exit) after the new campaign ; the door -> the mission (waiting for
  the barracks), the TrainSim -> a flight against the first opponent (waiting for its choice).
  `mission.bin`, 9th part : CAMP.000 block 2 ; `images.bin` : RECROOM.VGA blocks 0, 3-11.
- Model fixed : the end of a script (byte 0xFF) was never seen (signed `m.b`).
- **Checked** : 68030 against the model (`BAR=1 aff68.py`) : start, 40 steps (mouse on each zone, gestures
  drawn at random), clicks, end : 0 gap ; against the original (bench) : 58 steps identical to the pixel ;
  Hatari (`keyseq.sh`) : new campaign then the animated bar.
- **Next** : the barracks and "Mission Hangar" (`0x38a1d`).

## 2026-10-29 : the barracks (0x38a1d)
- Model `tools-py/wc/barracks.py` (new code in English) : `start` (scenery RECROOM.VGA block 0xC,
  slots, status line, state of the animation drawn at random like `0x37d83`), `step` (`0x389f0` :
  lights, drop of the tap, splash, lamp, status line ; clock `[84B4]`), `status`,
  `click` (7 "Mission Hangar", 8 "Return to the Bar", "Exit to DOS" : exit ; slots,
  medals, "Load a game first." : later), `finish`. No saved games on the
  Falcon yet : the 8 slots are empty (like the SAVEGAME.WLD the original makes if it is missing).
- **Checked** against the original (bench : `campaign.txt` up to the door of the bar ; DGROUP of the bench at
  the entry of `0x38a1d` given to the model ; at each `0x389f0` the clock recorded, the screen taken at its
  end) : 748 steps out of 749 identical to the pixel, the mouse going over all the zones (status texts) ;
  the only gap : the cursor at the first step (the Falcon draws its own). Trap of the bench : a hook at
  the address of an overlay also fires when another overlay takes the place (bytes checked).
- **Done (68030)** : `src/barracks.i` (`barracks_start`, `barracks_step`, `barracks_status`,
  `barracks_click`) ; `bar.i` : `zone_at_a0` and `status_text` shared. VOL.PRG : `scene_play`
  (loop shared by the bar and the barracks : table of routines and period ; clock `84B4` taken from
  `clock50` before each step) ; the door of the bar -> the barracks -> "Mission Hangar" : briefing and
  mission ; "Return to the Bar" : the bar ; "Exit to DOS", Esc : exit. `300C` = 1 at the new
  campaign (like `0x404c3`). Cursor : only its lines are saved, put back and converted again (before :
  the whole screen at each step ; the barracks do 30 steps/s). `-DSTART_BARRACKS` : VOL.PRG starts
  in the barracks (test under Hatari). `state68` : zones `1D12`, places `1DE4`, texts `1E04`-`1E5B`,
  `300C`. `images.bin` : RECROOM.VGA block 0xC.
- **Checked** : 68030 against the model (`BARRACKS=1 aff68.py`) : start, 400 steps (clock + 2 ticks per
  step, mouse on each zone), clicks with and without a game : 0 gap ; Hatari (`-DSTART_BARRACKS`) :
  animated scene (drop, splash, lamp), about 25 screen changes per second.
- **Next** : conversations of the bar (`0x34b2e` mode 2), killboard (`0x375d5`), saved
  games (`0x38943`, SAVEGAME.WLD), medals.

## 2026-10-29 : conversations of the bar (0x34b2e mode 2)
- The engine of the lines (briefing.py / briefing.i, already checked on the briefing and the funeral)
  also plays the conversations of the bar ; additions : scene masked on 6 bits, accessory (bit 0x40,
  `1661`), backgrounds 2 and 8 of the close-ups (star field behind the character, `165F`), counter
  `B0` / `B2` of the close-ups (`0x3595f`). Model `bar.talk` (`talk_start`, `talk_end`).
- **Checked** against the original : `check_anim.py -b k` (bench : `campaign.txt` up to the bar, click on
  the character ; the state of the original taken at the call of `0x3af36` by the scene, to compare also its
  set-up) : Shotglass 8 lines out of 8, pilot 1 10 out of 10, pilot 2 7 out of 7 identical image
  by image ; the briefing still 21 out of 21. Traps of the tool : the lines are numbered from the
  start of the list (`[9A6A + 4 k]`), not from the first one seen (the click of the bench shortens the first one) ;
  the copy must be hooked before the click.
- **Done (68030)** : briefing.i (same additions), bar.i (`bar_talk_start`, `bar_talk_end`,
  `bar_3ef82`, `bar_click` returns 0-2), `mission.bin` parts 9-11 (the three lists, format of the
  briefings), `images.bin` : RECROOM.VGA block 1, TALKING.VGA entirely. VOL.PRG : `scene_play` calls
  the routine of the scene for the results 0-2 (`bar_talk` : `replies_loop` with the conditions,
  Space : next line) then goes on. `-DSTART_BAR` : VOL.PRG starts in the bar (series 1, mission
  0), mouse on Shotglass (Hatari : Enter starts the conversation). aff68 : SCRIPT moved to
  0xA00000 (images.bin exceeds 3 MB).
- **Checked** : `BAR=1 aff68.py` : the three conversations step by step (4 824 images), the end and a step
  of the bar : 0 gap ; Hatari : conversation of Shotglass, Space, back to the animated bar. Esc sent by
  `keyseq.sh` did not stop the conversation (Space did) : to try by hand.
- **Next** : killboard (`0x375d5`), saved games (`0x38943`), medals.

## 2026-10-29 : killboard of the bar (0x375d5)
- Model `bar.killboard` / `killboard_end` : sort of the order `1BBC` (persistent, like the original),
  black board (RECROOM.VGA block 2), font 3, ranks, names in capitals, sorties and kills or
  "KIA" ; delay of the double click (`[84C0]`) between two displays. Text context : LOCALS (FC00 ;
  the original : its stack).
- **Checked** against the original (bench : `campaign.txt` up to the bar, click on the board ; state of the bench
  given to the model) : identical to the pixel, and with a wingman marked dead (`C260`) : "KIA" identical.
- **Done (68030)** : `bar_killboard`, `bar_killboard_end` (bar.i) ; VOL.PRG : a click on the board
  shows it until a new key or click, then the bar goes on. `images.bin` : RECROOM.VGA
  blocks 0-12. `state68` : `1BB8`, `1BBC`. `-DSTART_BOARD` (with `-DSTART_BAR`) : mouse on the board.
- **Checked** : `BAR=1 aff68.py` (records drawn at random, a dead wingman, two calls of which the second
  too soon, the end and a step of the bar) : 0 gap ; Hatari : board, Space, back to the bar.
- **Next** : saved games (`0x38943`, SAVEGAME.WLD), medals, return to the bar after the missions.

## 2026-10-29 : the radio (VID-COM, keys C and 1-9)
- Model `tools-py/wc/radio.py` : mode stacks of the screens, `0x24c6d(1, 4)`, menu (recipient,
  message : `0x25aea`, `0x25bdc`, `0x25dc4`, `0x25e36`, `0x25ed8`), effect of the messages (`0x267f7`) ;
  `ia.F_6347` : C and 1-9 ; `instruments.F_24a1f` : mode 4 of the right screen ; in the world of the
  Falcon, `0x24c6d` only acts for (1, 4) (the other modes : without effect, as before). Not done
  (branches not modelled) : damaged radio (`0x222fa`), landing request (`0x26470`),
  return to base for role 9, and the wingman going back afterwards (`0x41ea8`).
- **Checked** against the original : `check_ia.py -q -s campaign.txt -r "step:key,..."` (new
  option -r : keys at step N) : `0x25ed8`, `0x267f7`, `0x6347` without gap at the take-off (4 messages)
  and in combat (autopilot, target). A gap found and fixed : after "Break and attack",
  `6645` stays at 1.
- **Done (68030)** : `src/radio.i` ; loop.i (`F_6347` : C, 1-9, with DISPLAY), instruments.i
  (mode 4 ; turns without a frame : menu redone). `state68` : `8EC8`, `8E4A`, `AD8`-`ADB`, `AE1` (names of the
  aces), `AE9` (texts of the messages). The work descriptors of the bar and of the TrainSim move from
  FC80 / FC90 to FD40 / FD50 : FC80 is in the copy of the text of the cockpit (`LOCALS + 0x74`), which the
  radio answer writes.
- **Checked** : aff68 (`KEYS="t:code,..."`, new variable : keys at turn t) in the campaign, with
  the player at the navigation points : 420 turns, messages 10, 7, 11, 9, 7 : 0 gap ; Hatari
  (`-DSTART_MISSION` : mission 1 without briefing) : menu "VID-COM SYSTEM / To: SPIRIT", choice, answer
  of Spirit in the view. Trap : `keyseq.sh` (hatari-event keydown) sends the next key for 1-9
  (and Esc : nothing) ; recorded in memory (`$3e0`) to see it.
- **Next** : the other keys of the campaign (views F1-F9, map N, S, H, V, B, M, F12) : H, B, V, M, F8 done (below).

## 2026-10-29 : the source code in English
- **Decision** (owner) : the whole project in English : code (identifiers, comments, messages), docs,
  file names, READMEs ; explanations to the owner in French. The binaries stay identical to the bit
  (only the displayed messages change) ; the regression tests pass. Old names -> new :
  `docs/english-names.txt` (applied by the kit's `migrate/rename.py`). Falcon-side file names (PRG,
  DAT, BIN, TXT) keep their names.
- **Caught afterwards** (aff68 `NAV=100 ... c 420`, a gap at turn 167 that the shorter runs did not
  reach ; bisected to the Python renames) : in `asteroids.py`, two names became `SPEED` (`VIT`, the
  speeds of the objects, imported from ia, and `VITESSE`, the player's speed 0x39A2) : the local one
  hid the other and the speeds of the field's objects went to 0x39A2 + 12 s. Now `PLAYER_SPEED`.
  Systematic check (old and new token streams aligned, two old names -> one new name in a file) :
  the other cases are harmless (attributes, locals of different functions) except `memprof68.py`
  (`random = random.Random(7)` in a function : now `rng`). Also : overlay key `"fname"` -> `"file_off"`
  (a file offset), `NonModelise` -> `NotModelled`, IAT script (OUTPUT<n>.BIN, `-DHATARI_STOP`).

## 2026-10-29 : keys H, B, V, M, F8 of the campaign
- `ia.F_6347` (0x6347, jump table at 0x6392) : **H** (0x23, new press) : wingman `662C` present and
  not in formation (`CDE2` != 8) -> `0x267f7(0, 662C, 9)` "Form on my wing." ; **B** (0x30) : wingman in
  formation and an enemy closer than 14 000 (`0x45afa(0, 0x36b0)`) -> message 7 "Break and attack." ;
  **V** (0x2F, without Ctrl) : `ADF` toggled (video images of the faces), "VIDEO IMAGES SUPRESSED" /
  "ENABLED" (0x271 / 0x288, colour 2E1A / 2E1C, 20 turns : `0x23ee1`) ; **M** (0x32, without Ctrl) :
  `ADC` = (ADC + 1) % 5, "MESSAGES SPEED IS NOW %d." (0x61db : sprintf, old message cleared by
  `0x2372e(1)`, copy to 8DF8, duration (min(5, length / 2) + 5) x (ADC + 1)) ; **F8** (0x42) : `C6` = 0,
  `6643` ^= 1, "MISSILE CAMERA ON" / "OFF". In check_ia, 0x23ee1 and 0x61db are display functions
  (recorded, replayed) ; world.py does them (cockpit.F_23ee1, new cockpit.F_61db).
- Quirk : 0x2372e erases the "old message" 70E:710 even if none was ever shown (0:0, the PC's
  vectors) ; the model reads an empty text there (first MB at 0), the 68030 too (`far_addr` : 0:0 ->
  empty string).
- **Checked** : against the original (`check_ia.py -q -s campaign.txt -r "30:h,50:v,70:m,90:f8,..."`,
  and `-a 20 -r "60:b,...,100:h..."` in combat : B then H, 2 messages) : 0 gap ; 68030 against the model
  (`KEYS=... NAV=100 aff68.py c 420`) : 0 difference. `bench.KEYS` : f6-f12.
- **Next** : views F1-F7 / F9 and map N (done, below), Ctrl S (sound, 0x8418 / 0x8427),
  F12 (0x4843d : waits for a key sequence through the BIOS : a cheat ? not done).

## 2026-10-29 : views F1-F7 and F9
- Keys (0x6347 ; F1-F7 without a new press, like the original ; `C6` = 0) : F1 0, F2 2 (left), F3 1
  (right), F4 3 (rear), F5 4 (chase ; again : `C9D` toggled), F6 0xE (tactical), F7 7 (target, if
  `C284` != -1) : `0x2a1bd(v, 0)` ; F9 (new press) : `0x5f6c` (6600 = next ship, types >= 12 among 0-9,
  circular), `0x2a1a4(4, 6600)` (chase on it).
- **Views 1-3** : `0x3ea73(v)` : image 0 of block v of the cockpit's file (kept at 9D66 + 4 v) and the
  geometry v only (no lights, screens or radar : the instruments only draw in view 0) ; camera
  (`0x2988d`) : 1 right = (front, top, right) of the player with the camera's right negated, 2 left =
  the same with its front negated, 3 rear = like the death (9).
- **View 7** (target) : `0x3ea73(4)` (full screen with the frame), axes of the player, speed 0 ; each
  step (`0x29dfb`) : camera 300 to the right of the player, front = normalised (target - camera), moved
  back by 600 along it, re-orthonormalised ; no more target : `0x2a1bd(0, 0)`.
- **View 14** (tactical, `0x2c530`) : full screen 6 (320 x 200) when the free memory (`0x106bd`,
  farcoreleft) is at least 0x101D0, else 4 : the bench gives 6, the Falcon always 6 (world.py : 0x20000) ;
  object 0x3F at the centre of the ships (sum of pos / n, truncated ; alone : 400 right, up and ahead
  of the player), its right and top = `CAC` (255, 255, 255 : initial data, PC order in the 68030
  DGROUP), nose on the player, moved by r / 4 to the right, 150 up, r ahead (r = (radius >> 3) x 9 +
  0x2BC00 ; radius : greatest distance to the centre, at least 0x4B000, the player's beyond 0x1F4000) ;
  the camera there, nose on the centre (on the player when the radius reaches 0x271000).
- **Checked** : against the original (`check_ia.py -q -s campaign.txt [-a 20] -r "N:f2,..."`, views 1-3,
  4, 7, 14 and F9 in flight and in combat) : 0 gap ; display (`check_pc.py -k "N:key,..."`, new option :
  keys at step N) : views 1-3 (0x3ea73, 0x53bb with the window of each view, instruments) : 0 gap ;
  68030 against the model (`KEYS=... NAV=100 aff68.py c 420`) : 0 difference ; Hatari (VOL.PRG
  `-DSTART_MISSION`, keyseq.sh) : F2, F4, F5, F6, F1 in sequence.
- Model : `m.b` is signed (a byte 0xFF reads -1 : tests of "no target" written accordingly) ; world.py :
  `display_l` of the world's functions returns their whole value (0x106bd : a long).
- **Next** : map N (done, below), Ctrl S (sound), views 5, 6 (decoy, missile camera F8 : `6643`),
  8 (chase of a big ship).

## 2026-10-29 : the navigation map in flight (key N)
- **Original** : N (0x64fa, new press) -> `0x24c6d(1, 5)` ; the right screen already in navigation ->
  **`0x32e7f`**, a modal screen (the flight suspended) : state of the input module kept (84EE, 0x1A
  bytes), radio message stopped, buffer of the view freed (0x5363), `3BEE` = -1, frame COCKPIT.VGA
  block 1 on the screen, `0x32c1c` (frame and stars [117C], buffer 9ED6 260 x 156, positions of the ship
  points), `0x32e2e` (the map `0x32a62(0x12D5, 1)` at (0x1E, 0x16) : in flight, "MISSION FLIGHT PATH" /
  "HOME BASE" in the panel (`0x329d3`), the player and his callsign, "Location: %d.%d.%d" (the first three
  PC words of his position), the buffer copied to the screen), the mouse on the selected point (`0x32dcc`).
  Loop (not blocking : the event may be none) : the map redrawn when C684 changed (sound 0x5de), the
  player blinking (2E17 / 2E1F, clock 84B4 / 15), "Standard time HH:MM" (time of the mission 0xcd16 :
  (84B0 + 84B4) ticks of 60 Hz ; the colon blinking, / 60), an event (0xe990) : click or class 10 : end ;
  key : Return, Space : end, N : next point (0x22a5f), other : 0x7ba1 (keypad : the mouse moved by 2,
  keypad 5 : speed 35F) ; Esc : a flag of the keyboard interrupt (cs:[0x23]) ; mouse moved : the
  cursor ; then **each turn** the point under the mouse selected (`0x32d10` : closer than 6, or its name
  `0x32133`). End : Esc -> the selection put back (0x229d5), buffers freed, state of the input module
  put back, `0x2a1a4(0, 0)` (the cockpit).
- Model `navmap.py` : `flight_start`, `flight_draw`, `flight_event`, `flight_finish` (the original's
  loop cut per turn), `F_32a62(.., 1)` completed. **Checked** against the original : `check_pc.py -k
  "60:n"` : the 8 functions of the map as sites (0x32c1c, 0x32e2e, 0x32977, 0x3253b, 0x328d0, 0x32d10,
  0x32dcc, 0x7ba1 ; the original's mouse cursor 0xec9d / 0xec5f : boundaries recorded and replayed,
  the Falcon draws its own) : ~2 500 turns of the loop, 0 gap ; `check_ia.py -r "30:n+n+enter,
  70:n+esc"` (new : "a+b", b 150 ticks after a : the map suspends the flight steps) : 0 gap.
- **68030** : `navmap.i` (`map_fl_start`, `map_fl_draw`, `map_fl_event`, `map_fl_finish`, `map_3253b`,
  `map_329d3`, `map_32d10`, `map_7ba1`, `map_time`) ; `loop.i` : N sets `map_request` (if the right screen
  is in navigation, view 0 ; like the world : `0x24c6d(1, 5)` otherwise without effect), `loop_turn`
  returns at once, `loop_turn_rest` does the step, the rendering and the cockpit after the map (the
  original's order : the map inside 0x6347) ; VOL.PRG `map_play` : a turn per VBL (clock, mouse :
  class 13, left button : 2, key : 3 ; the Atari numeric pad -> PC codes), `scene_show` (the cursor).
  The buffer 9ED6 at VIEW_SEG (like 0xdc35 in world.py). `state68` : 84B0 (long), 35F converted.
- **Checked** : 68030 against the model (`aff68.py` : `MAP=n` turns of the map after N, events at random :
  mouse, keypad, N, another key ; the last : Return, or Esc with `MAP_ESC=1`) : 0 difference (one, two,
  three maps in a game, 40 to 200 turns) ; Hatari (VOL.PRG `-DSTART_MISSION`) : N, N, keypad, Return :
  "Nav 2" on the right screen afterwards.
- Also : `aff68` operations in English (death, lost, fm_before...), `bench.press_button`.
- **Next** : Ctrl S (sound), views 5, 6, 8, F12 ; the map without a point to select (0x32f39) and
  with a damaged screen (0x222fa) : not done.

## 2026-10-29 : the introduction (0x492c0, the conductor)
- **Original** (overlay 1225) : MUSIC.MID block 0x13, TITLE.VGA blocks 6 to 17 (the stage, 9 musicians,
  the conductor, the fireworks) and 3 (the logo's top) ; the scene (0x542b) ; 5 scenes : (1) the stage and
  the 10 musicians at rest, faded in (0xf1e8 : the colours present from that of the screen's corner to
  their values, Bresenham 0xf039) ; (2) the musicians play their letters (tables 39C9 : a pointer per
  musician ; places 39DD : x, y, dx, dy) forwards, then backwards down to a random start (0xae23(13, 0)
  + 9)... ; (3) the conductor's 20 gestures (39B2 ; 'p', 'q' : notes of the music, [8a88]) ; (4) the zoom
  (SUPERTM : (x + dx di, y + dy di), scale 0x100 + 4 di dy ; di += di / 4 + 1) ; (5) the OriginFX logo
  (block 6 images 1-3 around the middle's box, SUPERTM entry 2) coming from afar (di 5000 -> 1000 : the
  top at 120 000 / di, the scale 256 000 / di) ; then the fireworks around it (0x3ade0 / 0x3ae00 of
  "Victory" : one spark per image among 5, then 29 at once) ; fade to 2E16 (0xee9b). Esc : es:[0x23]
  (0x7944 : a key) after each image. **With a sound card (772C = 1, 2), the music's position (7730) sets
  the durations** : scene 2 until 1, scene 3 shown at 2, the logo awaited at 3, the fireworks until 5 ;
  without, counters (31 turns, 10 images...) : a short introduction.
- **Choice (owner)** : the path with the music (music to come : MIDI / MT-32, perhaps the DSP). Until
  a player gives 7730 : the clock of the images, the positions at the ticks measured on the bench (AdLib :
  339, 608, 1051, 1277, 1402 ticks of 60 Hz after the call : 24 s).
- Model `intro.py` ; **checked** against the original (`check_intro.py` : every image of the scene buffer
  at 0x54f8 ; the AdLib path, 7730 given at each image as the bench recorded it : **469 images out of
  469** ; `-n`, without a sound card : 158 out of 158).
- **68030** `src/intro.i` (`F_492c0`) ; `aff68.py INTRO=1` (the model's Falcon : 7730 by its VBLs) :
  **674 images out of 674**, the fade (63 steps), the state : 0 gap. VOL.PRG : `intro_play` before the
  title menu (`-DNO_INTRO` : without) : an image per VBL, the music's clock the real VBLs (hook_clock), a
  key or a click : Esc ; the fade in (`fade_in_start`, death.i) one step per VBL. Hatari : orchestra,
  gestures, zoom, logo, fireworks, fade, menu. `images.bin` : TITLE.VGA blocks 3, 6-17 ; `state68` :
  39C9, 39DD, 9E66-9E9D, 7730, 2E14. SUPERTM's box at FC12 (the original : its stack).
- aff68 : `function(..., count)` now fails when the routine is not over (it stopped silently).
- **Next** : the attract demo before the menu (0x3cb5a, first part : "In the distant future...", the
  scripted combat, the logo zoomed, the credits), then the music.

## 2026-10-29 : the attract demo (0x3cb5a, first part)
- **Original** (overlay 11a5, before the menu ; skipped if Esc is held) : music 0x17, no frame (2E06 = 0),
  the mission's images (0x3f51e(0)), AC = 2 (cinematic : in 0x2c0d0, the ships of type >= 12 follow
  their scripts, **0x3e81e**, instead of a decision), the letters (TITLE.VGA block 1), the demo's images
  (list 27BF within the memory budget) ; then again until a key : pilot records 0x20-0x2D free again,
  wave **0x10** (fighters of order 8 : scripts at their "pilot" field, 6672-687B : 0 wait n, 1 turn by three
  angles with a set point, 2 explode, 3 fire, 4 afterburner), TITLE.VGA block 0 (WING COMMANDER), the
  camera scripted (**664C** : position, speed, rotation, view 15 full screen, a rotation speed : commands
  4-8, a wait) ; 25 steps with "In the distant future..." (0x3e665), 110 steps of the fight, 100 steps
  with the logo zoomed (**0x3ca60** : SUPERTM, scale 0x1000 / n, n from 200 to 16 by 4) ; the camera
  forwards (150), wave **0x11** (an asteroid field), 660E = 1 (**0x49033** : the player at the camera, the
  field's centre follows it), 12 credits (70 steps with the text, 40 without ; a key during the 40 : the
  next text still played) ; with a sound card, steps until the music's end (0x7f2e). The waves 0x10,
  0x11, the pilot records 0x20-0x2D and the scripts : initial data of WC.EXE (a mission's data do not
  reach them).
- Model `attract.py` (start, cycle, finish ; `ia.F_3e81e`, `asteroids.F_49033`, commands 4-8, 0xF, 0x10
  of the scripted camera ; `ia.F_6ca0` returns 1 when a frame is rendered). **Checked** against the
  original : `check_ia.py -q -s tools-py/wc/scripts/demo.txt N` (the demo plays after the introduction ;
  every modelled function of the flight compared at each call) : 0 gap.
- **68030** `src/attract.i` (`at_demo`) ; combat.i : `F_3e81e`, the camera's commands ; asteroids.i :
  `F_49033`. `aff68.py DEMO=n` (a key at the n-th check) : **3 500 images out of 3 500** (two cycles), the
  state : 0 gap. VOL.PRG : `demo_play` after the introduction (a step every two ticks of 50 Hz ; a key or a
  click : the menu). Hatari : fight, text, logo, credits, asteroids ; a key : the menu. `state68` : the
  camera's and ships' scripts (664C-687B), the texts' pointers (2666, 277F), the list 27BF, pilot records up
  to 0x2D ; `images.bin` : TITLE.VGA block 0 ; `mission.bin` : sizes of the list 27BF's blocks.
- Without a sound card on the Falcon (772C = 0) : no wait for the music's end between two cycles.
- **Next** : the music (MIDI / MT-32, perhaps the DSP) : the intro's position 7730, the demo's end of music.

## 2026-10-29 : the music and the sound effects on a Roland MT-32 (model)
- **Original** : one sound system for every card (WC.EXE, segment 0x9c5, file `0xae50`-`0xcb00`), a
  driver per card (`STRAX.DRV` : block 0 Roland MT-32 / MPU-401, 1 AdLib, 2 PC speaker ; `WINGCMDR.CFG` :
  `r` / `a` / `p` -> `772C` = 1 / 2 / 3 ; timbres `WINGLDR.TIM`, same blocks). **Music** : `MUSIC.MID`, 41
  standard MIDI files (format 1, 480 ticks per quarter note, Roland programs) with Origin's events `FE type
  length data` : 0 loop back (no piece queued), 1 end (a piece queued), 2 jump (a piece queued), **3 the
  position 7730**, 4 / 5 branch on the game's choice `7732` (differs / equals) ; read by the 60 Hz
  interrupt `0xc129` (fade `773C`/`773E`, events due while the time `7963` < 1 tick, the time of a MIDI tick
  `795F` from the tempo, in 1/65536 of a 60 Hz tick ; the next piece `7744` at the end). **Sound effects**
  (`0xb343` : the "sound driver" of the flight) : 32 slots (`774C`, 14 bytes) playing envelopes (records of
  8 bytes : program, note, velocity, time, glide) as MIDI notes on channels 2-9, taken from the music by
  priority (lists `7938`, owner `7952`) and given back (program, volume, pan). On the MT-32 : the music and the
  sound effects are MIDI ; the start sends 76 sysex (the display, 37 timbres and patches : 10 179 bytes,
  240 ms after each : 18 s). The Roland driver : messages without running status, MPU command D0h first.
- **Choice** : the faithful path is the MT-32 one (MIDI port of the Falcon : the original's bytes, at
  the original's ticks) ; the DSP later (a synthesis of the same MIDI stream).
- Model `tools-py/wc/music.py` (every function of the segment that the game calls, the driver's
  messages, the start's sysex : `start_messages`). **Checked** : `check_music.py` (the bench with an
  MPU-401 : 330h / 331h, `bench.mpu` ; each call of the game into the segment, the introduction's notes
  sent to the driver itself, each 60 Hz interrupt replayed on the model : MIDI bytes and state 772C-7A04,
  D400-D57F compared ; the interrupt held while the sound's code runs, as on the Falcon) : introduction and
  demo 9 000 ticks (9 139 events, 376 sound effects, 22 566 bytes), campaign to tick 20 000 (menus, bar,
  barracks, briefing, take-off, flight : 19 815 events), TrainSim : **0 gap** ; the start's sysex : the
  10 179 bytes identical. Not reached yet : `0xb4ce` (controller of a sound effect), `0xc9cf` (Ctrl S).
- **68030** `src/music.i` (`mu_*` : the same functions, state in DGROUP in 68000 order, pointers :
  addresses ; the MIDI bytes into a ring, `mu_buf`). `check_music.py -6` : also executed in Unicorn
  (`music68.py` : the PC's memory mirrored, a5 = its DGROUP, the sound's fields converted) and compared with
  the original at each event : the three runs above, **0 gap**. Trap : Origin's jumps (`FE 0 / 2 / 4 / 5`)
  are in 16-bit arithmetic on the offset (`FE 02 02 44 FF` : minus 0xFF44 = forwards 0xBC).
- **Next** : the Falcon's side (MIDI ACIA by interrupt, 60 Hz timer, the start's sysex), the game's side
  (`0x7eeb` / `0x7cc4` : the pieces in two buffers, `0x3f764`, `0x7f11`, `0x7f2e`, `0x8247`, `0x84b2`...).

## 2026-10-29 : the MT-32 on the Falcon (VOL.PRG)
- **Falcon** `src/sound.i` (VOL.PRG, `-DMT32` : the interactive program ; `-DNO_MUSIC` : without) : the
  sound's state set as the original's after its start (772C = 1, 772E = 1, 7736 = 1, volume 0x100, then
  0xc985(200) like the game) ; the MT-32's start : the 76 messages of `music.bin` (`make_music.py` :
  `music.start_messages`), 240 ms after each like the original (Space or Esc held : 40 ms) : 18 s ; the
  MIDI bytes : the ring of music.i, sent by the MIDI ACIA's transmitter interrupt (ikbd.i : `midi_tx`, the
  shared vector $118 ; on while bytes wait, `mu_kick`) ; the 60 Hz interrupt : Timer A (prescaler 200,
  205 : 59.94 Hz) ; the game's calls : `call_snd` (ia.i ; macros `SND`, `SFX` ; the 60 Hz interrupt
  masked during each ; 0x7f4f waits with it on). All the pieces in memory (the original's two buffers :
  0x3f764 / 0x3f7b4 do nothing) ; `0x7eeb` like `0x7d96` (nothing if a piece is queued or the same one
  plays).
- **Wired** : the introduction (0xc8aa, the conductor's notes : channel 10, note 0x25 ; 7730 is the
  music's when 772C = 1, the clock of the images else), the fireworks' sounds (0x8465 / 0x8494, TrainSim
  too), the demo (0x7eeb 0x17, its end : 0xc942 then 0x7f2e), the Game Over (0x16), the TrainSim (0x15), the
  victories in flight (0x7fff : the piece by the victory, 6 to 0xB), the bar (0x1E), the barracks (0x23),
  the commander's debriefing (0x21 / 0x22), the mission's debriefing (0x1D, the mechanic's sounds, 0x7f4f),
  the death (0x20), the ejection (0x1F, its end), the landing (0x1C), the funeral (0x20, its end : no more
  NONMOD 203). Not yet : the launch (0x3c0bb : its piece from 0x80db -> 0x463c0, not modelled), the
  flight's director (0x8247 : the music by the situation, the engines' sounds), the other sound effects
  (`disp_sound`, `call_sound` : 0x84b2's pan), Ctrl S.
- **Checked** : Hatari, VOLMU.PRG (the bytes sent logged) : the 10 179 bytes of the start then the
  introduction's music identical to the original's (bench) up to the fireworks ; only the conductor's notes
  (they follow the images) and the sparks' pan (random) placed otherwise. Without a player (aff68, IAT :
  hook_snd = 0) the logic is unchanged : the regression suite.
- Trap : the `handle` macro gives the block + 1 (an image's handle : never 0) ; `snd_c8aa` takes 1 off.
- To listen under Hatari : an MT-32 emulator (Munt) and Hatari's MIDI (`--midi on`, PortMidi : the output
  port chosen in hatari.cfg, `sMidiOutPortName`).

## 2026-10-29 : the flight's sound (the director, the sound effects)
- **Original** : each flight step ends with **0x8247** (the sound's director, outside the model until
  now) : the music (**0x814d** : TrainSim 0x14 ; in combat (658), every 16 steps or when the piece is over :
  3 aimed at by a ship of type 11 (0x45589), 1 an enemy behind the player (0x4549b), 2 the player behind
  his target (0x4555b), else by the damage (0x6f38 : 4 / 5 / 0) ; the combat over (0x45299(1)) : 658 = 0 ;
  without combat : **0x80db** (by the order AE4C : 0x12, 0x11, 0x10, 0xF ; the point reached : 0xC, 0xD /
  0xE if its objective is done, **0x463c0**), the combat starts (0x45299(2)) ; always 0x7eeb mode 1 :
  after the current piece) ; ships of type 9 : sound 6 ; one fighter at a time passing by the camera :
  sound 2 (its record 0x526 changed). The sound effects : **0x84b2** (record 0x516 + 8 n, volume by the
  distance, pan 0x40 - rel.B192 / 4, id s, guns 0x40 + a bit) and 0x8465 (record, flags, volume, pan, id,
  priority : 36 call sites) ; releases 0x8494 (the afterburner's at its end, the shields' alarm in another
  view, the landing's, the sparks').
- Model (`ia.py` : `F_8247`, `F_814d`, `F_80db`, `F_463c0`, `F_4555b`, `snd`, `F_84b2`'s pan ; the
  launch's piece ; the victories' pieces 6 to 0xB). **Checked** : check_ia now compares the arguments of
  each sound effect (the bench records them at 0xb343 : `ia.Handle.args`) and of 0x7eeb / 0x8494 (the
  displays' arguments) ; 7A01 (the piece over, written by the original's interrupt) replayed at each
  0x814d (`m.music_over`). TrainSim 300 steps, campaign 600 steps : 0 gap (the two old "not modelled" of
  the TrainSim gone).
- **68030** : `combat.i` (`F_8247`, `F_814d`, `F_80db`, `F_463c0`, `F_4555b`, `F_84b2`'s pan), the 0x8465
  sites (macro `SFX`, `SNDREL` for 0x8494) in loop.i, cockpit.i, instruments.i, radio.i, navmap.i,
  mission.i (the launch and its piece), death.i, ejection.i, landing.i (0xb4ce : the pan follows the
  camera), funeral.i, barracks.i ; `call_snd` moved to flight.i. **Checked** : aff68 compares the sound's
  calls of the 68030 with the model's (`world.snd_log`) ; `SOUND=1` : 772C = 1 on both sides (the sound
  paths) : TrainSim 200 turns 235 calls, campaign 300 turns 333 calls, 0 gap. Hatari : a TrainSim flight
  with the MT-32.

## 2026-10-29 : Ctrl S, Ctrl M
- **Original** (0x6347, campaign) : **Ctrl S** (0x1F) : the sound effects off / on : 0x8418 / 0x8427 by
  654 (both : 0x83f6, those playing stopped and the flight's handles cleared ; 654 = 0 / 1) ; **Ctrl M**
  (0x32, any flight) : the music off (0x8436 : 0x7f11 stopped, 652 = 0, 0xc9cf(0) : the music's channels
  silent, the sequencer goes on) / on (0x844f : 652 = 1, 0xc9cf(1) : programs, volumes, pans sent again).
  L (0x26 : 6641 toggled, sound 0x5de) and Ctrl V (0x62cf) : not done yet.
- Model `ia.F_6347` ; **checked** : `check_ia -r "80:ctrl-s,120:ctrl-m"` (new : "ctrl-x" presses x with
  Ctrl held) : 0 gap (a deliberate error is found : the keys do reach the paths). 68030 `loop.i` ; aff68
  `KEYS="t:c1f"` (Ctrl) : 0 gap, with and without SOUND=1.

## 2026-10-29 : the screen of the machine, the MT-32's start
- VOL.PRG (interactive : `PRE_VIDEO`, falcon.i : `pre_video` before any video change) : the screen of the
  machine of the kit's projects (`src/hardware.i`, from tempest-falcon / beast-falcon : TOS text ; machine,
  processor, TOS, monitor, memories, DSP, the sound ; refused : not a Falcon030 or a TT030, a monochrome
  monitor), then on it the MT-32's start (`snd_mt32` : "PREPARING THE ROLAND MT-32", n / 76 ; Midiws ;
  Esc : skipped, without an MT-32). The wait after each message : 40 ms (the MT-32 needs ~40 ms after a long
  sysex ; the original's 240 ms made 18 s of a white screen, the owner thought it had hung) : ~6 s, mostly
  the sending itself (10 179 bytes at 31 250 bauds : 3.3 s). The text stays until the game's first image
  (< 1 s). To confirm on a real MT-32 (test E3).
- Space / Esc during the introduction and the demo : checked in Hatari in real time (each scene, the
  fireworks, the demo's text) : they leave it.

## 2026-10-29 : the sound's cost ; the rate against the original's
- `VOLBS.PRG` (`-DBENCH -DSOUND_BENCH` : VOLB with the MT-32's player, 772C = 1) : 300 turns, Hatari :
  **turn 22.98 -> 24.25 ms (+1.27 ms, +5.5 %)**, turn without a frame 7.75 -> 8.78 ms. The parts (each removed
  in turn : the director 0x8247 ~1.1 ms, of which the music's choice and the fly-bys ; Timer A's sequencer ~0.4
  ms) are blurred by the 68030's instruction cache (Hatari : a code moved changes the times). The director
  is the original's own work at each step.
- The original's rate in the first mission (the bench : GOG's DOSBox, instruction by instruction, no input)
  : **~21.5 steps/s** (19-22), against 25 fixed on the Falcon (decision of 2026-10-21) : the action ~16 %
  faster. The player's state at the start of mission 1 (Hornet, shields 40 / 40, armour 45 / 40 / 30 / 30) :
  identical to the original's.
- **Decision (owner, 2026-10-29)** : the flight stays at 25 steps/s (not the original's ~21.4).
- **2026-10-30** : after the player's funeral, the original goes back to the introduction with its DGROUP as
  the flight left it ; `VOL.PRG` goes back to it from the starting state (`state_start` : like a new launch,
  the MT-32 player removed and installed again), the path checked from the start. Landing and ejection : still the
  exit (the campaign's next mission : not yet).
- **2026-10-30** : after a landing, the campaign goes on (`VOL.PRG`) : debriefing, wingman's funeral, date
  (`0x40473`), TrainSim of the other pilots (`0x40c66`), the bar, the barracks, the next mission (series and mission
  of the state : `campaign_pos`). The scenes not done yet stop the game with a message (`NONMOD` 203 end of the
  campaign, 204 `0x35e33`, 205 medal, 206 cinematic of the end of a series) ; a mission missing from `mission.bin`
  : 128. Enyo 2 : playable since 2026-10-30 (order 6 of the transport, see analysis.md) ; Enyo 3 and after :
  not in `mission.bin` (128). Ejection with the pilot rescued : still the exit.
- **2026-10-31 : bring your own GOG copy, steps E1 and E3 of docs/diffusion.md done** (owner : the 68030 converter
  directly, no Python converter). `VOL.PRG` reads `WCDATA\*.DAT` (no incbin of the original's data left :
  4.5 MB -> 168 KB) ; at the first start (no `WCDATA\STATE.DAT`) the 68030 converts the player's `WC.EXE` and
  `GAMEDAT\` (convert.i : the DGROUP and its 68000 order, the containers and the LZW of Origin, the missions,
  the replies, the images prepared for scale.i, the music and the MT-32's start), each piece identical to the
  bit to the Python tools (`scripts/conv_test.sh`), ~10 s in Hatari. Still to do : E2 (audit), E4 (recognition
  of the copy : CRC), E5 (README for the testers, licence), `GEOMTAB.DAT` (DSP variants only).
- **2026-10-31 : steps E2, E4, E5 : the test version for external testers.** Audit
  (`tools-py/audit_release.py`, `make audit`) : every 32-byte window of `orig/gog` (files and decompressed LZW
  blocks, 9.6 M windows, windows of fewer than 8 distinct bytes skipped) searched in the git objects and the
  archive ; `VOL.PRG` clean ; 7 quotes of the game's texts (>= 32 characters) in `docs/analysis.md` and two
  comments shortened. **The history still holds such quotes** (older blobs of `docs/analyse.md`, `analysis.md` :
  menu, mechanic and opening texts) : before publishing the repository itself, rewrite or squash the history
  (owner's decision) ; the release archive only needs `--head`. Recognition : `cv_check` (convert.i) reads
  each file the converter opens (`make_convtab.READS`, 36 files : from a Hatari `--trace gemdos` of CONVT) and
  compares size and CRC32 (`cv_manifest` in convtab.i : fingerprints only) ; a missing or different file is
  named ("GAMEDAT\GAME.PAL is not the one of the GOG version") ; ~4 s in Hatari. Release :
  `scripts/release.sh VERSION` -> `build/release/wingcommander-falcon-VERSION.zip` (WINGCOM.PRG = VOL.PRG,
  README.TXT, LICENSE.TXT ; MIT like Tempest) ; `readme.txt` rewritten for the testers (what the player brings,
  installation, what works, controls, trademark notice).
- **2026-10-31 : the rate of the original, variable (owner ; replaces the 25 fixed steps/s of 2026-10-21 and
  2026-10-29).** Real Falcon : the enemies faster and firing faster than in the original, the player dead
  at once. Measured in the bench (`check_ia.py` with `RATE=1`, WC.EXE at 4 000 000 instructions / s like GOG's
  DOSBox) : Enyo 1 20-23 steps/s in a quiet flight, **10-12 in the fight** (from its 57th second), TrainSim 14-18 ;
  the Falcon kept 25 : 2 to 2.5 times too fast in a fight. The original has no clock : a step costs what
  its frame costs. `tools-py/wc/rate_fit.py` : for each step of 6 runs (Enyo 1, Enyo 2, the 4 opponents of the
  TrainSim : 6 800 steps), its instructions and the load of its frame read in the DGROUP ; linear fit, kept :
  **cost = -13 262 + 5 372 x scaled images drawn + 1 562 x images of types 2 / 4 + 7 626 x active objects**
  (list 0x42E8, types BD1A : the same state on the Falcon), at least 106 000 ; 7.3 % of error per step, the
  rate per second of game followed (Enyo 1 : 21-22, then 19 17 15 14 13 12 12 10 10... like the original).
  Written into `src/rate.i`. `fly` (flight_game.s) : credit of 80 000 per tick of 50 Hz, a turn while it is not
  negative, `turn_cost` taken off ; 84B4 (ticks of 60 Hz) from the real time of the flights (`fly_ticks`), no
  longer from the turns. `VOLRT.PRG` (Hatari, Enyo 1 without input) : 22.0 steps/s, then 11.1-14.1 in the
  fight, as in the bench. The AUTOTEST variants keep 25 fixed steps/s (`FIXED_RATE` : their references ; VOLAC
  identical to the pixel). Still at a step every two ticks : the cinematics, the launch outside `fly`, the
  attract demo.
- **2026-10-31 : the missing parts seen on the real Falcon against the original** (owner : all of them, one test
  on the machine at the end). Red flash : the display `[7A46]` (a DAC register) was without effect ; the logic
  now passes its arguments (`disp_arg`, `disp_col` in ia.i : the dispatcher of the displays keeps no
  register) and `disp_7a46` (cockpit.i) changes the palette only if the colour does. Music of the briefing :
  0x18 at its start, 0x19 queued after scene 0, 0x1A at scene 5 (briefing.i ; the first try, 0x19 and 0x1A
  alone, played nothing on the real Falcon : fixed the same day). Take-off (`scramble.i`, analysis.md "Take-off") : 0x3906a
  and 0x397f8 between the briefing and the launch, SCRAMBLE.VGA blocks 0 and 2 added to IMAGES.DAT (4.44 MB ;
  the 68030 converter identical to the bit) ; its images at the original's rate (`cine_pace60` = 5 ticks of
  60 Hz, measured). A file of WCDATA missing or of another size (a new version) : the installation again,
  from the copy (datafiles.i), no longer an error.
- **2026-10-31 : branch 50 and a freeze in a fight** (real Falcon). Branch 50 (`0x2d349`, the damage, the "direct
  destruction" once in 100 when the shooter is the player or the wingman) : the original returns an
  uninitialised local (`[bp-0xa]`) and calls `0x2d2b8` (victory : radio) if it is 1 ; measured in the bench
  (each pass recorded, the case forced) : 12, 18, -4222 by the path of the call, never 1 ; the callers ignore
  the value : no effect (combat.i, ia.py). The freeze (frozen screen, music on, no message) is not reproduced
  (Hatari with the music, aff68 with random inputs) : `VOLDG.PRG` (`-DDIAG` : the traps of diag.i) in the kit
  to catch it. The model now writes the DAC of `[7A46]` too (world.py : aff68 0 difference).
- **2026-10-31 : the exceptions trapped in the game.** The freeze in a fight (frozen image, the music going on,
  the keyboard dead : the TOS ends the program after an exception, its bombs on its own screen, our Timer A
  and keyboard interrupts still installed) : `VOL.PRG` sets vectors 2-8 for its whole life (`ex_set`,
  `ex_trap`, flight_game.s ; the DIAG variants keep diag.i's) : the stack of main again, the MFP's in-service
  bits cleared, the normal exit of the game (sound, DSP, palette, keyboard, video) and the message "Exception n,
  PC +x (position in a -L listing), address a" (a key). `VOLEX.PRG` (`-DTEST_EXCEPTION=100`) : checked.
- **2026-10-31 : three branches of the player's keys ported** (owner : the ones a tester meets at once) : P (103,
  the pause : the original's box, to the pixel ; the key that ends it is awaited released, else P still held
  pauses again), Return with a weapon of type 0x21 (104, `0x303cf`), the camera on the missile (108, F8 then Return :
  view 6). The hash of the displays (cockpit.i) : 128 entries (64 : a collision with `$62AF`). Next : measure in the
  bench which of the other branches not modelled the original takes in fights (`docs/analysis.md`).
- **2026-10-31 : the measure of the branches not modelled** (owner). The original in the bench, every modelled
  function compared (check_ia) : the TrainSim against the 4 opponents (random commands, 2 seeds ; aim and fire),
  Enyo 1 (2 seeds) and Enyo 2, 1 500 to 3 000 steps each (~30 000 steps) : **no branch not modelled of the game
  reached** (only the debugging keys of the option `Origin`, and records of the bench out of step). The 31
  branches left are for situations Enyo 1 and 2 do not have. Three gaps found : `0x222c0` takes its system as a
  signed byte (Alt held : -256 -> 0 ; model and 68030 read a word : fixed) ; `0x6347` in the campaign : the
  bench read Shift at 0x6347's entry, the original at 0x5725, a release delivered in between (check_ia : read
  again at 0x5725 ; 0 gap) ; `0x305c7` after a TrainSim then a campaign from the menu : the original's "after"
  taken late (clock 84B4 moved, C2 = 1 of 0x3ea73 : the launch) : the bench's return hook, not the game.
- **2026-10-31 : the right screen on the target in a fight** (real Falcon : the original shows the target, the
  port stayed on the navigation). `0x24c6d(i, mode)` was a display without effect on the Falcon except (1, 4) :
  it is now general (radio.i `F_24c6d`, model `radio.F_24c6d`) : the fire with a target (`0x59ea`), W, T, N, A. With
  it the damaged screens (system 3) became reachable : `0x222fa` and mode 0 ported, the noise drawn by our own
  generator (the original reads the PC's BIOS ROM). The left damage screen (D, mode 2) and the "same mode" of G and T
  : not done (nothing, as before). aff68 c (scenario T W N A ; 2 x 2 000 random turns) : 0 difference ; check_pc
  (campaign, T W N) : the screens' drawing 0 gap. The pilot's hands : a joystick feature of the original (analysis.md) :
  to do, its cost measured first (owner : maybe CT60 only).
- **2026-10-31 : the pilot's hands** (owner : seen in the original ; maybe CT60 only if they cost). A feature of the
  original with EMS (analysis.md) ; the Falcon has the memory : always shown (`hands_load`), redrawn when the
  stick's position changes ; `-DNO_HANDS` : without. Cost measured (Hatari, 300 turns of VOLB with moves of the
  stick) : +0.8 ms per turn, +0.1 ms of conversion (~4 %) : kept on every machine for now, the owner to decide
  after the real Falcon (VOLB / VOLBNH in the kit).
- **2026-10-31 : the performance on the 030 (owner : too slow to be playable)** : measure first. `VOLMF.PRG` /
  `VOLMF8.PRG` (`-DBENCH_FIGHT=28`, `BENCH_FROM` 350 : VOLB's measure in a fight of Enyo 1, VOLAC's commands), true
  colour / 8 bits. Hatari (from turn 1858, 28 active objects) : turn with a frame 23.7 ms, conversion 1.0 (8 bits :
  7.1), without a frame 13.5 (the TrainSim : 8) : the logic of the fight dominates. Hatari's profile of the fight
  (`OPTS=-DCAMPAIGN=1 scripts/profile_flight.sh 4400 5000`, share of the active time) : flight_length_r ~9.5 %,
  su_copy (the view to the screen) ~9 %, F_28d7b ~5 %, tx_chr (texts of the instruments, each frame) ~4.5 %, v_frame_r
  ~4 %, disp_convert ~4 %, surface and mark_zone ~3.5 % each. The real 030 (~1.85 x Hatari, bus stealing of the
  Videl in true colour) : V23 in the kit, then the plan.  Falcon (kit 17:10) : VOLMF drew no frame in its measure (disp_skip left set by a turn of catching up ; fixed),
  but it gives the logic of a fight on the 030 : 32-33.6 ms true colour, 25.7-27.4 ms in 8 bits (~2.5 x Hatari ; the
  8-bit screen : -20 %, the Videl's bus stealing). TrainSim (VOLB) : the conversion to true colour 17 ms per frame
  (Hatari 1), 24BBA 11.5, 53BB 8.1 : a drawn turn 58 ms.  Kit 17:35 : still no enemy in the measure (owner ; Hatari's captures : "28 active objects" were asteroids and
  the like ; VOLRT's "fight" of the rate fit too : the asteroid field). True colour 58 ms + 2.8 of conversion per
  drawn turn, 8 bits 46 + 13.8 : ~60 ms both ways. VOLMF now : the autopilot (A every 150 turns, no other input)
  takes the player to the enemies of Enyo 1 (5 ships from turn ~150, "Enemy Near", the player dead at turn 451
  without input) ; the measure from turn 160 and 5 ships (type 12), 120 + 120 turns. Hatari : 35.8 ms per drawn
  turn (24 in the void), 15.5 without a frame. `VOLFT.PRG` (`-DFIGHT_TRACE`) : turns and ships at $3f0.  Optimisation, first look (Hatari, the fight of VOLMF) : the profile is flat. 0x24bba (instruments, 9.5 ms ;
  `VOLMFS.PRG`, `-DPROF_SUB` : its parts S0-S15 by `SUBP`) : radar 2.9 (p_spherical of each object : the
  original's hypot / fdiv / acos), the left and right screens 2.8, gauges 21f2b 1.3, speeds 1.2, gauges 21e3e
  0.9, the hands 0. Logic : flight_length_r 7 % (m_long : ~140 calls per turn, almost one instruction cache
  miss per instruction), F_28d7b 3.7 %, v_frame_r 3.1 %, then many routines of 1 %. The 8-bit conversion is
  already by changed blocks of 32 pixels with a merge c2p (~5.5 instructions per pixel) : the cost is the number
  of blocks (moving stars and ships). `AP_REPEAT` (autopilot every 150 turns, no other input) : VOLMF's path,
  also for `scripts/profile_flight.sh` (`OPTS="-DCAMPAIGN=1 -DAUTOPILOT=1 -DAP_REPEAT=1"`, VBL 1050-1600).
- **2026-10-31 : the instruments (0x24bba)** : already cached for the most part (gauges : `jg_image`, compiled
  glyphs of the texts). Characters drawn per frame in the fight (`VOLMFS`, tx_prof) : the speeds and shields
  (context 9EC4) 10, the right screen (9F24) 16. Cache of the fields (`field`, `fc_same` / `fc_set` : cells of
  jg_cells after those of the gauges, JG_G ; dirty by jg_dirty like them) : a field drawn again only if its string,
  context, background or end change or something wrote into its box ; skipped, the state is left as the drawing
  leaves it (context x, p_col, p_clip, the surface of the fill). The speeds only (fields 2, 3) : the shields' fields
  (4, 5) share pixels with their blinking gauges, drawn in turn by the original (gauge, then text) : skipping one
  changes the result (aff68 c : turn 1886, pixel (103, 145) ; `PIXEL=x,y` / `PIXEL_DIRTY=1` of aff68.py : the writes of a
  pixel, the calls of jg_dirty covering it). aff68 c 2000 (seeds 1-3) : 0 difference ; `-DNO_FIELD_CACHE`. Hatari :
  VOLMF 35.8 -> 33.9 ms per drawn turn (noise ~0.5). The instruments have little left : the rest is the radar
  (the original's maths per object) and the right screen's texts.
- **2026-10-31 : the logic of the fight** (Hatari's profile without frames, `-DIMAGE_EVERY=1000`, VBL 1050-1600 ;
  share of the logic) : flight_length_r 16 % (~80 calls per turn, an instruction cache miss for almost each
  instruction ; the same vector as one of the 8 previous calls : 12 %, `-DLEN_STATS` : not worth a cache), F_28d7b
  (projection of the objects) 8.7 %, v_frame_r 7.3 %, then routines of 1-3 %. The projection by the DSP (`-DDSP_GEOM`,
  never measured on the machine) is exact in the campaign (`DEFS=DSP_GEOM aff68.py c 2000` : 0 difference, 53 457
  objects) : `VOLMFG.PRG` (V23), Hatari 15.1 -> 14.0 ms per turn without a frame ; the real 030 pays the memory more,
  but each word of the host port is a slow I/O access : the machine decides.
- **2026-10-31 : the fight on the Falcon (V23, kit 18:39)** : a drawn turn 63.4 + 2.4 ms of conversion = 65.8 ms
  (true colour), 74.6 in 8 bits (58.9 + 15.8) ; logic alone 29.4 / 27.8. The original's pace in a fight (rate.i,
  the reference PC) : 10-12 steps per second, 83-100 ms per step : **the Falcon keeps up in a fight** (~15 steps/s
  possible) ; the frames per second there are those of the original on the reference PC (4 000 000 instructions/s).
  In a quiet flight the original makes ~22 steps/s (45 ms) and the Falcon ~61 ms (VOLMF in the void) : behind there.
  True colour stays the default (8 bits : -1.6 ms of logic, +13.4 of conversion). VOLMFG (DSP) stuck on the
  machine at the first turn : `VOLMFGD.PRG` (`-DDG_DIAG` : DG_WAIT, each wait of the host port limited, illegal
  -> ex_trap's message with the PC ; listing build/tests/VOLMFGD.lst).
- **Correction (same day, owner : "not playable, impossible to hit the ships ; DOSBox and the CT60 react
  much better")** : the 10-12 steps/s "of the fight" came from VOLRT's asteroid field. In VOLMF's real fight
  (5 ships, turns 160-450, `VOLFT` : sum of turn_cost at $3e8, steps at $3ec) the original's step costs
  207 800 instructions = **52 ms (19 steps/s)**. The Falcon : 65.8 ms per drawn turn, 29.4 without a frame :
  behind. With the catching up (fly : turns without a frame until the credit is spent) : 66 + 29 k = 52 (1 + k)
  -> k ~0.6 : ~12 frames/s for 19 steps/s of game, each frame 1.6 steps apart (the ships jump : aiming is
  hard) ; the CT60 shows all 19. Goal : a drawn turn <= 52 ms (-14 ms) ; the quiet flight : 45 ms (61 now).
- **The DSP on the machine** : VOLMFGD (kit 19:10) stops at the first answer of the DSP (dg_object, `DGL d7`) :
  the loader (which polls the port itself) and the sending pass ; the answers (DSP -> 68030, by the interrupt of
  its transmitter) never come. Hatari runs EmuTOS, the machine TOS 4.04 : first suspect, the ICR of the host port
  on the 68030 side (RREQ : an interrupt of the TOS would read the answers). `dg_load` clears it after
  Dsp_ExecBoot (`-DNO_ICR_CLEAR` : left, VOLMFGN) ; the timeout of DG_WAIT shows ICR CVR ISR IVR as the "address".  Kit 19:28 : VOLMFGD and VOLMFGN alike : ICR 00 (not the TOS), CVR 12, ISR 06 (TXDE + TRDY : everything sent was
  read by the DSP, its receiving interrupt works ; nothing to send : the main program does not answer). The stack
  of the 56001 (15 levels) : 6 at most (static count) ; the `rep` by register are guarded against 0. geom.a56 now
  shows its progress in HF2 / HF3 (1 waiting for a command, 2 a turn, 3 an answer queued) : bits 3-4 of the ISR in
  the message of VOLMFGD.  Kit 20:29 : ISR 06 again : HF2 / HF3 at 0, geom.a56 never reached its loop, yet everything sent was read :
  the loader is still running and takes the stream as blocks (desynchronised). Likely : the boot of the 56001
  reads 512 words ; EmuTOS's Dsp_ExecBoot pads the 34 words of the loader, TOS 4.04 seemingly not : the first
  478 words of geom.dsp go into the boot. `dg_load` now gives Dsp_ExecBoot 512 words (the loader, then zeros =
  nop). Tempest's `-DDSP_CALC` (the same loader, never tried on the machine) has the same problem.  Kit 20:40 : ISR 0E : the padding works, geom.a56 runs (HF2) and is back in its loop, but no answer reaches
  the 68030. Markers now : 1 started, 2 a turn, 3 an answer queued, 0 a word sent by the transmitting
  interrupt ; DG_DIAG's "address" : words read from the DSP, ISR, the object of dg_object.  Kit 20:52 : 0 word read, ISR 16 : the DSP is in the turn and has queued nothing for object 0 : stuck in its
  computation (only on the machine : an instruction emulated otherwise by Hatari ?). `DSPT.PRG` made for the
  machine : the 512 words, the ICR, each wait limited ("no answer, stage s (1 echo, 2 tables, 3 operations,
  4 benches, 5 projections, 6 bench), op o, words read, ISR"), the DSP's results of fmul / fdiv / length compared
  with the 68030's on the machine ("DSPT : op 1 n op 2 n op 3 n") ; DSPT.BIN for test_geom.py compare.  Kit 21:05, DSPT : the 18 000 operations (fmul, fdiv, length), their benches and 20 000 echoes pass ; the first
  projection (command 7) hangs (stage 5, 0 word of it, ISR $16). Diagnosis now : host command (68030 :
  CVR = $92 ; geom.a56 `hcmd` at P:$24, HCIE : PC, SR, LC of the interrupted code and r0, sent by polling ; the
  interruption's PC:SR read and put back on the stack) ; DSPT prints "DSP PC ... SR ... LC ... R0 ...",
  VOLMFGD's "address" = PC (16 bits), ISR, object. Hatari (DSPT -DHC_TEST) : PC $43 (read1's wait), as expected.
  Listing of the DSP : `a56 -l` (build/data/geom.lst).  Kit 21:18 : DSPT "op 1 0 op 2 0 op 3 0" : fmul, fdiv, length of the DSP exact on the machine (9 000 cases) ; at
  the first projection the DSP is in read1 (PC $40, the game : $42) : the main program waits for a word while
  everything sent was taken by the receiving interrupt (TRDY) : the ring does not advance, or the program waits for
  more words than sent. hcmd now also sends LA, SP, r3 (read pointer), r7 (written by the interrupt).  Kit 21:30 : SP 2, R3 = R7 : the DSP waits at ct_o for the next object, its projection done but not answered :
  pr_end tests BQ (X:$838, "answer suppressed" of the bench, command 9), set only by c_bproj : never cleared, random
  on the real DSP (its RAM is not cleared ; Hatari starts from 0). geom.a56 clears X:0-$FF and X:$800-$8FF at
  `begin`. The three faults of the DSP on the machine : the boot of 512 words, the uninitialised memory (and
  Hatari's EmuTOS / zeroed RAM hiding both). Rule for the kit : clear the DSP's variables at the start.  Kit 21:39 : DSPT runs to the end ; its DSPT.BIN against the model : the 3 000 projections of the real DSP
  exact. The real DSP is twice as slow as Hatari's (77.5 us of computation per object, 288 us round trip) ; VOLMFG
  in the fight : 63.9 ms per drawn turn (VOLMF 65.8), 27.2 without a frame (29.4) : -2 ms (-7 % of the logic).
  Not yet the default : the CT60 (68060 faster than the round trips) would keep its own computation.
- **2026-10-31 : the game on the 68030 (owner : "oui, les deux")** : VOL.PRG (WINGCOM.PRG) built with
  `-DDSP_GEOM=1 -DINSTR_HALF=1`, both active on the 68030 only (`cpu_type` < 40 ; the TT without DSP, the CT60
  computes itself and draws everything). INSTR_HALF : 0x24bba one drawn frame in two through `disp_24bba_logic`
  (what changes the state of the game, as for a turn without a frame) : the instruments then show the previous
  frame. Model : 1 000 turns, campaign (2 seeds) and TrainSim (2 opponents), half against all drawn : positions,
  types, states, AE, target, shields, armours identical at each turn. (The sum of the DGROUP, geom_tip.sh with
  OPTS / OPTS_B, differs : display-only values such as the radar's points and the text cursors.) Hatari, the fight :
  drawn turn 33.25 -> 29.12 ms, 0x24bba 8.25 -> 4.75. `VOLMFH.PRG` : V23 like the game.
- **Kit 21:57 on the Falcon** : VOLMFH 56.0 ms per drawn turn in the fight (65.8 at the start ; the original 52) ;
  owner : "big progress, the mission can be finished, the enemies are seen ; still slow". Exit and relaunch with
  the DSP OK (Esc in the debriefing : several presses). The joypad answers badly since about the pilot's hands
  (keyboard fine) ; the hands read no input ; in the same days : Pause of the joypad = P (f35e72a) with the
  buttons of row 0 read right after the choice of the row (dc3b9cd) : a false Pause would pause the game, which
  then waits for a new button (the keyboard ends it at once). read_pad : Pause only if seen at both reads of row 0.
  To confirm on the machine before the kit's template and the other ports.
- **Batch (owner : "a batch of optimisations, tests together afterwards")** : profile of the drawn fight as the
  game is now (Hatari) : su_copy 6.5 %, flight_length_r 4.6, disp_convert 3.5, the DSP's side (F_28d7b_dsp 3.3,
  dg_object 3.1), tx_chr 2.8... `-DVZ_BLOCKS` : the view marks also its blocks of 32 pixels per line (vz_mask,
  vz_bits ; mark_zone, pixel_addr, vz_erase) and su_copy copies only the runs of written blocks : exact (aff68 c
  1 500 turns, SKIP=3, TrainSim ; CHECK_TC : 0 wrong pixel over a game of 452 turns), but in the fight under
  Hatari 0x53bb 3.1 -> 4.4 ms (the blocks are almost all written ; the runs cost) : off by default, `VOLMFB.PRG`
  for the machine. Esc in the debriefing : each press skips a stage (debriefing, between missions, the bar :
  there Esc quits), like the original : kept.
- **2026-10-31 : the ships turned by a quarter (owner : the autopilot's cinematic, the ships on their wing,
  horizontal in the original)** : the roll seen from the camera (BEB2, `0x29246`) uses the vectors of the 62 views
  9F5A (right) / A242 (top) ; the starting state left them at 0 ("view vectors of the previous image" : wrong),
  the original computes them at its start (not in WC.EXE, nor in the data) : with zeros the angle is always 270,
  every ship of types 11-13 was drawn turned, in the fights too (Hatari, VOLAU ; the model as well : aff68 = 0
  difference ; check_ia / check_view start from the bench's memory : blind to it). Found by the bench : the
  original's 0x8939 draws them horizontal (check_view `-a N` : key A, `DUMP_OBJ=1` : the objects drawn), its angle
  0 against our 270 (aff68 KEEP). Ours : `start_state.view_vectors` (views 0 / 61 : top / bottom, 5 bands of
  elevation 60 to -60 x 12 directions, cos / sin of 30 degrees x 256, product sign x (|a| |b| >> 8)) = the original's
  124 vectors ; state_falcon fills them (model, aff68), the 68030 copies `build/data/view_vectors.i` (make_vol.py
  vectors) at state_start (STATE.DAT unchanged : no reinstallation). aff68 c 1 500, AUTO=30 (cinematic : 0
  different image), TrainSim : 0 difference ; Hatari : VOLAU's ships horizontal.
- **2026-10-31 : the right screen after a fight ; the faces (owner)** : in the bench (the original, a fight of the
  campaign, the right screen's modes BF3A traced, the callers by the stack) : back to the navigation (mode 5) by
  the key A (0x6448 : 0x24c6d(1, 5) before the autopilot, even refused), to the target (3) by the fire (0x59ea) :
  the same in the 68030 (aff68 KEYS T then A : 3 then 5). The target destroyed in mode 3 (0x2575d : state 9) :
  C284 = -1, 0x221a9 (1), the mode kept (was NONMOD 87) : done (model, 68030 ; aff68 c 1 000 : 0 difference). The
  automatic return the owner saw : to be described (A pressed ? another moment ?). The faces of the radio
  messages : the original shows them with AE0 set and ADF = 0 (EMS : the bench has none, "No Expanded Memory") :
  0x26058 loads blocks 0, 9 and 0xB of file 0xB and the speaker's (8E90 + 4 B08), the right screen in mode 6
  (0x24a1f : NONMOD 89), given back by 0x25fb7 / 0x26004 (NONMOD 136, 137) : a feature of its own, like the hands.
- **2026-10-31 : the faces of the radio messages ; faces and hands on the 68040 / 68060 only (owner : "we are too
  tight in performance to add useless load")**. The original (with EMS : AE0, and ADF = 0, key V) : 0x26230 loads
  the speaker's face (0x258f4 : WINGMEN.VGA, file 0xB, block s + 1 for the pilots 0-7, 0xA for the Kilrathi 8-11 and
  13, none for 12), then 0x26058 the background of the team (block 0 at 808, block 9 at 810) and the noise of a dying
  speaker (block 0xB at 80C) ; the right screen pushed in mode 6 (0x220c6), the noise (0x23f12(1, 3, 0xC, 0x17), the
  screen cleared again), background and image 0 of the face at (9F4E, 9F50). Mode 6 of 0x24a1f (new or not) :
  0x2486d : speaker of team 2 : 0x25fb7 ; one turn in two (C752 odd) : speaker in state 9 : image [BB8E] / 5 (team
  0) or 2 of [80C] ; else 0xae23(7, 0) < 3 (the game's random generator) : screen cleared, background, image 0-2
  of the face (the mouth). End (0x26004 -> 0x25fb7) : the noise, all the images freed (0x25f61), B04 = B06 = B08 =
  -1, mode 6 popped. Quirk kept : a message replacing another one frees the new face at once (0x23ee1 -> 0x26004),
  B08 = -1 then reads and clears the long 8E8C (values of the radio's menu) at the end, and 0x2486d reads the team
  of k = -1 (BE92 : the high word of the energy of ship 9, BE90 in 68000 order). The random draw changes the state
  of the game : the turns without a frame (disp_24bba_logic, F_24bba_logic) do 0x2486d too. Model cockpit.py
  (F_258f4, F_26058, F_25f61, F_25fb7, F_2486d), 68030 cockpit.i (face_*), instruments.i (scr_23f12_c), NONMOD 89,
  136, 137 removed ; images.bin : WINGMEN.VGA (IMAGES.DAT changes : reinstallation), state map 808-813.
  **One switch, `ems_on`** (68040 / 68060 : flight_game.s ; `-DEMS_ON` : always ; model `World.ems`, aff68 `EMS=0 /
  1`, default 1) : AE0 = 1 (the faces) and the pilot's hands (hands_load) ; on the 68030 the original's rule (AE0 = 0,
  no hands : the original without EMS, the bench). Cost : the hands ~2 ms per drawn turn on the real Falcon (V22,
  VOLB 57.85 against 55.66) ; Hatari VOLB / VOLBEM (`-DEMS_ON`, replaces VOLBNH) 23.30 / 23.90 ms. Checked : aff68 c
  600 RADIO=60 (3 faces, 87 images of the face) EMS=1 and EMS=0, SKIP=3, c 1 500 RADIO=40 / RADIO=30 SKIP=2, TrainSim
  600 : 0 difference ; Hatari `VOLACE.PRG` (VOLAC with -DEMS_ON : `scripts/series.sh VOLACE.PRG 540 8 20`) : Spirit's
  face during "My honor is to obey.". Not compared with the original (no EMS in the bench). Hatari in 68060
  (`CPULEVEL=6`) stays on the EmuTOS screen : the faces on the CT60 to see on the machine.
- **2026-10-31 : the music of the take-off (owner : after the briefing the original goes on to the music of the
  run to the hangar, not the port)** : the bench (MT-32, the requests 0x7eeb, MU_PIECE 7748, the table of the pieces
  8B96 + 6 n traced) : the briefing loads 0x18, 0x19, 0x1A (tick 2013-2017), queues 0x1A at the last scene (7168) ;
  at its end (7509) the three are freed and the music stops with its queue : 0x1A never plays ; the take-off loads
  0x1B and asks for it (7514) : it starts at once. The port played 0x1A, queued, during the whole take-off, 0x1B
  then dropped by the flight's 0x0F. Now : briefing_play ends with call_snd SND_BRIEF_FREE (sound.i
  snd_brief_free : the piece playing or queued one of 0x18-0x1A : stopped at once, the queue emptied). Hatari
  (VOLBSM : briefing, take-off, flight, `-DMUSIC_TRACE` : the requests and their pieces at $3e0, the piece and the
  next one at $3f0 each tick) : 0x1B from the start of the take-off, then 0x0F. The model's briefing also asks
  for 0x18 / 0x19 / 0x1A where the 68030 does (they were missing) : `BRIEFING=1 aff68.py c` : 24 lines, 0 difference.
  Pieces >= 0x17 not loaded are ignored by the original (0x7d96) : not needed so far.
- **Kit 23:36 on the Falcon** : VOLMFH 54.6 ms per drawn turn in the fight (53.0 + 1.6 ; 65.8 at the start of the
  day, the original 52) ; VOLMFB 57.7 (0x53bb 7.6 against 5.3) : the copy by blocks loses on the machine too,
  `VZ_BLOCKS` stays off.
- **Kit 23:36, the owner's play** : music of the take-off OK, ships horizontal OK, exit and relaunch OK ; fluidity
  better than before but not enough (felt more than the 2.6 ms of VOLMFH against the original) ; the joypad still
  slow and jerky against the keyboard. The keyboard's state only changes on the IKBD's packets ; the joypad was
  read once per step, at that very moment (ent_pad) : a direction missed then let the stick fall back. Now
  cmd_poll = `ent_pad_vbl` (ikbd.i's VBL sampling, cmd_vbl, while the game reads) : the joypad's directions,
  buttons and keypad seen by the VBLs since the previous step are added (ep_pad, ep_buttons, ep_keys) at ent_pad.
  Hatari has no joypad : to try on the machine.
- **The fluidity felt (owner : more than the 2.6 ms)** : a drawn turn late is caught up by steps without a frame
  (fly, credit) : the motion jumps. VOLMFH 54.6 against 52 : ~0.1 step without a frame per drawn one, ~17.4
  frames/s for 19.2 steps/s. `-DRATE_SLACK=n` : the credit per tick x (100 - n) % (the reference PC n % slower) ;
  `VOLS15.PRG` (the game, n = 15 : a step of the fight may last ~61 ms : all drawn, ~18 frames/s, the game 15 %
  slower than the original on the PC of 1990 ; the quiet flight 53 ms against the Falcon's ~61) : the owner chooses
  by playing.
- **2026-11-01 : more fluidity** : Hatari's profile of the fight as the game is (su_copy 6.4 %, flight_length_r 4.8,
  disp_convert 3.4, the DSP's side F_28d7b_dsp + dg_object 6.4, tx_chr 2.8, surface 2.4, mark_zone 2.2...) : flat,
  loops already worked on. `-DINSTR_EVERY=n` (with INSTR_HALF) : the instruments one drawn frame in n (the same
  disp_24bba_logic for the others) ; Hatari, the fight : 0x24bba 4.62 -> 3.37 ms, a drawn turn 28.45 -> 27.25 ;
  on the machine ~ -2.5 ms : ~52 ms, the original's pace without steps without a frame. `VOLI3.PRG` (the game),
  `VOLMFI3.PRG` (its measure) in the kit : the owner chooses (radar and gauges ~6 times a second).
- **Kit 00:00 on the Falcon** : VOLMFI3 52.1 ms per drawn turn in the fight (50.8 + 1.3) : the original's pace.
- **2026-11-01 : the introduction drags (owner : logos, the fight, the zoomed logo)** : the attract demo (attract.i)
  is paced like the cinematics (an image every 2 VBLs at best, no steps without a frame) : `-DDEMO_TRACE` (VOLDT :
  the steps at $3f0, clock50 at $3f4) : Hatari, the demo's fight 4 VBLs per step (12.5 steps/s ; the machine ~2 x).
  Hatari's profile of the demo : tm_copy 43 % (the full screen view copied to the screen byte by byte, every line
  marked) + disp_convert 16.5 %. tm_copy to the screen in true colour now compares by longs and writes the true
  colour of the changed groups only (su_copy's .dir method), lines not marked for the conversion (`-DNO_TC_COPY` :
  the byte copy) : the demo's fight 2.7 VBLs per step, the credits 3.6 -> 3.0. The cinematics using tm_copy
  (autopilot, death...) gain the same. CHECK_TC does not apply to the cinematics (wrong pixels with the old copy
  too) : checked on captures.
- **The introduction (owner : still drags)** : two trials, off by default. `-DDEMO_BOX=n` (VOLDB) : only the lines
  n to 199 - n of the demo's full screen view copied : Hatari 2.7 -> 2.6 VBLs per step (the fight), 3.0 -> 2.5 (the
  credits), but the band is not placed right yet (the view draws relative to its rectangle) and would cut the
  zoomed logo : not kept. `-DDEMO_SKIP` (VOLDS) : the demo's steps (at_steps) at 2 ticks each from its start,
  a step late by 2 ticks or more played without its image (disp_skip ; the logo's zoom not yet) : Hatari, even
  at 8 MHz (`CPUCLOCK=8`), is far faster than the machine : in the kit to judge on the Falcon.
- **2026-11-01 : the owner rejects "at the original's pace"** : the 52 ms came from VOLMF's scenario (autopilot, the
  player not firing, 5 ships) ; a real fight (shots, explosions, missiles) costs more : the Falcon is late.
  `-DPLAY_STATS` (VOLST, VOLSTI3 : the flights' seconds, steps with / without a frame, ms per drawn step, at the
  exit) kept but not used : the owner wants the levers, whatever the starting point.
- **2026-11-01 : a palette changed (the red flash at each impact, the cockpit's lights)** : in true colour,
  disp_convert converted the whole screen again (64 000 pixels, 128 KB written : ~30 ms in Hatari, more on the
  machine), twice per impact (the flash, then its end). `pal_part` (display.i) : disp_pal565 computed again, the
  colours changed flagged ; at most PAL_PART_MAX (16) : only the pixels of these colours (the screen in index read
  once) written again in true colour ; more (the fades) : the whole screen as before (`-DNO_PAL_PART` : always).
  CHECK_TC : 0 wrong pixel over a fight and the death. Hatari, a window of the fight and the death : pal_part
  5.4 % against disp_convert's whole conversions 9.9 %. (A fight without impacts, VOLMF's, had none : the
  real fights' stutters at the impacts were not in the measures.) `FIGHT_TRACE` : whole conversions at $3e8.
- **The red flash, owner's choices 1 and 3** : the flash fades 9EFC's red from 0x30 by 4 a frame : a palette changed
  at every frame of it (~12 per impact). `-DFLASH_SHORT` (the game, VOL.PRG) : disp_7a46 gives colour 191 full red
  while 9EFC >= 0x24, then 0 : two changes per impact (display only : 9EFC, the state, unchanged ; aff68 0
  difference). pal_part reads only the lines where the changed colours were seen (pp_lo / pp_hi, noted during a
  full reading ; forgotten by pp_reset at a new view (disp_3ea73), a whole conversion, the start). Hatari, the
  window of the fight and the death : pal_part 2.7 % (5.4 % with the whole screen read, 9.9 % for the whole
  conversions before) ; CHECK_TC 0 wrong pixel.
- **The scenery's images (stars, fragments : types 2, 4)** : measured (PROF_SUB, the fight of VOLMF, Hatari) ~13
  per drawn turn, drawn 1.5 of 0x8939's 3.8 ms, erased 1.2 of 0x8897's 2.5 : half of the view's drawing and erasing,
  for a few pixels each (the fixed cost of tm_image / tm_erase_image). A first try (keep a star drawn at the same
  place, not erased nor drawn again unless the view's marks show a write in its rectangle) failed aff68 : the
  frame's order is 0x28d7b (projection), 0x8818 (sort), 0x8939 (draw), 0x53bb (copy), then 0x8897 erases at the
  places just drawn (end of the frame) : the next position is not known when erasing. To do : the scenery's erasure
  deferred to the start of the next 0x8939 (erased then only if moved / changed / no longer listed ; kept if the
  same and not written over), checked by aff68 (view and screen at each frame).
  Done instead (`sc_draw` / `sc_erase`, pilots.i ; `-DNO_SC_FAST` : without) : counted at a fight, more than half
  of these images are wholly outside the view's clipping (~4 300 against ~3 200 inside and ~40 cut, VOLFT) ;
  tm_image drew nothing of them but marked their extents (clamped to the view), copied by 0x53bb for nothing.
  Such an image is now neither drawn nor marked (nor erased : fill_rect's clipping emptied it) ; one wholly inside
  is drawn / erased without tm_image's frame (11 registers, a call per line ; inline marks, a byte fill) ; the cut
  ones go to tm_image. aff68 0 difference (c 1000, TrainSim). Hatari, VOLMFH's fight : 0x8939 3.83 -> 3.41 ms,
  0x8897 2.25 -> 2.04, 0x53bb 3.00 -> 2.83 : ~0.8 ms per drawn turn.
- **The view's copy to the screen (0x53bb, su_copy) in true colour** : counted at a fight, ~180 segments of the entry
  per frame, ~45 with something written, ~400 groups of 4 pixels compared, ~14 changed. Hatari's profiler : su_copy
  6.0 % of the cycles (the fight's window), 4.6 cycles per instruction, an instruction cache miss for nearly every
  instruction : the 68030 has 256 bytes of instruction cache, su_copy's path for a segment ~450 bytes (on the Falcon
  the code is in the ST-RAM : each miss is a bus read). A first try (the segments by line, su_copy's loop fed by
  them) did fewer instructions but more misses (the new code away from the loop) : 8.6 %. Done : `rt_build` cuts
  the entry's segments by screen line once (key : [9EB2], the entry ; built again after 0x87c1, a new view, or
  another surface : rc_all) into rt_seg (y, count, then x, n ; only the lines with segments) ; `rt_copy` (true colour
  screen only) goes through them in a short loop : a line skipped at once when nothing is written in it (view's
  marks, SCR_WRITTEN), each segment cut to the written extent, compared by longs ; the rare parts (a group changed :
  index and true colour ; the gauges' cells and the score : jg_dirty / sc_dirty) outside the loop. Hatari's profiler :
  3.0 % (half), 3.6 cycles per instruction, misses / 5. `-DNO_RT` : without. `-DCHECK_RT` : the old copy run after
  rt_copy, what it still writes counted (BENCH : `MEASURE RT n`) : 0 at VOLMFH's fight, the TrainSim (score above
  and in the view), the campaign's autopilot (a test that skips lines : 14 323 ; CHECK_TC does not see it, aff68
  neither : its model has no true colour screen).
- **The 68030's instruction cache, the logic and the scenery (Hatari's profiler, a fight, VBL 1000-1500)** : most
  routines miss the cache on most of their instructions (called once per object, other code in between) ; their
  cost follows the bytes of code run, not the instructions. `flight_length_r` (4.5 %, the most called) : 322 bytes,
  FACTOR_R expanded twice : one copy called twice (`.fac`), the second run in the cache : 3.5 %. The scenery's images :
  `scb_draw` / `scb_erase` (pilots.i, from 0x8939 / 0x8897) find the view's surface, the block of the images
  (`image_block` : image_addr without the index) and the clipping once a frame (`scb_st`), then for each image only
  the index and the rectangle (`scb_rect`) : nothing if wholly outside, drawn / erased if wholly inside, else
  sc_draw / sc_erase ; idle time 31.9 -> 32.7 % (1 % against no fast path at all, `-DNO_SC_FAST`). aff68 0 difference
  (a test that skips the drawing : found), CHECK_TC / CHECK_RT 0.
- **2026-11-01 : the right screen slower than the radar (owner : "on pourrait ralentir le texte de l'écran droit si on
  préserve le radar, ils n'ont pas la même importance")** : `-DRIGHT_EVERY=n` (with INSTR_HALF, on the 68030 :
  instr_half) : in the instruments' frames, the right screen (0x24a1f's second half : target, navigation, radio,
  their texts ; tx_chr 2.7 % of a fight) drawn one in n (`screens_part`, `rs_phase`) ; the others draw the left screen
  (`screens_left`), the hands, and run `right_logic` (the right screen's part of disp_24bba_logic, now shared :
  following of the chosen point, distance of the radar, the radio's menu, the face). The radar, gauges, speeds
  unchanged. The game (VOL.PRG) : RIGHT_EVERY=2 (the right screen one drawn frame in four). Model : instruments.py
  F_24bba follows DEFS (INSTR_HALF, INSTR_EVERY, RIGHT_EVERY ; aff68 sets instr_half) : aff68 0 difference
  (campaign 2 seeds, TrainSim) for no option, INSTR_HALF, INSTR_HALF + RIGHT_EVERY=2, INSTR_EVERY=3 + RIGHT_EVERY=3 ;
  `STATE_LOG=file aff68.py ...` (objects' types, states, positions, target, AE at each turn) identical for all
  these pacings. CHECK_TC / CHECK_RT 0. Hatari's profiler, a fight : idle 32.7 -> 34.9 % (tx_chr 2.7 -> 1.9) ;
  the right screen shows a slightly older value (the range of the navigation). `VOLMFR.PRG` : its measure.

## 2026-11-01 : the campaign after Enyo (series 2 to 6 flyable)
- **What stopped it** : `mission.bin` held only the TrainSim and Enyo 1 and 2 (NONMOD 128 for any other mission),
  the cockpits only the TrainSim's and the Hornet's (NONMOD 133), IMAGES.DAT no Rapier, Scimitar, Raptor cockpit
  nor the ships of the next systems (NONMOD 61). Enyo has only two missions : after Enyo 2 the table of the series
  (CAMP.000 block 1) sends a winner to series 2 (McAuliffe, Scimitar) and a loser to series 3 (Gateway, Hornet).
- **Done** : MISSION.DAT holds the 40 missions of the 13 series (`make_mission.SERIES_MISSIONS`, checked against
  the table ; the converter's offsets in longs : past 64 KB from series 12), the tables of the views of the
  4 cockpits (classes 0 to 3 : `cv_cockpits`), IMAGES.DAT the files PCSHIP.V01-V03, SHIPTYPE.V13, SHIP.V04, V05,
  V07, V15-V18, V20, V21 (4.5 -> 6.9 MB ; VOL.PRG needs 10.4 MB). The cockpit's table of views in 68000 order
  (`state68.VIEWS_SIZE`, was the Hornet's only) ; the hands' buffers one line too short for the Scimitar's
  rectangle (49 lines : `hand_buf1/2` $4000 like the segments) ; the orders' table of the map (1192) : 11 words in
  the state map, not 6 ("Rendezvous", order 9, read byte-swapped : Brimstone 2, Chengdu 1) ; the escorts' images
  freed at the landing with an empty place (class -1, `0x30afb` : the original reads [496F] = 0x200, not 0xD, no
  pointer : nothing ; McAuliffe 1 and 2) ; an empty talk of the bar (series 11 mission 0 :
  its END line's texts past the block : empty, Python and converter) ; the model's circle symbol of the map
  (0x3259c passes x, y, r, 0, colour, 1 to every symbol : the 0 is the circle's "filled" ; the 68030 was right).
- **Not done (the campaign stops there)** : the scenes between two series : `0x35e33` (Colonel Halcyon's office :
  promotion, new fighter ; music 0x24, BRIEFING.VGA block 7, `0x34b2e(4, ...)` on BRIEFING.000 block 1 : scenes 9,
  12 to 15 of the replies' engine not modelled) : NONMOD 204, so winning Enyo stops before McAuliffe ; the medal
  (0x33511, 205) ; the cinematics between systems (`3008` : 0 after series 2 and 3, 1 after 4 to 6 ; MIDGAME.V00-V05 ;
  206). In flight, the AI of the next systems (the player placed at each navigation point, NAV=250 : the model
  stops there, the 68030 on the same NONMOD) : orders 0 and 10 of a big ship (type 13, `0x4334e` : McAuliffe 2,
  Brimstone 2 and 3, Chengdu 1 ; series 7, 8, 11, 12, 13 already at the launch), an object of type 1 (`0x434cf` :
  McAuliffe 3, Gateway 3), the wingman's escort fleeing (`0x44473`, Chengdu 2). Flown to their end without one :
  McAuliffe 1, Gateway 1 and 2, Gimle 1 to 3, Brimstone 1, Chengdu 3.
- **Tests** : `SERIES=s MISSION=m aff68.py c ...` (world.CAMPAIGN) ; VOL.PRG `-DSTART_SERIES=s -DSTART_CLASS=c`
  with START_MISSION ; `VOLC2.PRG` to `VOLC6.PRG` : the game from the first mission of series 2 to 6, briefing and
  take-off (hardware tests V24, V25).
- **Checked** : aff68, series 2 to 6 (McAuliffe, Gateway, Gimle, Brimstone, Chengdu), the 15 missions : 2 000 turns
  (seed 1), the briefings (BRIEFING=1), the landing, debriefing and the next mission (LANDING=30) : 0 difference ;
  2 500 turns with the player placed at the navigation points (NAV=250, seed 3) : 0 difference up to the branches
  above ; the briefing's map of Brimstone 2 against the original (`WC_ARGS="Origin s5 m1"
  MAP_SCRIPT=tools-py/wc/scripts/enyo2.txt check_map.py`) : 0 pixel ; Enyo 2 ended lost (`MISSION=1 LANDING=30
  SERIES_END=0`) : series 3, the date and the TrainSim of the pilots 0 gap. Converter (`scripts/conv_test.sh 8000`) : MISSION.DAT and IMAGES.DAT identical
  (STATE.DAT differs at 9F5A since e952997 : the views' vectors, written again by VOL.PRG at its start). Hatari :
  VOLC2 (briefing, flight, fight at Nav 1, death, funeral), VOLC3 (Gateway 1 : asteroids, Nav 1 reached).
- **2026-11-01 : the red flash still slow on the machine (owner, kit 13:30 : "the filling of the screen is visible" ;
  the fluidity in big progress)** : pal_part tested each pixel of the lines of the changed colour (~5 instructions a
  pixel, the view's ~40 000 pixels, twice per impact ; on the machine more than a frame : the true colour screen
  seen being written). One colour changed (the flash : 191, the view's background ; a light) : `.one`, by groups of
  4 pixels : the group equal to the colour 4 times : 2 longs written ; no byte of it (x ^ c : (x - $01010101) & ~x &
  $80808080 = 0) : nothing ; else pixel by pixel ; the lines of the colour noted once a line (pp_rec), not at each
  pixel. Placed after `.seen` : put between the loop and `.seen` it parted them by more than 256 bytes (the
  instruction cache : 2 000 -> 228 000 misses). Hatari, the fight's window : pal_part 2.0 -> 1.8 % (mostly lights) ;
  the flash's frame : ~6 instructions per 4 pixels instead of ~16 + .seen. CHECK_TC 0 over a flight to the death
  (a test that writes nothing for the groups of the colour : 65 535). `-DNO_PP_ONE` : without.
- **The joypad (owner : "still not like the keyboard")** : in the game the joypad is the arrows held (ent_vk, the same
  events as the keyboard's arrows at each step), sampled at each VBL : a difference can only come from the reading on
  the machine. Most likely : false Pauses (a Pause read from the joypad pauses the game). `VOLJN.PRG`
  (`-DPAD_NO_PAUSE`) : the game without the joypad's Pause, to compare.
- **2026-11-01 : "branch not modelled 80" in a fight (owner, real Falcon)** : 0x2deda (random failures, 1 / 250 per
  step while the ion drive's damage, byte D24C read through the uninitialised `si`, is below 4) draws 0, 1 or 2 ;
  0 and 1 call 0x2de87, never reached by our tests (the damages stayed at 0 or 4) : a **repair** : system i's
  damage above lim (shield generator above 1, ion drive above 2) : one level less, then the message of the left
  screen 0x2232d : "<name> FIXD" (format [D7D] "%s FIXD", names [94E + 2 i], 9 near pointers : Ion drive... Repair
  systems), colour [2E1A], 8 blinks (record 8D20, the text copied to 8CF7 ; nothing without the cockpit (3077) or with
  the left screen damaged) ; the ion drive's repair then 0x26ba5 (0, -1, 3). `repair_2de87` (instruments.i),
  `disp_2232d` (cockpit.i), the model's F_2de87 / cockpit.F_2232d ; the names' table swapped for the 68030
  (state68.py : 0x94E, 9 words). aff68 `DAMAGE=t:i:v,...` (a system's damage set at turn t, both sides) : `DAMAGE=
  20:0:3,20:2:3 aff68.py c 4000` : repairs ("Ion drive FIXD"), 0 difference (also with INSTR_HALF, RIGHT_EVERY=2) ;
  conv_test.sh : STATE.DAT identical but for the view vectors (computed by the 68030 at the start).
- **The red flash simplified (owner : still too slow with pal_part's groups ; "les deux à comparer")** :
  `-DFLASH_PAINT=1 / 2` (display.i fl_update / fl_span ; disp_7a46 sets fl_want while 9EFC >= 0x24) : the palette
  unchanged ; at the end of disp_convert the pixels of colour 191 (the view's background) painted red ($C000) in
  the true colour screen, through the view's segments by line (rt_seg) : 1 one line in two (the whole view, half the
  pixels), 2 a frame of 6 pixels (the 6 first and last lines of the view, the 6 first and last pixels of the others,
  following the cockpit's window) ; at the end the same pixels given back (the palette's colour : exact, the copy of
  the view having written the changed ones meanwhile). A whole conversion forgets it (fl_on cleared, painted
  again). CHECK_TC skipped while it is painted : 0 wrong pixel over a flight to the death for both. A test build
  blinking it (Hatari captures) : the view red one line in two / a red frame, then exactly back. `VOLFH.PRG`,
  `VOLFC.PRG` in the kit.
- **Owner's choice : the frame (VOLFC)** : VOL.PRG (and VOLJN, VOLMFR) built with `-DFLASH_PAINT=2` ; with INSTR_HALF the
  painted flash only on the 68030 (instr_half) : the CT60 keeps the palette's flash (the whole view red). VOLFH /
  VOLFC removed from the Makefile and the kit (`-DFLASH_PAINT=1` stays an option). CHECK_TC 0 over a flight to the
  death with the game's options.
- **The joypad (owner : VOLJN no better ; the directions worse than the buttons)** : the joypad's Pause is not the
  cause. Beast reads the port the same way. `-DPAD_LOG` (VOLJL.PRG) : at each step a record (the VBL's samples, those
  with a direction, their or / and, the step's own read, the keyboard's arrows) -> PADLOG.BIN at the exit ;
  `tools-py/wc/padlog.py PADLOG.BIN [-v]` : samples per step, steps where a held direction was missed by a sample or
  by the step's read, runs of the same direction (flicker). To run on the machine (directions held on the joypad,
  then on the keyboard).

## 2026-11-01 : the colonel's office (0x35e33)
- **Original** : between two missions when `2FFA` = 1 (promotion, ejection, new fighter ; winning Enyo : the
  Scimitar), after the debriefing and a wingman's funeral : music 0x24, `0x542b`, `0x54aa`, BRIEFING.VGA block 7
  at `[988C]`, `0x34b2e(4, ...)` on BRIEFING.000 block 1 (35 lines), then freed. New scenes of the replies' engine
  (tables at cs:0x1c73 / 0x1cd9, cs = 0x33310) : preparation 9 (`0x34c77` : 165B = -1), 12 to 15 (`0x34c82`, when
  the scene changes : stars over the whole scene, 165F = 1) ; animation `0x35232` : the ceremony's subtitle
  (format at 1730), 9 : image 0 then wait, 12 to 15 : until the line's timer ends, stars, images 3, s - 8 and 8 at
  (0x50, 0x7F). A line without text (0x34d82) : its preparation only (line 1, scene 14).
- **Done** : model `briefing.office` (`_office_prep`, `_office_scene`, `office_start` / `office_end`) ; MISSION.DAT
  part 12 (the office's lines ; converter `cv_replies` -2) ; IMAGES.DAT BRIEFING.VGA block 7 ; 68030 `briefing.i`
  (`office_start`, `office_end`, scenes 9 and 12 to 15 in `brief_step`), `flight_game.s` `office_play` before
  `fm_between` (NONMOD 204 gone). The model puts the next series back before the office (the original after) :
  the office reads no series. `VOLOF.PRG` (`-DSTART_OFFICE`) : the office at once, then the bar of McAuliffe.
- **Checked** : against the original, `check_anim.py -o` (new : the bench flies Enyo 1, lands, flags `OFFICE=...`) :
  three sets of flags (promotion + ejection + Scimitar ; demotion to the Hornet ; ejection twice + Raptor),
  20 + 12 + 16 lines identical (the stars' images taken from the line's end, the lines without image played) ;
  68030 against the model, aff68 `MISSION=1 LANDING=30 SERIES_END=20` (Enyo 2 won : the office, then the next
  mission) and `OFFICE=...` (5 sets : the 35 lines) : 0 gap ; converter : MISSION.DAT, IMAGES.DAT identical ;
  Hatari VOLOF : the door, the office, Blair, the promotion.
- **Next between series** : the medal (0x33511, NONMOD 205), the cinematics between systems (206).
- **2026-11-01 : the logic (owner : "small routines first")** : Hatari's profile of the fight, by source : the logic
  ~31 % of the cycles (flight.i 8.9, ia.i 8.5, loop.i 7.7 (the DSP's exchange 6.5), combat.i 4.7). The small vector
  routines (v_copy, v_minus...) are called a few thousand times only (~25 per step) : inlining them gains little ;
  their most frequent caller is 0x44f12 (threats : delay before s comes within the radii of i), ~23 calls per
  step : d = pos(s) - pos(i), its length L, far (L above (R << 8) + 0x5dc00) for ~2 / 3 of them. The length's
  factors (DGROUP 40BC) are >= 256 (1.0 ; 256 to 470 for the ratios <= 1 met here) : L >= the largest component,
  without overflow below 2^28 : `F_44f12` now says far when the largest component is above the limit, without the
  length (`-DNO_FAR_TEST` : without) ; the subtractions inlined (v_copy + v_minus). aff68 0 difference (campaign
  3 seeds, TrainSim 2 opponents, SKIP=3, INSTR_HALF + RIGHT_EVERY=2). Hatari : idle 36.0 -> 36.9 %,
  flight_length_r 3.3 -> 2.9 %.
- **2026-11-01 : the ships' drawing (owner's choice)** : Hatari's profile by function, a fight : the ships (su_draw,
  572 calls in the window, ~2.4 a frame) ~2.6 % of the cycles, of which the original's box first (su_box_raw,
  box_right, rot_* in "box only" mode : only for the marks of the view) ~1/3. `su_draw_m` (pilots.i, from 0x8939 ;
  `-DNO_SU_MARK` : su_draw) : scl_draw first, then its own box marked (scl_box : every path sets it, all the pixels
  written inside). The erasure (su_erase) keeps the original's box (it fills it). Hatari : idle 37.1 -> 37.4 %.
  **A check that was missing** : aff68 (no true colour, the copy's old loop) and CHECK_TC / CHECK_RT (the screen
  against itself) did not see marks that miss a drawing (a test without the ships' marks : all 0). `-DCHECK_VW`
  (pilots.i vw_check, after each su_copy : every segment of the entry, the screen against the view ; BENCH :
  `MEASURE VW n`) : that test 60, su_draw_m 0 (VOLMFR's fight, the TrainSim with the score above and in the view,
  the campaign's autopilot). To use for every change of the marks.

## 2026-11-01 : big ships' orders, their guns, the dormant ships
- **What stopped the missions after Enyo** (the model with the player brought to each navigation point,
  `NAV=250`, 40 missions) : big ships' order 0 (cruisers, carriers, the others : `0x4334e` by ship_class), 7 (the jump
  in) and 10 (navigation) ; the fighters' orders -1, 6, 10 (`0x4310f`) ; order 5 of team 0 and of an escort whose
  leader flees ; the dormant ships (type 1, ambushes : `0x434cf`) ; the group combat called by the escort's join
  (`0x42d29`, `0x4567e` already modelled).
- **Done** (analysis.md "Big ships' orders...") : model `ia.py` (`F_4334e`, `_big_guns`, `F_43259`, `F_432f1`,
  `F_431cb`, `F_281c7`, the guns `F_2f0ff` / `F_45dcf` / `F_2efa6` / `F_2eeee` / `F_2ef75` / `F_27455`, order 10
  `F_41ea8` / `F_41d40` / `F_30190` / `F_28318`, order 7 `F_42ad1` / `F_301d6` / `F_30279`, `F_434cf`, `F_4310f`,
  `F_41f68`, `F_42d29`) ; 68030 `ia.i` (the same, `cos_vec100` : 0x27455's division towards zero ; the jump in's
  flash by the jump out's display, the same effect), `combat.i` (type 1 in `F_2b06b`) ; state map : A9A2 (the
  distances of the guns, 10 words) ; IAT.PRG : stubs `nav_22ab4`, `F_2d20f` (campaign only).
- **Found** : the guns read the weapon count again at each weapon (a missile fired removes its own) : the model had
  it once (aff68 found it, McAuliffe 2 turn 572).
- **Checked** : against the original, `check_ia.py -g -q -v 120` (new `-v N` : the player at the chosen navigation
  point every N steps) on McAuliffe 2, 3, Brimstone 2, 3, Chengdu 1, series 13 mission 2 (600 steps each) : every new
  function 0 gap (0x4334e up to 944 calls, 0x43259, 0x431cb 64, 0x41ea8 130, 0x41d40 129, 0x434cf 538, 0x42d29
  188) ; the only gaps : the player's position written by `-v` in the middle of a call spanning a tick (artefact).
  The guns (`0x2f0ff`, `0x45dcf`, `0x432f1`) never ran in those runs : not checked against the original yet
  (McAuliffe 2 at the Fralthi : `-g` needs more than 9 000 ticks before the take-off, over an hour ; to redo with
  `MAX_TICKS=30000`) ; they are checked 68030 against the model only.
  68030 against the model, aff68 `NAV=250` seed 3, 2 500 turns : McAuliffe 1 to 3, Gateway 3, Brimstone 2, 3, Chengdu
  1, 2, series 7-1, 8-1, 11-3, 12-1, 13-1, 13-2, Enyo 2 : 0 difference. The model, 40 missions (2 seeds) : only 7-2
  (fighters' order 9, `0x43033`) and 12-4 (big ship of class 0x15 without order, `0x43323`) still stop. Hatari :
  McAuliffe 2 (a build from series 2 mission 2) : the fight at the Fralthi, hits taken.
- **aff68** : one run at a time (`build/u68` shared : two runs overwrite each other's binary, false gaps).
- **Then : the fades of the cinematics and of the ending** (display only) : `fade_in_screen` (flight_game.s : 0xf1e8,
  fade_in_start from the scene's corner, the pace of fade_screen) for "Meanwhile..." (cine_play) and "The End"
  (en_credits : en_fadein) ; `en_fade_out` (ending.i : 0xee9b by hook_fade, A83C filled, 0xcc00) at the end of a
  cinematic (cine_end) and of the victory. aff68 unchanged (0 gap : its hook_fade restores the palette) ; Hatari
  VOLCN : the title brightening.
- **Then : the end of the campaign (NONMOD 203 gone)** : model `ending.py` (victory 0x3d7fc, defeat 0x3de42, credits
  0x3e189, the uniform 0x33479 ; the flight engine like attract.py) ; 68030 `ending.i` (en_victory, en_defeat,
  en_credits, en_uniform, en_3d760), `end_play` (flight_game.s : the medal, the ending, the credits, then the
  introduction again ; the uniform waits for a key, 10 s at most : en_key_hook) ; IMAGES.DAT : TITLE.VGA blocks 2
  and 5 ; state map 2B42 to 2B67, 1426, 62FA ; aff68 : ns compared as a byte (-1 : the end), ending_case. Found :
  random(3) is 0 to 3, the 4th pattern of the fighters reads the 6 bytes after the table (2B60). The victory's two
  locals never set : the pairs' first counter 4 on the game's path (read by check_end.py), zq then set before its
  use. Checked : aff68 SERIES=12 / 13 MISSION=3 LANDING=30 SERIES_END : the victory 291 images, the defeat 260, the
  credits 322 : 0 gap ; Hatari VOLEN / VOLED (`-DSTART_END`). Against the original (`check_end.py -v / -d` : the
  bench lands Enyo 1 as the last mission of series 12 / 13) : the same number of images (250 + 41, 260), but not
  the same pixels : the model starts from a new World (F_mission, 0x3f63c), not from the original's flight state
  (the wave's ships, the stars) ; compared by eye (SHOW=k) : the Tiger's Claw, the planet, the flash, the texts at
  the same places and images ; only the wave 0x12 / 0x13's ships differ (they depend on the pilots' records left
  by the game).
- **Then : the cinematics between two systems (`0x4847b`, NONMOD 206 gone)** : model `briefing.cinematic` (the
  objects' interpreter `0x47c2e` on the block in memory : the original's own memory in check_anim, World's blocks ;
  the pointers the model writes kept aside, m.cine_ptr : World's blocks lie beyond the first MB) ; 68030 `briefing.i`
  cine_start / cine_title_end / cine_end, cine_init / cine_objects / cine_object / cn_draw / cn_skip (the objects
  copied to cn_obj, their words in the PC's order : CRW / CWW), the scenes 50 to 59 in brief_step, `cine_play`
  (flight_game.s) after the medal ; IMAGES.DAT : MIDGAME.V00 to V03 blocks 0 to 6 (the objects and lines as they
  are) ; MISSION.DAT part 14 (converter -4, cv_rfile : 8 lists, c and v) ; state map 9E48 to 9E64, 3988 ; aff68
  SCRIPT moved to $E00000 (IMAGES.DAT 7.9 MB). The fade in of "Meanwhile..." and the fade out at the end : since the
  same day (below). Checked : `check_anim.py -c C:V` against the original, the 8
  cinematics : every line compared identical, the same number of images (the first line : the title's state, not
  compared) ; aff68 (`MISSION=0 LANDING=30 OFFICE=3008=c,300A=v`) the 8 : 0 gap ; Hatari VOLCN (`-DSTART_CINE`).
- **Then : the medal ceremony (`0x33511`, NONMOD 205 gone)** : model `briefing.medal` (scenes 6, 7, 8, 16 of
  `0x34b2e` mode 5, `$A`), 68030 `briefing.i` medal_start / medal_end / brief_decorations and the scenes in
  brief_step, `medal_play` (flight_game.s) after the office ; MISSION.DAT part 13 (converter -3 : BRIEFING.000 block
  2), IMAGES.DAT blocks 8 and 10 of BRIEFING.VGA ; state map : 1422, 976E, 140E, 1418. Found : the accessory of a
  close-up is min(165B, 1) (0x70a0), not max. Checked : `check_anim.py -m K` (new : the landing with 3006 = K)
  against the original, medals 0, 2, 3, 4 : every line compared identical (the first, scene 16, is the debriefing's
  state : not compared) ; aff68 (`OFFICE=3006=k`, new `C244b=` bytes) medals 0 to 4, with medals and ribbons, after
  the office, the Golden Sun a second time : 0 gap. VOLMD.PRG (`-DSTART_MEDAL`) : the ceremony at once.
- **Then (the same day) : order 9 (`0x43033`), the big ship of class 0x15 (`0x43323`)** : model and `ia.i` ; the
  model alone (40 missions, seeds 1 and 3, NAV 250) no longer stops anywhere. aff68 found a 68030 bug of the display
  (series 12 mission 3, turn 835 : a star of the scenery, image 33 at (-1, 2), missing on the screen) : `scf_out`
  (pilots.i) gave Z = 0 by `move.l (sp)+,d0`, which sets Z from d0 = y0 : an image partly outside on the left with
  its top on line 0 of the view was taken as wholly outside, neither drawn nor marked ; now `andi.b #$fb,ccr`. aff68
  NAV=250 seed 3 : 15 missions (Enyo to series 13) and the TrainSim 1 to 3 : 0 difference ; 12-3 to its end.
- **2026-11-01 : a ship in close-up (owner : "il ralentit quand un vaisseau est en très gros plan")** : `-DCLOSE_UP=t`
  (autotest, landing.i cu_place ; `CLOSE_D` : distance, default 60) : from turn t the player placed at each turn in
  front of the first ship, facing it : the view filled with it. Hatari's profile of that window : rt_copy 16 %, the
  ship's drawing dr_seg0 9.4 %, the erasure fill_bytes 5 % (idle 11 %). (1) `rt_copy` : the changed groups (most of
  them in a close-up) no longer save and restore registers : the palette (a6) and rt_tcd (a3) kept in registers, the
  surfaces, ox, oy in memory (rt_vbase... read per line) : 15.9 -> 12.7 %. (2) `dr_seg0` (scale_straight.i, a pixel on
  several columns and lines at 0 / 180 degrees) : the runs of 4 bytes or more written in longs (`SEG_FILL`, 8 bits ;
  `-DNO_SEG_FILL` : bytes) : the ST-RAM's bus is 16 bits, a byte costs a whole access : half the accesses on the
  machine ; Hatari 10.6 -> 7.4 %. (A first try copying the first line to the next ones did 3 x fewer instructions
  but read and wrote as many bytes : no gain.) Checks : scale_test.sh with straight angles (`S="SMIN SMAX 1"`,
  enlargement and reduction, 8 and 16 bits : 1 600 cases 0 gap ; a test that skips the longs : 16 cases), aff68 0,
  CHECK_TC / CHECK_RT / CHECK_VW 0 (fight, TrainSim ; the close-up : 479 copies, 0 ; the exit message of an
  AUTOTEST flight prints CHECK_VW's count too).

## 2026-11-02 : the saved games (0x38943, SAVEGAME.WLD)
- **Asked by the owner** ("il faut implementer la sauvegarde / chargement").
- **Format** : SAVEGAME.WLD in the player's GAMEDAT folder, the PC's format byte for byte (the slot's parts in the
  PC's order) : a game saved on the PC loads on the Falcon and back ; the file of GOG (8 empty slots) is used as it
  is ; missing or of another size : made again (written whole), like the original. The bytes the original leaves
  from its stack (after the name, the slots of a new file) : 0.
- **Model** `tools-py/wc/savegame.py` (new) : the file in m.savegame, the writes in m.save_writes ; the boxes
  (0x379c0 : the screen under kept) ; begin / load_answer / replace_answer / name_start / name_keys / load / save ;
  barracks.py : the slots used and their texts from the file, `scene`, `slot_end`, click -> ("slot", k), FIRST
  ("Load a game first." for "Mission Hangar" and "Return to the Bar" without a game). What the original keeps in
  its far heap or on its stack is in the DGROUP : the texts "Awaken X." (F800, 0x19 bytes each : 24 characters at
  most), the name (F8C8), the box's text (F8E0) ; the box's context and descriptor : the pause's (FD80, FDA0).
- **68030** `src/savegame.i` (new ; sg_open, sg_slot_texts, sg_box / sg_window / sg_text / sg_close, sg_begin,
  sg_load_answer, sg_load, sg_replace_answer, sg_name_start, sg_name_key, sg_save ; the parts copied through
  disp_map) ; `barracks.i` : bk_scene, br_slot_end, barracks_click -> BR_SLOT (br_zone), BR_FIRST ; the line editor
  of the TrainSim's name made general (`trainsim.i` le_start : from the field's text, n characters, mode 1 upper
  case / 2 digits ; le_key -> 0, 1 Enter, 2 Escape ; ts_edit_start / ts_ne_key use them). `flight_game.s` :
  sg_read / sg_write (GEMDOS : Fopen, Fread ; Fopen, Fseek, Fwrite ; missing : Fcreate, GAMEDAT : Dcreate), barracks_play reads the
  file (and writes it when made again), br_action (scene_play's results 0-1 : the boxes, their keys, Y / N, the
  name until Enter or Escape, "Loading Game..." 1 s, a key or a click after "Load a game first.", the error 20
  ticks then a key) ; the title menu : three buttons when a slot is used, "Continue Campaign" -> the barracks (no
  game loaded : load one, or save the one loaded).
- **Not like the original** : a game of the Secret Missions (C282 not 0 : saved by the PC) is not loaded ("Error:
  Game %d not loaded." : the original's text ; the Secret Missions are not ported, 9A8A stays 0).
- **Checked** : `check_save.py` against the original (bench) : 9 actions (save in an empty slot, load no / yes
  after the DGROUP changed, replace no / yes with Backspace, Escape, an empty even zone, without a game, "Mission
  Hangar" without a game) : every box identical to the pixel, the scene after, the slots written, the DGROUP after
  the load ; aff68 `SAVE=1` (the file made again, each key of the names, loads, the Secret Missions refused, the
  menu's test) 0 gap ; BARRACKS, MENU (Continue Campaign by C and by a click), NEW_CAMPAIGN, BAR : 0 gap. Hatari :
  `VOLSV.PRG` (the barracks, the mouse on slot 0's "Save" : Return, TEST, Return : the bunk taken, the file
  written), `VOLLD.PRG` (on "Awaken" : Return, Y, "Loading Game...") ; VOL.PRG with the intro skipped : the menu's
  three buttons, C -> the barracks.

## 2026-11-02 : "View your medals" in the barracks (0x38be4)
- **Asked by the owner** ("ok faisons le view your medals"). The dress uniform of the end of the campaign (0x33479,
  already ported : ending.uniform, ending.i en_uniform), from the barracks' zone 19 with a game (without one :
  "Load a game first."), the double click's delay kept like the killboard's.
- **Model** barracks.py : click -> VIEW_MEDALS, `medals_start` (0x3601a, the delay, 0x542b's scene : the screen
  from line 24, the uniform until its key), `medals_end` (the time, the screen filled, the whole screen and scene
  again, the scene, a step). **68030** barracks.i `br_medals_start` / `br_medals_end`, barracks_click -> BR_MEDALS
  (2) ; flight_game.s br_action : the uniform until a key or a click.
- **Checked** : `check_medals.py` against the original : the scene and the subtitle identical to the pixel (the
  bench's screen afterwards : black at the top, the uniform, the subtitle : like the Falcon's) ; aff68 SAVE (shown,
  too soon, again) and BARRACKS 0 gap ; Hatari `VOLME.PRG` (the barracks, the mouse on "View your medals" :
  Return, the uniform, a key, the barracks).

## 2026-11-02 : the last keys of the flight (NONMOD 101 for F12, 102, 105, 106)
- **Asked by the owner** (the branches a player can reach by a key). Model ia.F_6347 (and world `_62cf`, `_62af`
  with a text) ; 68030 loop.i : F12 (hook_freeze : flight_game.s `freeze_wait`, the time frozen given back like
  the pause), Ctrl + / - (lp_61db : the message of 0x61db with one digit), L, Ctrl V (disp_62af's text pz_text :
  the version in VERSION_TEXT F8E0 ; [A8] read in the PC's order : not in the map).
- **F12 on the Falcon : Help** (no F11 / F12 on the Atari's keyboard ; inputs.i pc_atari : PC code $58 -> Help).
- Found on the way : `radio_2372e` modifies d3 and a0 (lp_61db keeps them).
- **Checked** : `check_ia.py -q -s scripts/campaign.txt -r "...l...,ctrl-equal,ctrl--,-,ctrl-v+space"` : 0x6347 and
  0x6b06 0 gap (bench.py : key name "equal" for '=', the '+' of -r being a separator ; F12 : the bench's DOS input
  does not give F9, the game stays frozen : not compared) ; the box of Ctrl V : the model's pixels identical to the
  bench's (100, 40)-(220, 60) ; aff68 (`KEYS=...` campaign, L, Ctrl = / -, keypad + / -, Ctrl V, F12) 0 gap ; Hatari :
  Help freezes the flight (images unchanged until F9). Seen in passing : F9 (the chase view of the next ship) in a
  test starting the mission at once (-DSTART_MISSION) shows the attract demo's objects left in memory (a variant
  of test, not the game : not changed).
- **Left** : NONMOD 101 for the other campaign keys the model does not know, 100 (view 8), 107 (debugging keys) ;
  D (the damage screen, 0x24c6d(0, 2)) and the "same mode" of G and T still do nothing.

## 2026-11-02 : the damage report (D), the next gun (G), the next target (T)
- **Asked by the owner** ("fais les trois"). Model : instruments.py `F_25100`, `F_2523f` (screens : mode 2), `F_24022` ;
  ia.py `F_24e80`, `F_24f0c`, `F_24f77` ; radio.F_24c6d : mode 2 no longer skipped, the same mode : 1 G / W, 2, 3. 68030 :
  instruments.i `dmg_25100`, `dmg_2523f`, `tgt_24022` ; combat.i `gun_24e80`, `gun_24f0c`, `F_24f77` ; radio.i F_24c6d.
  State map : 92A (the parts' places), 94E (the systems' names), 969 (the levels' names), 8DE8, 8DEA, 8DEC / 8DEE,
  8DF2 / 8DF4 (words).
- **Checked** : `check_pc.py -k "...:d,...:dmgSL..." gratha 760 1 24bba` (new : `N:dmgSL`, a system damaged at step N) :
  674 turns, the damage report with its cycle (31 parts drawn, 14 given back, 36 lines), G, W, T : 0 gap against the
  original ; `check_ia.py -g -q -r "...g..." gratha 230 1 24f77` (4 calls) and `-s scripts/campaign.txt -r "...t..." 200 1
  24022` (5 calls, the wingman in view) : 0 gap against the original ; aff68 (new :
  `DMG="t:sl,..."`) 420 turns with D, G, W, T and damage : 0 difference ; Hatari (a campaign flight) : D "DAMAGE
  REPORT / NO INTERNAL DAMAGE", G the weapons, T the targetting.

## 2026-11-02 : eliminating the last branches not modelled (owner : "eliminons tout ce qui reste")
- **Batch 1, the flight's keys and view 8.** View 8 = F5 / F9 on a capital ship (type 13 : `0x2a1bd(4)` -> 8) :
  `0x2a5b6` (the camera's axes : right = 6600's, top = - its front, front = its top ; still), `0x29a1d` (each step :
  pos(6600) - front x C98, plus the camera's speed if not zero), `0x5fce` (its keys, called by `0x6347` each step :
  Return 6609 = 0x29 and 6600 - 1, Insert the axes reset, Home / End C98 -/+ 0x3200, arrows pitch / yaw 7). Model
  ia.F_5fce, ia.F_2988d, mission.F_2a1bd ; 68030 loop.i F_5fce, mission.i .v8, combat.i .c8 ; state map C98. View 5
  is only reachable by the attract demo's camera script (not used) : not done. NONMOD 101 (the campaign keys : all of
  them handled, checked by aff68 with every key) and 107 (the original's debugging keys, B6 : its command line's
  option) : nothing ; 222 (N, the navigation screen damaged) : the noise and the message (0x222fa) like 0x24c6d.
  Checked : check_ia (campaign, F9 on the Tiger's Claw, the keys of view 8) 6347 / 2988d / 2a1bd 0 gap ; aff68 0
  difference (the random keys of aff68's script press Return : 6600 then goes below 0, the camera reads memory
  before the objects' arrays : not comparable, the original reads garbage there too).
- **Batch 2, the radio, the map, the orders 1 and 7, the debugging displays.** 221 (the radio closed when not open :
  the original stops with "!stop", 0x4e65) : nothing ; 222 (return to base, role 9) : 0x463c0 (ia.F_463c0, F_463c0
  in combat.i) ; 223 (a message beyond 12) : nothing, like the original's switch ; 230 (the map without a point to
  select, 0x32f39) : the map shown until a key or a click, 20 ticks, the end (map_play) ; 129 (0x319f2 with the map's
  scale, 1114 : cleared just before the only call) : the scale (0x319c3) ; NONMOD 7 : order 1 (0x42b7e, the escort of
  the ship of record D3E6 : 0x42afd mode 1, 0x42b50 mode 5) and order 7 (0x42ad1, already modelled, not dispatched)
  ; 71 ([BE] : the original's debugging texts) and 88 (the left screen's mode 8 : "INFO DISPLAY", 0x439b0) : only set
  by the debugging keys (B6) : removed. check_ia : new `SET="N:addr=value,..."` (a word of the DGROUP written at
  step N ; aff68 : the same at turn t), the flash of a jump (0x3028b, [7A5E]) recorded at its site ; orders 1 and 7
  forced on the TrainSim's enemy and on the wingman of Enyo 1 : 0x4310f 0 gap (246 to 1 200 calls) ; aff68 0
  difference.
- **Batch 3, the geometry, the cockpit, the views.** A zero vector (32, 84, 85, 110-112 : an object exactly on the
  camera) : 0x27262 writes neither the azimuth nor the elevation, its callers read uninitialised variables : here
  0 and 0 (p_spherical, model's callers). 60 (a fireball for a big ship without a free object) : the ship itself, its
  images freed (0x70c4). 91 (the decision of a type 1, dormant, ship) : 0x434cf, like the original's table (0x2b06b
  calls it itself). 72, 135 (a letter of "Get Ready", the launch tube, outside the view : the original's rectangle
  not written) : 0 / nothing. 94, 131 (view 5 : only the attract demo's camera script could set it, it does not)
  and 201 (another command of that script) : nothing. 80 (the repair message's format) : each %s the name, the
  other % as they are, 79 characters. **The cracks of the cockpit (0x247fe, 92, 93)** : a hit of more than 1 on
  the player (campaign, the cockpit's view) : one of 4 cracks at random (8CB2 + 2 si, once each) : without the
  animation's block (COCKPIT.VGA 5 at [763], the EMS list 2D5E : the Falcon loads it on the 68040 / 68060 with the
  hands) drawn at once (0x245c7 : what we called "four fixed lights") ; with it, 8 images, the crack drawn at the
  third (0x24660, in the hands' buffer too) ; the block freed when no animation runs (as the original : at the
  first frame, so in practice the cracks are drawn at once). The port called 0x247fe as a display without
  handler : the cracks were missing. 95 : a dead label. 101, 125 (another cockpit loaded : 0x3f459 first), 102 (a
  radio message in progress : stopped, 0x26004), 103 : dead, 105, 126 (view 5 of the cockpit : like 4 without its
  frame ; 7 in the logic : the pod, geometry 0 ; beyond 7 : nothing), 123, 140 ([7680] : the images in EMS pages :
  not on the Falcon). State map : 8D8C. Checked : aff68 1 480 turns of the campaign with NAV (2 cracks, the death,
  the funeral) 0 difference ; check_pc 24bba (campaign, nav points) 0 gap.
- **Batch 4, the clipped line (62).** TM.DRV's line (entry 14, 0x3a12) with an end outside the window takes its
  clipped path (0x3ce7) : the top and the sides cut by 16-bit mul / div, the Bresenham accumulator carried on from
  the cut point, the step limits of the original. Model pilots._line_clipped, 68030 pilots.i line_clipped.
  Checked : the model against the original driver run in Unicorn (15 000 random segments, 0 different), the
  68030 against the model (3 000 segments, 0 different).
- **Batch 5, the texts, the briefing, the guards.** 63 : the new line at the bottom of a text area (0xd955) makes
  the area scroll (0xd996 : each line from y0 + h copied to y - h by TM entry 1, then the lines from y1 - h + 1
  filled with colour 2 by 0x10a00 / entry 2, h - 1 of them : the last line, y1, not cleared, like the original ;
  its variables 80DA / 80DC ; y kept) : wctext.scroll, text.i tx_scroll. 64 : the justified paragraph (0xd72f,
  alignment other than 0 to 2 : not the last line nor one too wide) : the spaces at the start and the first word
  as they are, then the room left shared between the next spaces (quotient 80F2, one pixel more for the first
  ones, remainder 80F1) : wctext.justified, txt_paragraph .jus. 138 : `$W k` (0x355e4) the string
  [986A + 2 k] ('0' + n : 98CA + 2 n, the name of pilot n). 139 : the dispatcher's tables (0x34b2e) : scenes 18,
  19, 31 to 49 without preparation (the previous scene goes on), the animation's default (and before any scene)
  the close-up's ; other scenes : nothing drawn before their animation. None of 138 / 139 is used by the Vega
  campaign's lines. Checked : `check_text.py` (new : the original called in the bench against the model, the
  68030 against the model ; random areas, texts, alignments, colours) : scroll and paragraph 0 different ;
  check_anim 19 / 19 lines ; aff68 `BRIEFING=1` (Enyo 1 and other series) 0 difference.
- **The guards** : what is left is not a branch of the game. New macros (ia.i) : `DATAERR n` ("Data error n" :
  the files are not those expected) for 100, 120, 128, 133, 143 (a block, a mission, a cockpit, a class missing
  from the data) and 202, 210 (the eulogies' file, the bar's conversations of another campaign : [9D90] <> 0,
  never with the Vega campaign) ; `INTERR n` ("Internal error n" : the port itself) for 60 (a segment the port
  does not map), 61, 107 (a block missing from images.bin), 200 (the displays' hash table). The exit message
  (flight_game.s) tells them apart (bits 14 / 13 of nm_code). NONMOD stays only in iat.s (the TrainSim's
  test build, 207 : routines not included there).

## 2026-11-03 : the joystick (owner : "Met en place le joystick")
- The original reads a PC analog stick (game port 0x201, `0xab1c` ; calibration J, `76E0` / `76EC` / `76F0`,
  values `76FA` / `76FC`, buttons `76FE`) : in the menus it moves the cursor (`0xd015`), in flight it gives
  class 6 events to `0x5aed` (p_joystick : axes C9 / CB, buttons CD : 1 fire, 2 roll and set speed, both
  missile). An Atari stick is digital : its full travel at once would be a jump to the end notch. Chosen :
  the joystick of port 1 (IKBD packets, `joy1` of ikbd.i, the mouse on port 0 kept) as the joypad already
  is : held keys (inputs.i `ent_joy`, ORed into the joypad's state at each step and at each VBL) :
  directions = arrows (the keyboard's stick, notch by notch), fire = Space. ikbd.i (the kit's base) unchanged.
  The class 6 path (and the hands that come with a stick, analysis.md) stays possible later.
- Checked : `VOLJS.PRG` (`-DJOY_SIM` : port 1's state simulated by clock50, left, fire, up + right ; `$3e0`
  for scripts/memtrace.sh) : the pad's state, then the logic's key (6609 = $4B, $39) and the stick (C3AC down
  to -9, 6609 = $39 for fire) ; `VOLJ0.PRG` its control : the images differ (the ship turns towards the
  Tiger's Claw ; `compare_png.py` takes two folders : given two files it compares nothing and says 0). Found on
  the way : ent_pad indexed `ent_vk` by `d2.w` after a `move.b` (the caller's high byte : the joypad's keys
  written outside ent_vk, lost) : `d2` cleared. To check on the machine : hardware-tests F2b, V16 again.

## 2026-11-03 : the sound without an MT-32 (owner : "Ok pour la musique") : survey
- The original's other drivers : `STRAX.DRV` block 1 AdLib (3 838 bytes ; entries at 2 : 0x27e, 0x284, 0x2e1,
  0xd49, 0x6b5, 0xac6, 0x9dd, 0xc16, 0x2d3), block 2 PC speaker (1 231) ; the AdLib timbres : `WINGLDR.TIM` block 1
  (3 793 bytes). GOG's `WINGCMDR.CFG` ("v a904 z") plays the AdLib : that is the reference most players know.
- The bench records the AdLib's writes (`bench.opl` : tick, register, value ; 388h / 389h). Introduction, 1 800
  ticks : 36 212 writes (from tick 49) ; register 1 = 0x20 (waveform select on), 8 = 0, BD = 0 (no rhythm mode) :
  **an OPL2 in its plainest use**, 9 melodic FM channels, 2 operators each, waveforms 0-3. 22.8 writes per tick
  on average, 201 at most ; A0 / B0 (frequency, key) 30 269 of them, 26 068 writes repeat the register's
  value (the driver rewrites every channel's frequency at each tick : vibrato / glide, to see).
- Direction proposed : the AdLib driver modelled (Python, checked against the bench's writes : 0 gap expected),
  ported to the 68030 (light : the writes go to the DSP) ; the OPL2 synthesised by the DSP (9 channels x 2
  operators, envelopes, waveforms, AM / vibrato, feedback) at 24 585 Hz (the codec's 25.175 MHz / 256 / 4) into the
  DAC through the matrix, in the same DSP program as the geometry (the synthesis in the SSI's interrupt, the
  geometry in the foreground : ~6 % of the DSP in a fight). The TT (no DSP) : later.

## 2026-11-03 : the AdLib driver (model ; owner : "Ok lance")
- **The driver** (STRAX.DRV block 1, `tools-py/wc/adlib.py`) : entries at 2 as the Roland one's (2 start : the
  timbres of WINGLDR.TIM block 1, a count then 79 records of 48 bytes, 3 silence, 4 the 60 Hz interrupt, 5 note, 6
  control, 7 bend, 8 program, 9 the port). Its state in its own block (variables and tables, offsets 0x28-0x231 :
  the header of adlib.py). 9 voices (6 in the rhythm mode) in two circular lists (heads 11 free, 12 in use) : a
  note on takes the first free voice, else the oldest in use (not for a layer, the timbre's +26 : the next
  record too) ; off : the voice of the same note, channel and timbre goes back to the free list. A timbre is
  loaded into its voice only when the voice changes channel or timbre. Pitch = (note << 8) + fraction : the
  key-tracked note (+27), the bend (range +E), a 4-segment pitch envelope (+12 start, +14-23 rate / target ; the
  release segment runs on after the note off), the vibrato (a triangle : speed +10, depth +11, the mod wheel x
  +F) and the detune (+24) ; to a block and F-number through 13 F-numbers interpolated (0x60d). The volume (CC 7)
  scales the carrier's level with the velocity (+C, +D the sensitivities). The 60 Hz interrupt advances the
  envelopes and the vibrato and rewrites A0 / B0 of each voice that changed or is detuned (the writes that repeat).
  Quirks kept : the programs' table filled with the timbres' count at the start (ax as the write routine leaves
  it), channel 10's controllers also sent to 11-26, the x86's 16-bit products and remainders.
- **The game's side with the AdLib** (772C = 2, the only card tests of the sound's segment besides 0 / 1 / 3) :
  after the driver's start (0xc4ae) channels 10-26 get a drum timbre each (programs 0x80, 0x72...
  `music.ADLIB_DRUMS`) ; a note of channel 10 is played on channel [7967 + n], note [79B4 + n] (0x3bbba,
  0x3bc25 ; the tables in the DGROUP of WC.EXE). The timbres : one rhythm one (program 44, the bass drum ; the
  rhythm mode, BD), one layer (program 127) ; the drums of the pieces are melodic voices.
- **Checked** : `check_adlib.py` (each call into the driver from outside it replayed on the model : the OPL's writes
  and the driver's block compared after each) : introduction and demo 9 000 ticks (16 925 events, 193 250
  writes), campaign 20 000 (33 609, 412 373), TrainSim 6 000 (7 470, 108 267) : **0 gap** ; `check_music.py -a`
  (the game's calls into the driver, music.py's `m.calls`) : the same runs, **0 gap**, the drums of the start
  too ; the Roland's (`-6`) unchanged. The game's runs leave branches of the driver unreached (the rhythm mode,
  the layer : no piece nor sound effect of these runs uses programs 44 / 127) : `test_adlib.py` runs the driver
  itself alone in Unicorn against the model, random calls over all the timbres (and a directed rhythm mode, in
  and out) : 5 x 50 000 calls, **0 gap** ; unreachable with these timbres : the rhythm voices 7-10, the level's
  clamps, a bend on a voice without a timbre.

## 2026-11-04 : the AdLib driver on the 68030 (owner : "Ok")
- `src/adlib.i` : the driver of adlib.py, routine by routine (`ad_note`, `ad_ctl`, `ad_bend`, `ad_prog`, `ad_silence`,
  `ad_tick`, `ad_start`). Its state : the driver's first `CV_ADLIB` (0x2E2) bytes in the PC's byte order (words
  little-endian, `ad_rdw` / `ad_wrw`) : compared byte for byte with the original's block ; 0x2E2 because a voice
  without a channel (CHAN FF) reads its bend at E1 + 2 x FF (0x2DF, in the driver's code). The timbres : named by
  segments as on the PC (the start's : `AD_TSEG` = 0x2000, read from [2A]) ; a segment outside the records (the
  programs' first value : the count, 0x4F, the PC's low memory 0x4F1) reads zeros (`ad_zero`). The OPL's writes :
  the ring `ad_buf` (register << 8 | value ; nobody reads it yet : the synthesis to come).
- MUSIC.DAT : after the start's messages, the AdLib's data (its offset : the header's long after the messages') :
  STRAX.DRV block 1's first 0x2E2 bytes, then WINGLDR.TIM block 1 (make_music.py, convert.i `cv_music` ;
  `CV_ADLIB` from make_music.ADLIB_STATE through convtab.i). conv_test : MUSIC.DAT identical (STATE.DAT : the view
  vectors, 2026-10-31, as before).
- music.i : 772C = 2 sends the driver's calls to adlib.i (mu_note / mu_ctl / mu_bend / mu_prog ; mu_c622's entry 3 :
  ad_silence) ; the drums of channel 10 through MU_DRUMCH / MU_DRUMN (7967 / 79B4 : WC.EXE's DGROUP, constant).
  sound.i (`-DADLIB`, VOLAD.PRG) : 772C = 2, `snd_adlib` (ad_start, the drums' programs of 0xc4ae), no MT-32
  start ; Timer A : ad_tick then mu_c129 (the original's order : the driver's interrupt first, measured on the
  bench).
- **Checked** : `test_adlib.py -6` (the original driver, the model, the 68030 : random calls) 20 000 + 5 x 50 000 +
  30 000 calls, **0 gap** ; `check_music.py -a -6` (music.i and adlib.i on the 68030 against the original's OPL
  writes and the driver's block, the driver's interrupt an event of its own) : introduction 9 000 ticks (18 380
  events), campaign 20 000 (40 197), TrainSim 6 000 (11 962), **0 gap** ; the Roland's `-6` unchanged ; VOLAD.PRG
  in Hatari : the introduction runs (silent).

## 2026-11-04 : the OPL2's synthesis, model (owner : "Vas y")
- `tools-py/wc/opl2.py` : the OPL2 as the AdLib driver uses it (9 melodic channels, waveforms 0-3 ; no rhythm mode),
  written from the chip's behaviour, tables from their formulas ; one code at the chip's rate (49 716 Hz) and at
  the codec's (24 585 Hz : the chip's steps still run, the sound computed once per output sample). `opl2.py test` :
  frequency, peak, a release's duration, FM, feedback : self-tests only.
- **Choice of the rate : 24 585 Hz.** The introduction rendered at both rates (shots/opl/) : owner, by ear : "Sons tres
  comparables entre les 2 WAVs" ; same RMS (2 364 / 2 362), 0.1 % of the energy above 12.3 kHz.
- **Not checked yet** : against a reference (Nuked-OPL3 : compiling it was refused by the session's safety check, to
  ask the owner ; or GOG's DOSBox, by ear and spectra). Nuked-OPL3 (LGPL) was read to write the envelope : its structure
  and constant tables are close to it, to keep in mind before publishing under MIT. No DSP code yet.

## 2026-11-04 : the OPL2 against a reference, the lighter synthesis (owner : "Tu peux compiler. Et lance l'allegement")
- **Reference** : Nuked-OPL3 (LGPL), compiled in `tools/nuked-opl3/` (gitignored, a test tool, never in the repository
  nor the program). `check_opl2.py WRITES.pkl [FIRST [LAST]]` : opl2.py (exact mode, chip's rate) against it :
  introduction, ticks 49-1800 : **1 450 878 samples, 0 different**. Two traps of the comparison : OPL3_GenerateStream's
  resampler lags the chip by one step (OPL3_Generate instead) ; the reference's channels 6-8 sound one sample later
  (their carriers, slots 15-17, after its mix). Only the introduction's writes so far ; no rhythm mode in opl2.py.
- **`opl2.Light(rate, eg_every)`** : for the DSP. Per sample and operator : phase (24 bits), a table of 1 024 words per
  waveform, a multiplication by the gain. Every EG_EVERY samples : envelopes (means of the chip's increments, 64
  rates), tremolo, vibrato, key ons, gain, increment. Against opl2.py at 24 585 Hz, introduction (differences by band,
  0-12 kHz ; correlation at the best shift) : EG_EVERY 8 : at most 0.6 dB, 0.989 ; 16 : 1.0 dB, 0.982 ; 32 : 1.8 dB, 0.959 ;
  64 : 6.6 dB. Its cost on the DSP : not measured yet (estimate : ~350-400 instructions per sample of ~650).

## 2026-11-05 : the OPL2 on the DSP, a first program (owner : "Ok pour n=16")
- `src/opl.a56` : opl2.Light with EG_EVERY = 16, to the bit : a block of 16 samples in one go (the envelopes' update, then
  the samples ; one kernel for all, no shortcut : a constant cost) ; everything a write changes is taken at the next
  block ; the model likewise. Polled host port, no codec, no geometry yet : a prototype. The tables (formulas only, nothing
  of the game) through the host port. Memory : on the Falcon external Y:n is P:n below $4000, Y:$4000 is Y:0 again
  (tables at Y:$4000 overwrote the code) : tables from Y:$1000. The DSP56001 has no immediate AND ; REP / DO with 0 repeat
  65536 times (hence tables and masks rather than shifts by a variable).
- **Checked** : `scripts/opl_test.sh` (`OPLT.PRG`, `test_opl.py`) : the introduction, **717 472 samples, 0 different** from
  the model. **Load in Hatari : 53.4 %** (1 067 ticks of 200 Hz for 10 s of sound), the estimate was 350-400 instructions of 650.
- **The risk** : on the geometry the real DSP took about 2 x Hatari's time (77.5 us against 38.5, hardware-tests V23) : its
  external memory. Here the kernel is in internal P with its state in internal X, Y, but the waves and the envelopes' update
  are external. Next : the machine's figure (V34), before the codec's output and the sharing with the geometry.

## 2026-11-05 : the AdLib to the DAC, in the game without the geometry (owner : "Continue sur la sortie audio")
- `src/opl.a56`, command 5 : the DSP plays : SSI (16-bit words, left, right ; fast interrupt, r7, ring of 64 words at X:$C0 : 2
  blocks ; the settings of beast-falcon's sound.a56, seen on the machine), writes through the host port (fast interrupt, r6,
  ring of 1024 words at X:$1000), at most 8 decoded before a block (a burst of 201 : ~16 ms late at worst), a block as soon
  as the ring has room. r6, r7 reserved : the envelopes' update moved to r0, r4. Trap : AND leaves the extension of a
  subtraction's sign (a test always "less" : one block, then silence).
- `src/sound.i` (`-DADLIB`, VOLAD.PRG : no geometry) : `snd_opl_start` (matrix to the DAC at 24 585 Hz, Dsp_ExecBoot, the
  program, the tables : `opl_tab.bin`, formulas only), `snd_opl_send` (ad_buf to the DSP, from Timer A, after ad_tick and
  mu_c129), `snd_opl_stop` (word -1 : silence ; the matrix given back). No MT-32's start.
- **Checked in Hatari only** (`scripts/sound.sh`, shots/opl/volad.wav, volaf.wav) : VOLAD's introduction : the 6 strongest lines
  above 100 Hz identical to the model's (116, 194, 292, 438, 656, 874 Hz), the same constant gap at 2-10 s and 12-20 s (3.61-3.62 s :
  the tempo), envelope correlation 0.87 and 0.82 ; **not explained** : the section 20-27 s does not align (0.55 ; the
  sound effects follow the frames, which differ from the bench's : a hypothesis, not checked). A flight (`-DADLIB
  -DSTART_MISSION=1`) runs, sound recorded ; Esc : back to the desktop. Not done : the machine (hardware-tests V34, V35), the
  sharing with the geometry : VOL.PRG stays on the MT-32, silent without it.
- Owner, VOLAD.PRG in a Hatari window, by ear : "musique ok" (2026-11-05). The envelope's gap at 20-27 s stays unexplained by measure.

## 2026-11-05 : the choice of the sound at the start (owner : "un choix utilisateur ... sur l'ecran detection machine")
- `-DSND_MENU` (VOL.PRG = the game ; implies ADLIB) : `screen_sound` (hardware.i), on the screen of the machine, after the data :
  1 no sound, 2 DSP AdLib emulation (hidden on a machine without the DSP), 3 MT-32 over MIDI -> `snd_card` (772C ; `snd_off` for 1).
  **Without a key, 10 s : 2 on a Falcon, else 1** (my choice, to confirm : scripts and players without a keyboard do not hang ; most
  have no MT-32). The other variants as before : no choice, no wait, MT-32 (VOLAD : AdLib).
- **The DSP** : with 2 the geometry is not loaded (`dsp_geom` off : the 68030's projection, the CT60's path), so no sharing to write :
  on the machine the DSP's projection only saved ~2 ms per turn of ~61 (hardware-tests V23, kit 21:39). The sharing stays possible
  if V34 leaves room.
- **Checked in Hatari** (real time, keys by the command FIFO ; `snd_card` read in memory, the matrix, the DSP's PC) : 1 : 0, 0001 / 0000,
  geom ; 2 : 2, 0091 / 2000, opl ; 3 : 1, 0001 / 0000, geom ; another key ignored, then the time : 2 ; no key : 2. Not on the machine.

## 2026-11-06 : one behaviour for Esc, Alt X to quit (owner : "saut des cinematiques ... en cours de jeu faire ce que faisait l'original")
- **The original, measured on the bench** (WC.EXE, the key sent in each situation) : Esc does nothing on the title menu, in the bar, in the
  barracks. In a flight (0x68d1) : TrainSim (3077 <> 0) : -1, AE = 5, then lost : its end ; campaign : the radio's menu closed if it is open
  (0x22029(1) = 4 : 0x10fa:0x2f, as key C), else nothing : **ia.py and loop.i were wrong**, ending any flight (never tested with Esc in the campaign).
  Scenes : skipped, as before. **Alt X** (int 8, 0xe769 : flag 0x22, polled at 0xe969) : back to DOS at once, in the three situations tried (menu, bar, flight).
- **The port** : the same (the campaign's Esc under `ifnd AUTOTEST` : the test variants end by it) ; Alt X : `quit_poll` (`-DQUIT_KEY`, set with PRE_VIDEO),
  from vsync, kb_next and fly's loop : the stack of main, `main_output`. A normal exit has no message and no wait ("Exit to DOS", Alt X).
  The forced TrainSim of a new campaign : Esc as lost. Outside a campaign a TrainSim's end no longer quits : from the bar, the bar ; from the menu's
  keys 1-4 (ours) : `.restart`.
- **Still missing (the owner told)** : the TrainSim from the bar has no choice of the enemy, no "SORRY" nor high scores (original : SORRY, a key, high
  scores, a key, the bar).
- **Checked** : `check_ia.py -s campaign.txt -r "60:esc,120:c,140:esc,170:esc" 200` : F_6347 200 calls, 0 gap ; `KEYS=... aff68.py c 200` : 0 differences ;
  `TURNS=200 ia68_test.sh 1 24` : 402 steps, 0 gap. `scripts/keyhold.sh` (real presses, Hatari) : menu : Esc nothing, Alt X the desktop ; bar : Esc nothing ;
  bar, TrainSim, Esc : the bar ; campaign : Esc nothing, C the menu, Esc closed, Alt X the desktop, no message ; VOLAC : still ends by Esc. Not on the machine.

## 2026-11-06 : the TrainSim asked at the bar (owner : "terminons le trainsim")
- The same function as a new campaign's (0x419ee), without 3004 : `new_campaign` with `nc_bar` : stage 0 and score 0 ; the choice of the enemy (0x415d2 : `ts_sel_*`, trainsim.i,
  a scene_play : the TrainSim's cockpit, "SELECT ENEMY" (31B3), the ships : files 0x1F-0x22 block 1, images 0 and 2 ; zones : image 0's rectangle ; Esc : back to the bar,
  `scene_esc`) ; the stages, "Victory", "Game Over" as before ; the end (0x4120e without 3004) : `ts_score_text`, the place ("YOU HAVE SCORE NUMBER", 3113) or "SORRY" (3157),
  until a key or a click, then the high scores until a key, the bar. 0x419ee calls 0x412d2 before the choice : its table does not show in the bench (the click's release ends it at
  once) : not reproduced. Python model : none for these two screens : compared to the original's screens directly.
- **A bug of every flight** : the loop's end (0x6e29, 0x6f12 : 0x3e9f7) resets the colours of the lights and of the view's background ; the port did not (`fly`) : after a hit, the radar's
  lights stayed red on the next screens.
- **Checked** (held keys, the real path : menu, new campaign, name, high scores, bar, TrainSim) against the bench's screens : the choice : 77 pixels, the cursor's two places (the test
  puts the mouse on the ship) ; the zones : (48, 29, 85, 69), (48, 69, 103, 109), (217, 29, 272, 68), (220, 69, 272, 109) as the original's ; "SORRY" : 61 pixels, the score's digits
  (2010 / 2070) ; Esc on the choice : the bar ; Esc in flight : "Game Over", "SORRY", scores, the bar ; `NEW_CAMPAIGN=1 aff68.py` 0 gap ; ia68_test 24 0 gap. Not compared : the wall's
  score (the port's, since 2026-10-28) stays above "SORRY" and the name entry, where the original has it in the view. Only the first enemy flown ; the other three : the same code. Not on the machine.

## 2026-11-06 : a 4 MB version ? An evaluation (owner : "evaluons la possibilite d'une version 4Mo")
- **Today** : refused by the TOS (Hatari, `MEMSIZE=4`, EmuTOS) : the program is 11.1 MB : code and data 248 KB ; BSS 11 124 KB : images_bin 7 871, the converter ~1 600 (cv_*, first start only),
  the rest ~1 650 (data_mission 556, music_bin 217, fac_table 128, state, payload, heap_far 64 each, screen_idx, view_idx, disp_shadow, tmn_clean 62.5 each...). The screen : 128 KB more.
- **Budget** : 4 096 KB less the TOS (assumed ~350 KB : **not measured on a real 4 MB machine**) : ~3 750 KB ; less the fixed part ~2 030 KB : **~1 700 KB for the images**, ~2 000 KB after easy savings (music by piece ~170, payload 64, tmn_clean 62).
- **Need, by file** (IMAGES.DAT) : a flight at worst, estimated with whole files : cockpit 266 + COCKPIT.VGA 120 + OBJECTS.VGA 148 + fonts, planets, tables ~70 + 4 to 5 SHIPTYPE ~350 + ~6 SHIP files ~175 each ~1 050 : **~2 000 KB**. Scenes : briefing + faces ~1 300 KB,
  take-off 680, title 650 : they fit.
- **Measured** (`tools-py/wc/image_usage.py`, the 40 missions, 900 turns of aff68's quiet flight, arrivals forced) : blocks really read : median 280 KB, at most 728 KB (7_2). **A lower bound only** : no fight, few ships near ; it says a cache by block needs far less than whole files, not the peak.
- **The way** : (1) the images loaded by block on demand : a miss in `image_addr` / `far_addr` (`hdl_table`) reads the block (Fseek, Fread in WCDATA\IMAGES.DAT), least recently used out, fonts and the blocks in use pinned, a preload at each scene's start to avoid reads in flight ; (2) the converter streaming
  IMAGES.DAT, its buffers allocated at the first start only ; (3) -DNO_... none : one program, the cache sized by the free memory. Checked by aff68 and the bench with a small cache (stress) : 0 differences expected.
- **Risks** : pointers kept across a miss (to find : stress) ; a read in flight (5 KB block, seek : a hiccup ; to measure on the machine) ; the real free memory (TOS, accessories) ; the first start's conversion on 4 MB. Nothing built yet.

## 2026-11-06 : the 4 MB version (owner : "lance maintenant, je n'ai pas de falcon 4mo donc on fera tester par d'autres")
- **One program** : `VOL.PRG` chooses at its start (`datafiles.i`, `images_mem`). IMAGES.DAT is no longer in the BSS (program 11.1 -> 3.4 MB loaded). Free memory >= the file + 512 KB : read whole with Mxalloc, as before (`handles_init`, nothing else changes). Else (`img_low`) : its header only (`img_hdr`), the file stays open, the blocks read when needed.
- **The cache** (`pilots.i`, `img_get`) : first gap big enough in a block of all the free memory but 64 KB ; none : the least recently used block put out (a clock in the long before each block, noted at each access : `IMG_TOUCH`, one `tst.b` when the cache is off ; `tx_ctx` too, whose font address is kept). The file $FFFF (trigonometry kept in `scl_trig`, map...) never put out. Blocks hold no state : proved below.
- **The reads** : `handle_l` (the `handle` of `mission.i` and of 0x5386 in `loop.i` : where the original loads) reads the block at once, so the flight rarely reads : as the original, the ships of a new navigation point are read when they arrive.
- **The converter's memory** : its buffers are the very last thing in the BSS (`include "convert.i"` at the end of `flight_game.s`, label `cv_tail`) : loaded with the program, given back by a second Mshrink after the load (`data_free`) ; 1.6 MB for the cache without changing a reference. `CV_FILE_MAX` 640 -> 512 KB (the largest file read whole, BRIEFING.VGA : 505 KB).
- **The conversion in 4 MB** : `cv_images` writes its output as it goes (`cv_out`, the block then the file, the header at the end) ; its room is the game's buffers not used yet, just before `cv_tail` (`state_mem` to `map_pc`, 384 KB, cleared after).
- **Found on the way** : the first installation of `VOL.PRG` could not end : GEOMTAB.DAT had no converter ("made on the Mac only"), the owner's disks had it from the Mac : any tester with a fresh copy would have stopped there. `cv_geom` : identical to `test_geom.py`. A known difference stays : CONV\STATE.DAT against the Python file, 506 bytes (9F5A, A242 : the vectors of the views, written at the start by `flight_game.s` in both cases ; the same before this work).
- **Checked** : `aff68` with `DEFS=IMG_STRESS=340000` (cache smaller than any real one, a block put out is compared with the original then spoilt) : flights, campaign, landing, lost, ejection, menu, new campaign, bar, barracks, save, intro, demos, briefing (2 390 images), autopilot, map : 0 difference and no block changed by the game (demos : the same 2 bytes of DGROUP with or without the cache). Hatari `MEMSIZE=4` (EmuTOS, `scripts/mem_test.sh`) : auto-test campaign against 14 MB : same screens, but one capture (VBL 600 : 4 to 68 pixels of a sprite's last line, and 0 against a 14 MB run with other breakpoints : the capture's timing, not the memory) ; first installation at 4 MB : the 4 big files identical to the bit, then the game. Real cache at 4 MB under EmuTOS : about 1 400 KB (program 1 893 KB after Mshrink).
- **Measured** (`tools-py/wc/image_cache.py`, 27 missions, 900 turns of aff68's quiet flight) : mission's start 35-40 reads, 400-500 KB ; in flight 4-16 reads, 30-252 KB, largest 80 KB, nothing put out : the cache is about twice what a mission needs. A fight with more ships : not measured.
- **Not known** : the real free memory (TOS 4.04, accessories) ; the time of a read in flight (a hiccup at the arrival of ships : to see on the machine, V39) ; the first installation's duration on a real disk. Below `IMG_MIN` + the screens : a clear message rather than a crash.


## 2026-11-06 : a TT030 version ? An evaluation (owner : "Lance l'etude d'une version TT de wing commander")
- **Verdict : feasible, little work for the picture and the speed ; the open question is the sound without an MT-32.** Nothing built in the repository ; the test programs are outside it. All figures : Hatari 2.6.1, EmuTOS, TT 32 MHz, 4 MB ST-RAM + 64 MB TT-RAM. Not run on a real TT.
- **Measures, the fight of Enyo 1 (VOLMF8, 5 ships, ms per drawn turn ; budget 40)** :
  | | turn | conversion | tt_show | total |
  |---|---|---|---|---|
  | Falcon 16 MHz (VOLMF8, reference) | 30.91 | 7.95 | - | 38.86 |
  | TT, program in ST-RAM (flags 0, as built today) | 15.20 | 4.62 | 9.65 | 29.47 |
  | TT, program in TT-RAM (header flags = 7, patched copy) | 7.00 | 1.45 | 9.55 | 18.00 |
  VOLMF8 has neither INSTR_HALF nor RIGHT_EVERY : instruments drawn at every frame. VOLMF's loop does not call show_screen : tt_show timed apart (100 copies, 320 x 200 doubled, test program outside the repository ; 288 wide : 8.55).
- **Estimate on the machine (to confirm)** : the real Falcon took 1.9 to 2.1 x Hatari (V6, TrainSim). The same factor would give ~36 ms in TT-RAM (25 steps/s with frames) and ~59 ms in ST-RAM only (the original's pace in a fight, 52). The factor is not known on a TT : TT-RAM has a 32-bit bus, the Falcon's factor comes from another memory. **Largest unknown** : Hatari counts no bus stealing, and TT low reads 153.6 KB per frame from the ST-RAM at ~60 Hz, while tt_show writes 128 KB per frame there. TT-RAM escapes this, tt_show does not.
- **Found while evaluating** :
  1. The game is built in true colour (no SCREEN8) : RGB565 cannot be shown in TT low. Deduced from the code, VOL.PRG not observed in flight on a TT (it waits on the sound's choice). `-DSCREEN8` is a build option : a TT program of its own (or a run-time choice, more work). VOLAC with SCREEN8 flies with the right picture (`shots/tt/flight_8bit_320.png`).
  2. tt_show's default window is 288 wide (the Amiga's) and crops the PC's 320 (`shots/tt/flight_8bit_288_cropped.png`) : needs `-DWIN_X0=0 -DWIN_W=320`.
  3. Program header flags 0 : the TOS loads it in ST-RAM ; flags 7 divide the turn by 2.2 in Hatari. Disk reads into TT-RAM on TOS 3.06 and the TT's other uses of the BSS : to check on the machine.
  4. **Bug (hardware.i, screen_sound)** : the test `cmp.w #3,d6` hides "1 NO SOUND" on a machine without DSP and leaves "2 DSP AD-LIB EMULATION", which then ignores the key (`shots/tt/machine_screen_sound_bug.png`). d6 counts down from 5 : the DSP's line is d6 = 2. "PRESS 1, 2 OR 3" and the title "ATARI FALCON030 VERSION" to adapt too. Not fixed yet.
  5. Palette : 12 bits against the VGA's 18 : gradients and fades coarser (T3) ; nothing to do but look.
- **The sound** : the MT-32 (MIDI ACIA, Timer A) should work as it is : not run on a TT. No DSP, so no AdLib path. Options, none measured : (a) the OPL on the 68030, DMA 8 bits at 12 517 Hz (`sound_tt.i` of Beast for the ring) : rough estimate ~25-30 % of the CPU for 18 operators, it would use most of the margin ; (b) music rendered to samples at the first start (0.75 MB per minute, disk and memory ; the director's changes of piece to study) ; (c) the YM2149, simplified. First step proposed : a measure of (a), since `Light` already exists as a model.
- **Memory** : the 4 MB cache (2026-11-06) should serve a TT with little TT-RAM : not run on a TT. Two TT low screens : 307 KB of ST-RAM.
- **Margin, if confirmed on the machine** : with TT-RAM, instruments at every frame (no INSTR_HALF), tt_show limited to the changed lines (two screens : marks kept over two frames), scanlines (`tt_scanlines`, half the copy) if the ST-RAM is the limit.
- **Plan proposed** : (1) fix the sound's screen ; (2) `WINGTT.PRG` : SCREEN8, window 320, flags 7, the whole path checked by captures (the SCREEN8 path has not followed all the true colour's cases : FLASH_PAINT, rt_copy, tm_copy to check) ; (3) a kit for a real TT : T1-T5 + VOLMF8 and the timing of tt_show, in TT-RAM and in ST-RAM only ; (4) according to these figures : the margin above ; (5) the sound. To decide after (3) : one program or two.

## 2026-11-06 : VGA margins, no `clear_margins` needed (a question from the kit's review)
- **Verdict : no white bands in the game, nothing to change.** The kit's `clear_margins` has its equivalent here : `flight_game.s` (after `.cf`) clears the shown screen's margins after the mode change, `alloc_margin` allocates the second screen black.
- **Checked** : Hatari, EmuTOS, `MONITOR=vga`, non-black pixels counted in the 40 top and 40 bottom lines of 640 x 480 captures. `VOL.PRG` : 0 from the first frames of the opening to the menu (0.1 s steps). `VOLAC.PRG` in flight : 0. The same with 68060 32 MHz + 64 MB TT-RAM (`fast_active` not read : the fast path is not proven taken).
- **Seen** : under 0.5 s of all-white screen at the mode change (the whole screen, picture included, cleared by VsetScreen), right after the sound's white screen. Margins clearing would not remove it ; left as it is.
- **Not checked** : a real Falcon in VGA (TOS 4.04 ; test C1 of the kit), the first start's conversion, every scene.

## 2026-11-06 : Nuked OPL3 credited, the OPL2's synthesis under the LGPL (owner : "Creditons nuked")
- **Decision** : `tools-py/wc/opl2.py` and `src/opl.a56` are under the LGPL 2.1 or later, Nuked OPL3 credited (their heads, `LICENSE`, `readme.txt`), rather than rewriting the envelope. The rest stays MIT. `LICENSE-LGPL` : the text, `LGPL.TXT` in the archive (`scripts/release.sh`). Nuked OPL3's own code stays out of the repository and the program (`tools/nuked-opl3/`, gitignored).
- **Why these two files** : the envelope written after reading it (2026-11-04's note) ; opl.a56 is opl2.Light in DSP code. WINGCOM.PRG holds its assembled code : the readme points to the sources, so a player can change and rebuild it. `build/data/opl_tab.bin` : tables computed by these files, in the program.
- **Open** : v0.4 has neither notice nor LGPL text. Owner : they arrive with the next version, no 0.4.1 ; the GitHub repository is not reachable anyway until GitHub unblocks it (2026-11-06). The readme's link to the sources works only once it is. Not a legal opinion.

## 2026-11-06 : WINGTT.PRG, a first TT version (owner : "un simple choix entre pas de son et MT-32 pour avoir une version fonctionnelle")
- **Done** : `WINGTT.PRG` (`TT_OPTS` : SCREEN8, window 320, header flags 7 : in TT-RAM). No INSTR_HALF, RIGHT_EVERY, FLASH_* : the study's figures had every instrument at every frame. **Two programs**, each refusing the other's machine : true colour cannot be shown on a TT. The sound's screen without a DSP : 1 no sound, 2 the MT-32 ; no key : no sound (study's bug 4 fixed). AdLib on the 68030 : later, according to the speed measured on a machine. The AdLib's code stays assembled in the TT program, unused. (2026-12-24 : the AdLib on the 68030, below.)
- **Checked** (Hatari 2.6.1, EmuTOS, TT 32 MHz) : first start on a fresh copy : `IMAGES`, `MISSION`, `MUSIC` identical to the Mac's. `STATE.DAT` : 506 bytes apart, the vectors of the views (9F5A..), 0 in the converter's, written by `state_start` : equal to `CONV\STATE.DAT`, not a difference in the game. Keys 1, 2, 3 and no key. The real program by the keyboard : introduction, menu, TrainSim, Game Over, high scores' name. VOLTT* against VOLAC / VOLAN / VOLMO / VOLBR side by side : cockpit, flight, landing, hangar, death, funeral, briefing, map : same pictures. "Objective Reached" ~12 s after the tube on both. Without TT-RAM : introduction and menu (flight not run). Bad machine refused, both ways.
- **Not checked** : any real TT (speed above all : T6), TOS 3.06, the MT-32 heard on a TT, the campaign played through, saved games, every scene (SCREEN8 has not followed all of the true colour's cases : none found wrong).
- **Makefile** : `src/hardware.i` was missing from `VOL_DEPS`.
- **Seen on the Falcon's true colour, not the TT** : blotches in the death cinematic : see the next entry.

## 2026-11-06 : stale pixels in true colour : the direct copies did not keep the shadow (owner : "Fait 1 et 2")
- **Symptoms** : white and yellow blotches beside "COMMANDER" in the death cinematic ; a blurred strip above the picture during the landing and in the hangar. Falcon's true colour only : the same programs with `-DSCREEN8` do not show them, on a Falcon or a TT.
- **Cause** : tm_copy's direct path (2026-11-01, `-DNO_TC_COPY` : the blotches go), su_copy's `.dir` and rt_copy's `.chg` write the index and the true colour of a changed group, not `disp_shadow`. A pixel later put back to the shadow's value (the logo's black band) is marked, but `disp_convert` finds index = shadow and converts nothing : the old pixel stays until a whole conversion (the fade).
- **Fix** : the three paths write the shadow too (`disp_tc_shd` : disp_shadow - disp_screen). Only for changed groups.
- **Checked** (Hatari) : `VOLMO`, its options and the game's : 574 bright pixels beside the logo -> 0. Landing, hangar : the strip gone. `aff68` : 0 gap (300 turns ; the game's options + ejection) : the index does not change. `VOLAC`, `VOLBR`, `VOLMO` at other moments : identical captures, or same frames within a window of 30 VBLs apart from few pixels. The fight (VOLMFH) : turn + conversion 25.58 -> 25.66 ms, within the noise. `MEASURE TC` : 0 before and after in the fight : no effect shown in flight, though the three paths had the fault.
- **Not checked** : a real Falcon ; other scenes than these. `CHECK_TC` does not cover the cinematics (2026-11-01) : a shadow check there would have found this. Not added.

## 2026-11-06 : a performance trial, VOLPF (owner : "un mix de propositions pour un scenario a tester", the radar stays reactive)
- **Done, options off by default, `VOL.PRG` identical to the byte** (md5 before / after, also VOLAC, VOLMFR) : `PERF_OPTS` of the Makefile. The AI's option active on the 68030 only (instr_half), in flight (not the demo : `$ac`). The instruments as in VOL.PRG.
  - `-DPERF_AI`, `-DPERF_FAR=768000` (3 000 << 8) : a ship with a component of its distance to the player above it : F_2c0d0 one step in two (`perf_ai_skip`, by the parity of step + index) ; it keeps its last commands, its AI timers run at half speed. Not the original's behaviour any more.
  - `-DPERF_DUST` : places 0x26-0x29 only (F_2a893, F_2a9a6) : objects less to project too. The stars unchanged.
  - `-DPERF_BOOM`, `-DPERF_DEBRIS=2`, `-DPERF_FRAGS=3` : a ship's death (F_2e03b) : 2 debris and 3 fragments (7 and 8).
- **Programs** : `VOLPF.PRG` (the game), `VOLMFP.PRG` (measure, against VOLMFR), `VOLPA`, `VOLPM` (AUTOTEST flight, death). `-DPERF_STATS` : decisions skipped at $3e0.
- **Rejected : near ships one line in two** (owner, on the captures : "les rayures ne vont pas marcher" ; code removed, never committed). Tried : ships of 40 lines or columns or more ; rot_straight by even screen lines, rot_reduced by rows of odd start, rot_enlarged by rows of the image. Rows follow the ship's roll : the stripes turn with it, and thicken with the scale in enlargement. No gain measured : VOLMF's fight has no near ship, even at a threshold of 8 pixels.
- **Hatari, the fight of VOLMF** : turn 24.95 + 0.29 -> 22.87 + 0.41 ms, without a frame 13.50 -> 12.91. Not the same fight (the AI differs). A real fight's measure is still to do (owner : later).
- **Checked** : the death's cinematic with the lighter explosions (VOLPM). Not checked : aff68 (the model has none of it), STATE_LOG, a real Falcon, the campaign beyond Enyo 1.

## 2026-11-06 : the TT in the test kit (owner : "Oui, ajoute-les")
- **Added** : `VOLTTMF` / `VOLTTMS` (the measure in the fight of Enyo 1, flags 7 / 0), `TTCOPYT` (`src/tt_copy_t.s` : show_screen, 100 copies, doubled lines then scanlines, result after the video's restored, a key). In `WC\` of the kit with `WINGTT.PRG` ; `WINGTT.PRG` also in the kit's `WINGCOM\`, like the release. `kit-test.sh` run in a temporary folder only : the shared kit not regenerated.
- **Hatari (TT 32 MHz, ms per drawn turn, budget 40)** : TT-RAM 7.12 + 1.66 + copy 9.60 = **18.38** ; ST-RAM 15.37 + 4.70 + 9.60 = **29.67** ; with scanlines (copy 5.40) : 14.18 and 25.47. Same as the study within the noise. The machine decides (T6) ; not run on a real TT.
- **Trap** : the Makefile is not a prerequisite of the programs : changing `OPTS` alone rebuilds nothing (`make -B target`). `TTCOPYT` measured the 288 window that way until a size check showed it.

## 2026-11-06 : stuck key noise, the TOS's click and repeat off from the start (owner : "bruit de clavier bloque", "ne suffirait il pas de supprimer le clic clavier avant")
- **Seen** : WINGTT.PRG, no sound chosen, a key noise that does not stop ; not at every run.
- **Reproduced** (Hatari, TT, sound recorded, keys by the FIFO) : the game takes the ACIA's vector (`install_ikbd`) ~6 s after the choice. A key down at that moment : its release never reaches the TOS, which repeats and clicks for ever (key 1 held 8 s or more : noise to the end of the recording ; 6 s or less : stops at the release). Any key, not just the choice's.
- **Fix** : `falcon.i` : conterm (`$484`) bits 0 and 1 off from the start, given back at the exit and on the path refused by `pre_video`. Click alone (the owner's proposal) : silent for a normal press ; ~1 s of sound with a key held over 4 s, so the repeat too.
- **Checked** (Hatari, TT, EmuTOS) : key 1 held 0.1, 1, 6, 12 s : silent recording ; conterm 04 in the game, 07 after the exit.
- **Left** : a key held at the takeover stays down for the TOS : after the exit, clicks on the desktop until the next key (measured : any key stops them). Rare, harmless : not worth reaching into the TOS's state.
- **Not shown** : the Falcon : old and new programs gave the same recording, no stuck noise in that test ; the same code runs there. Real TOS 3.06 / 4.04 honouring the repeat bit : to confirm (T8).

## 2026-11-06 : the name, Wing Commander 030 (owner : "puisque c'est desormais un portage falcon et TT")
- The repository `wingcommander-030`, the archives, the release titles, the readme, the machine's screen. Unchanged : `WINGCOM.PRG`, `WINGTT.PRG`, the local folder. Versions 0.1 to 0.4 stay as published ; GitHub redirects the old address. The readme's trademark notice applies as before.

## 2026-11-06 : the first start, seen as a tester (owner : "un chemin complet de conversion puis de lancement")
- **Measured** (Hatari, Falcon 16 MHz, the archive of 0.5 in an empty folder, no key ; emulated time, captures every 2 s) : the TOS 6 s, checking and conversion to ~50 s (MISSION.DAT alone ~28 s), the sound's screen 10 s, the introduction at 60 s. Next starts : the sound's screen at 6 s, the introduction at 16 s. Hatari's disk is a folder of the Mac and the real Falcon took ~2 x Hatari elsewhere : a few minutes on a machine is an estimate.
- **Fixed** : the readme said 15 s and 3 MB (8.5 MB) ; the log's 8 lines from row 18 scrolled the screen and the sound's menu was written over them : the log from row 16, cleared once the data are there (`mt_below`), kept on an error ; "It can take a few minutes, please wait." ; its first line within the TT's 40 columns.
- **Checked** (Hatari) : fresh install on Falcon and TT, files identical, menu clean ; second start ; a damaged `GAME.PAL` : the log and the file named, no menu. Only an install with a `-DMT32`-only variant and a real machine not run. Version 0.5 as published still has these faults.

## 2026-11-06 : the conductor's taps with the AdLib (owner : "les 3 coups de baguette ... ne produisent pas de son")
- **Cause** : 0x496a2 chooses by the card : AdLib (772C = 2) channel 0x12, note 0x30 ; Roland (1) channel 0x0A, note 0x25. `in_496a2` only had the Roland's : no note with the AdLib. Seen in the original's code and on the bench (entry 0x6b5 logged : 4 notes, ticks 544 to 573).
- **Not a fault** : the 3 low, slower hits later (channel 10, note 48, ticks 1004, 1099, 1191) are in the original too ; probably the fireworks' sounds, not proved.
- **Checked** : `INTRO=1 aff68.py 0 1` : 674 images, 0 different ; Hatari's recording : more energy at the expected place ; owner, by ear, in a Hatari window : "ca fonctionne". Not on a machine.

## 2026-11-06 : the AdLib's writes spread over blocks, the fireworks' finale (owner : "la musique semble bugger un peu lors du bouquet final", then, WR_MAX 32 : "le defaut a disparu")
- **Cause** : in playback the DSP took at most 8 writes before a block (`WR_MAX`), so 65 % of the writes of the finale came late, up to 17.6 ms : a note's settings over several blocks, where an OPL2 has them in microseconds. The model with that limit gives the largest jump of the recording, to the unit (8617), the model without it does not.
- **Ruled out, measured** : clipping (none) ; the driver and the sequencer (`check_music.py -a -6 1900` : 3 930 events, 0 gap) ; the DSP's synthesis (`opl_test.sh` on the Falcon's own writes, finale included : 602 320 samples, 0 different ; load 52.9 %) ; late blocks (no repeated block in the recording) ; the emulation's speed (~0.6 s per emulated s).
- **Fix** : `WR_MAX` 32 : a usual tick (18 to 35 writes) in one block or nearly. Hatari : jumps above 4000 in the finale 41 -> 22, max 8617 -> 7778, no repeated block ; owner, by ear : gone.
- **To confirm** (V41, V34) : the real DSP took ~2 x Hatari on the geometry (external memory), its load here never measured on a machine : 32 writes (~4 800 instructions) + a block (~5 500) are ~the whole 10 416 of a block under Hatari. A late block repeats the ring : a crackle. Lower `WR_MAX` if so.
- **Still different from the bench** : the final peak (the 29 sparks) is stronger and the level before it lower than the original's : not explained, the owner no longer hears a fault.

## 2026-11-07 : accelerated machines, asteroids, Space in the briefing (owner, on a 68030 at 32 MHz with fast memory : "asteroids ... not causing any damage", "full EMS experience", "only apparent when I speed up the cinematic with space")
- **Asteroids** : 0x48610 (`[7A92]`, SUPERTM's box in the clipping of A812) decides : on the view it strikes, off the view it goes. The port had no such display and `disp_hook` ends with `moveq #0,d0` : always "it goes". Now `disp_48610`, `box_obj`, `box_ans` ; model `world._48610`. Bench, asteroid forced on the player's path (position + 2 x speed) : shield 45 -> 0 at the next step ; the port under Hatari, same placement : 45 -> 0 with the fix, 45 without. Only the front shield compared ; the original also damaged the structure and the systems in its runs. `NAV=150 aff68.py c 1500` : 1034 turns, 0 differences ; a visible hit in that run not checked.
- **Accelerated** : `machine_full` (falcon.i) : 68040 / 68060, or >= 28 MHz (`measure_mhz` : ~195 counts per MHz, Hatari 16 and 32 MHz, TT 32) with fast memory ($5a8, $5a4) : `ems_on`, no `instr_half`. Also the TT with TT-RAM : the owner's criteria ; hands seen in 8 bits. Captures : 16 MHz none, 32 MHz + fast RAM hands, 32 MHz without none. Radio faces and the red flash not seen. The threshold : to check on a real accelerator (V42). The machine screen shows the measured speed.
- **Space in the briefing** : scene 3 leaves the commander in 9888 until its animation's end (`br_post`, set at frame 0x20) ; the map (scene 4) always follows, then a close-up of speaker 0 : same speaker, 9888 kept : his body drawn as a face, eyes and mouth from the wrong block. `brief_face` reloads if 9888 is the commander's block ; `brief_play` also does a pending `br_post`. Test outside the repository : scene 3 skipped 4 frames in : bug without the fix, gone with it, same line as the owner's capture. `BRIEFING=1 aff68.py c 300` : 2390 images, 0 differences ; `check_anim.py` : 19 / 19 : neither presses Space. The original's behaviour on that skip : not checked.
- **Still open** : "error 60" on Esc in the take-off (`INTERR 60`, far_addr, pilots.i) : not reproduced : Esc at several moments of the take-off, 16 MHz and 32 MHz + fast RAM, from a series' start : no error ; the path through the campaign not automated. Owner's retest not reported.
- **Correction of the entry "stuck key noise"** : those tests pressed the key 2, not 1 (`hatari-event keydown 2` : a one-character code is the character) : "6 to 8 s after the choice" was very likely the MT-32's start, and "not reproduced on the Falcon" chose the AdLib, whose music covered everything. With the real key 1 (tap, 1 s), the fix in : silent on TT and Falcon ; no measure before the fix with that key. The stuck noise itself was measured with key 2 and fits the mechanism.

## 2026-11-07 : radio messages written over each other (owner, by a capture of VOLPF at 16 MHz : "c'est le texte lui meme qui abime le texte")
- **Cause** : an expired message (8D96 = 0, 70A = 0) is cleared by 0x23de7 on a turn with a frame only : skipped when catching up. The next message then writes the same buffer 8DF8 and 70A = 70E again : nothing left to clear, the old text stays under the new one for ever. The original draws at every step : its window is tiny ; ours lasts as long as the catching up : hardware-tests V15 on the Falcon, never seen at a fixed rate.
- **Fix** : `radio_26230` (model `cockpit.F_26230`, `falcon`) : an expired message not yet cleared is cleared before 8DF8 is written. Where the original would keep the fault in that rare case, the port does not.
- **Checked** (Hatari) : long test messages wrap cleanly on two lines : not the cause. Test outside the repository : a message expired without a frame, then a new one : both mixed and ghosts left without the fix, clean with it. `RADIO=30 aff68.py c 600`, `SKIP=2`, `SKIP=4` : 0 differences (whether those runs hit this case : not known). Not yet seen in a real game ; not on a machine.

## 2026-11-07 : the OPL2 fits the real DSP (owner : "optimisons la routine ad lib dsp pour qu'elle passe dans la performance du dsp reel du falcon")
- **Before** : V34 on the Falcon : 106.0 % of the DSP (Hatari 52.9 %, ratio 2.00), the cause of V36's noisy, low sound. Budget : 10 413 instruction cycles per block. Profile (`scripts/dspprof.sh`, from velocity-falcon) : gen16 60 % of the work, the envelopes 40 %, in external P (each access to external Y one more cycle), recomputing per block what only a write changes.
- **Still `opl2.Light` to the bit : the model did not change.** `src/opl.a56` rewritten :
  - The envelopes : each operator holds the address of its update (`O_H`) : `h_rel`, `h_dec`, `h_att`, `h_hold`, ~18 cycles (level, gain) ; **417 cycles per block against ~4 500**. All the rest in `h_slow` (the old update, ~256 cycles), set by a write to the operator, a change of stage, a new position of the vibrato (one block in ~32). The gains' table : 1280 words, no limit to test on the attenuation.
  - The writes : two tables by register (`REGH`, `REGP`, built from OPMAP) instead of the comparisons ; they store and mark ; ksv, KSL and the increment are computed by h_slow.
  - **A0 / B0 unchanged are ignored** : the driver writes them for all 9 channels at each tick (84 % of the writes), 78 % the same.
  - gen16 : parallel moves, 31 cycles a channel against ~43 ; the feedback and the previous output in their own arrays, the mask in the channel's words : **4 682 cycles per block against ~6 450**.
  - Internal P : gen16, the envelopes, the head of h_slow, the writes' dispatch ; the rest in external P, few accesses.
- **The ring of the DAC : 128 words (4 blocks) instead of 64.** Each tick's burst can cost more than a block's time (simulation on the introduction's writes, then measured below) ; the ring gives it 3 blocks' time ; ~2 ms of latency, nothing to hear. The average load is what must stay under 100 %.
- **Checked in Hatari** : `scripts/opl_test.sh` : introduction **143 808 samples, 0 different**, load **24.4 %** (52.5 % before on the same run) ; random writes on all the registers (`test_opl.py fuzz`, seeds 1 to 3, 819 472 samples, sound in them) : **0 different**. Hatari x 2 : **~50 % of the real DSP**, not run on a machine yet (V34).
- **Worst block** (`opl.a56` command 6, `OPLT.PRG`'s second figure : 32 writes and all 18 operators through h_slow, at every block) : 70 % in Hatari, ~140 % real. **Never sustained in the music** : a peak the ring absorbs, not a load.
- **Real time, `scripts/opl_realtime.sh`** (VOLAD in Hatari, each piece of work burning its own cost, so the real DSP's speed ; underruns counted in the DSP) : **0 underrun in 113 000 blocks (74 s)**, at least 60 words left in the ring ; 25 % more load : 0, 48 words left. Control, the old ring of 64 words : 81 underruns : the measure sees them, and the larger ring is needed. An approximation : the burns are profile averages, the 68030's host port and the bus are not in it.
- **Real Falcon** (kit 2026-11-07 12:12 + WING 17:00) : owner : "la musique dsp fonctionne" : the music no longer noisy and low (V36). The load itself not measured on the machine yet : the ~50 % is still Hatari x 2 (V34).
- **Not done** : the geometry stays on the 68030 with the AdLib : ~50 % left on the DSP could hold some of it : to measure on the machine first.

## 2026-11-07 : the game 15 % slower on a bare Falcon (owner : "je ne suis toujours pas satisfait du jeu sur 030 de base. essayons l'option ou on ralentit le jeu de 15%", then, `VOLS15.PRG` played : "vols15 est mieux. faisons en l'option par defaut pour un falcon non accelere")
- `VOL.PRG` (so `WINGCOM.PRG`) : `-DRATE_SLACK=15` (2026-10-31) : the flight's credit per tick 80 000 -> 68 000, chosen at the start of `fly` by `machine_full` : an accelerated machine keeps the original's pace. Only the flight's loop : the music, the cinematics, the menus unchanged. `WINGTT.PRG` and the measures : not built with it.
- **Checked in Hatari** (`VOLRT` with the option, Enyo 1 without input) : 030 22.0 -> 18.7 steps/s (-15 %) ; 68060 identical to the step. Hatari cannot judge the feel (its turns ~2 x too fast).
- **Expected, computed from V40's `VOLMFR`, not measured** : ~15.4 -> ~19.9 images per second in that fight.
- **A departure from the original's pace, deliberate** : a Falcon with an accelerated 68030 but no fast memory counts as bare (`machine_full`).

## 2026-11-07 : the AdLib louder at the DAC (owner : "le son de la version ad lib dsp n'est pas tres fort, il faut monter le volume vs autres jeux sur la meme machine")
- **Why it was low** : the codec has no attenuation (`$ff893a` = 0) ; the samples : the introduction's music at RMS ~2 000 of 32 767 (-24 dB) with peaks of 2 000 to 12 000, but 27 750 in the fireworks' finale (Falcon's writes, V34's case). A plain gain would clip the finale, a gain limited to it would change nothing.
- **`src/opl.a56`, the ring's copy only** : x 3, above `OUTK` ($6000, 75 % of the range) 1/8 of the rest, then saturated. `opl2.Light` unchanged, `opl2.output` models this step.
- **Checked** : `opl_test.sh` : still 0 different, 24.4 %. The step itself, a one-off variant sending its output through `OPLT.PRG` : **491 680 samples of random writes against `opl2.output` : 0 different** (209 in the limiter, none saturated : the fuzz is quieter than the finale). Recording of VOLAD in Hatari : the music at RMS ~6 000 to 11 700, peak 31 007, no saturated sample. `scripts/opl_realtime.sh` (burn of the block 5 700 cycles) : 0 underrun in 51 000 blocks, at least 60 words left ; +25 % : 0, at least 46. ~250 cycles a block : the DSP's load ~+2 % on a real one (estimated).
- **Judged by ear on the machine (V46)**, there is no measure of the other games here : x 3 is a choice (+9.5 dB). Real Falcon, 2026-11-07, owner : "le son est mieux, au niveau maintenant" : kept.

## 2026-11-07 : the Falcon's program renamed WINGFALC.PRG
- **Owner** : "renommons wingcom.prg en wingfalc.prg" (beside WINGTT.PRG : each machine named). 8 letters : a valid
  8.3 name (the 7 letters of 2026-10-20 were for TOS 1.62's long paths, not a Falcon's). The release folder stays
  `WINGCOM`. Renamed in the release and kit scripts, the readme, the docs, the TT program's refusal message.
- **Checked** (Hatari, a clean disk : the kit's folder WINGCOM + WC.EXE + GAMEDAT, `C:\WINGCOM\WINGFALC.PRG`) : check,
  conversion (IMAGES, MISSION, MUSIC, GEOMTAB identical to the Mac's ; STATE.DAT : the known 506 bytes of the
  views' vectors), the sound's choice, the introduction. Next : A8 on the real Falcon before opening to the testers.
- **The installation's screen aligned** (owner : "oui, aligne") : the conversion's lines and the copy's messages at
  the column of the screen of the machine's block (`df_line`, `df_print`, datafiles.i : mt_c0, from mt_line + 1),
  each line 38 columns at most (the TT's 40-column screen cut the file's name before) ; "Press a key to return to the
  desktop." added under a bad copy's message (it waited for a key without saying so). Hatari, Falcon and TT : a
  clean install (the same files), GAME.PAL missing.

## 2026-11-29 : the joysticks' state asked of the IKBD (from Dangerous Racing, atari-port-kit b9e6344)
- **Dangerous Racing's testers** (real Falcon, TOS 4.04) : a direction left held in `joy1` (its title's mode moved
  by itself, the arrows did nothing, until a joystick fire). The IKBD's joystick events only tell changes ; one lost
  in an ACIA overrun (`ikbd_irq` drops the packet in progress : here the mouse with the MT-32's music, 2026-10-30)
  leaves the last direction until the next event. `ikbd.i` is the kit's : the same gap here.
- **ikbd.i** as the kit's (the game's style kept) : the answer `$fd joy0 joy1` and joystick 0's `$fe` parsed (`joy0`,
  new, unused by the game : the mouse is on port 0) ; the overrun sets `ikbd_lost` ; `ikbd_resync` sends `$16`
  (Ikbdws, d0-d2/a0-a2 kept : TOS 4.04's XBIOS) ; `ikbd_check` calls it when `ikbd_lost` is set (`controls_read`,
  DEMO.PRG only).
- **Where the game reads the joystick** : only in flight (`ent_pad`, inputs.i, at each step of the input module, and
  the pause's wait, `pause_wait`). The menus (title, bar, barracks, briefings, scenes) read the mouse and the keys,
  never `joy1`. So : `ikbd_resync` after `install_ikbd` / `enable_mouse` (main) and at the start of each flight
  (`fly`, both versions : the TrainSim and the missions, after their loadings), not in the menus ; `ikbd_check` in
  `ent_pad` (before `ent_joy`) and in `pause_wait`'s `.pad` (a direction left held kept the pause waiting for its
  release). Never from an interrupt (`ent_pad_vbl`, the VBL's sampling, unchanged). DEMO.PRG (the kit's skeleton) :
  `ikbd_resync` after `install_ikbd`. PROTO*.PRG : no joystick, unchanged.
- **The mouse and the MIDI** : `$16` changes no IKBD mode (the relative mouse of `enable_mouse` stays) ; it goes
  out through Ikbdws like `$08`, the MIDI ACIA's part of `ikbd_irq` untouched.
- **Checked under Hatari** (which answers `$16`, never overruns) : `make` ; the title menu by the keyboard (S : the
  TrainSim, the flight, the high score : as before the change, `keyhold.sh`), by the mouse (a double click on
  "Start Secret Missions" after the resync : the SM choice, Esc : back), with MT-32 chosen (3) then S : the same
  screens as the previous version. Throwaway builds of `VOLA.PRG` (`AUTOTEST`) with `joy1` set to right just before
  `fly`'s `ikbd_resync`, `joy1` and the stick (C3AA-C3AE) traced at each step (`memtrace.sh`) : with the resync,
  `joy1` 0 from the first step and the stick as in the control (its left / right axis, C3AC, 0 until the
  autotest's right arrow, VBL 700) ; without it, `joy1` 8 throughout and that axis at the end notch (9, then 8)
  from VBL 450 : the ship turns right by itself. The AUTOTEST's captures move by a few VBLs from run to run (the loadings) : compared by the trace, not
  to the pixel. Not checked : the mouse's moves after `$16` (Hatari headless cannot move it), the real machine (F6).

## 2026-12-05 : the 8-bit screen converted by Kalms's c2p (owner : "avec la routine Kalms, ferait on mieux de passer en C2P / 256 couleurs pour améliorer la performance", then "on remplace")

- **SCREEN8's conversion** : `src/c2p_kalms.i` (Mikael Kalms's c2p1x1_8, from DHS, cut into runs of 16 pixels)
  replaces c2p8.i (kit : `tools-py/c2p_gen.py`) in `display.i` : the shadow copy kept, by groups of 16 pixels,
  each run of changed groups converted in one call (the loop fits in the 68030's cache). c2p8.i stays for
  `proto.s` and as BANCMEM's reference. Output identical to c2p8.i's on the whole window (BANCMEM).
- **BANCMEM** (Hatari, 32 MHz + fast RAM) : window 288 x 200, c2p8.i 54.3 ms, Kalms 5.7 ms by lines (4.4
  contiguous). **In the game the gain is much smaller** (per drawn turn, conversion, Hatari) :

  | | TrainSim (VOLB) 16 MHz | CT60 | fight (VOLMF) 16 MHz | CT60 |
  |---|---|---|---|---|
  | true colour (default) | 21.41 + 2.76 | 10.88 + 1.41 | 30.00 + 0.87 | 15.08 + 0.25 |
  | 8 bits, c2p8.i + shadow (before) | 21.71 + 12.78 | 11.20 + 6.48 | 31.12 + 9.29 | 15.20 + 4.62 |
  | 8 bits, Kalms, no shadow | 21.80 + 8.90 | 11.21 + 4.33 | 31.25 + 8.62 | 15.04 + 4.41 |
  | 8 bits, Kalms + shadow (kept) | 21.43 + 8.95 | 11.15 + 4.41 | 30.75 + 6.79 | 15.16 + 3.29 |

  The 8-bit conversion -30 %, but the true colour stays ahead under Hatari : its view is written directly in true
  colour during the turn (pilots.i, `disp_tc`), its conversion only does the rest. Hatari does not model the
  Videl's bus stealing : on the real Falcon (2026-11, kit 17:35) true colour 58 + 2.8 ms, 8 bits 46 + 13.8 ;
  with -30 % on the conversion, 8 bits would be ~56 ms against ~61. **The default screen unchanged** until the
  real Falcon measures VOLB / VOLB8 and VOLMF / VOLMF8. WINGTT and WING8 (8 bits) gain the conversion now.
- **SEQUENCE.PRG** (owner : "cree une sequence de test qui lance les différents programme et consigne les resultats
  dans un fichier") : `src/utils/sequence.s`, in WC\ of the kit : VOLB, VOLB8, VOLMF, VOLMF8, BANCMEM by Pexec, each
  with the command line RESULTS.TXT ; falcon.i (`exit_log`) : a program launched with a file name adds its exit
  message to it and awaits no key (the command line copied at the start : the default DTA overwrites it).
  RESULTS.TXT : the machine (\_CPU, CT60 cookie, fast memory, Mon_type) then each program. Checked under Hatari
  (16 MHz, 32 MHz + fast RAM) : the five in a row, figures as above. Test V48.
- **Real Falcon (RES030 / RES060, kit 02:04)** : per drawn turn, turn + conversion (ms) :

  | | VOLB 030 | VOLB8 030 | VOLMF 030 | VOLMF8 030 | VOLB CT60 | VOLB8 CT60 | VOLMF CT60 | VOLMF8 CT60 |
  |---|---|---|---|---|---|---|---|---|
  | turn | 41.48 | 39.08 | 57.20 | 54.83 | 14.70 | 13.40 | 17.79 | 16.58 |
  | conversion | 13.10 | 16.10 | 2.37 | 13.04 | 3.48 | 8.15 | 1.95 | 7.62 |

  The conversion is measured outside the turn : a drawn frame costs both. Per drawn frame, fight : 59.6 ms (true colour)
  against 67.9 (8 bits) bare, 19.7 against 24.2 CT60 ; TrainSim : 54.6 / 55.2 bare, 18.2 / 21.6 CT60. **The true colour stays
  faster** : the 8-bit turn gains 2.4 ms (the Videl reads half as much ; without a frame 27.41 against 28.83) but its
  conversion costs 10.7 more (13.04 against 2.37 : the true colour's view is written directly during the turn). On the real
  030 the 8-bit conversion costs about twice Hatari's (13-16 ms against 6.6-9). BANCMEM : Kalms 2.6 times faster than c2p8.i
  on the real 030 (62.8 against 165.0 ms, the window to ST-RAM), identical output. **The default screen stays true colour.**
- **WING8's noise band (V49)** : the owner's video (V48) : 2-3 lines of coloured dashes at a new height at each frame of
  the introduction. V47's cause, left until now : the 8-bit palette written to the Videl's registers during the picture
  (disp_convert at each DAC change, screen_show without a VBL). Now `pal8_vbl` (display.i, installed by main on the
  Falcon after the desktop's palette is saved, removed before it is given back) writes disp_pal_v at the start of the VBL
  (movem) when asked ; disp_palette_tos and disp_palette_write only ask (TT unchanged : tt_vbl). The kit's pattern
  (atari-port-kit modules/palette-vbl). The single screen still converted in place while shown (tearing possible, not noise).

## 2026-12-17 : the Secret Missions 2 cinematics froze on a black screen (a tester, v1.0.12)
- **Symptom** : after the first Firekka series, "Meanwhile...", the first line, the music, then nothing. Reproduced
  (`-DSTART_CINE=7 -DCINE_CAMP=2`) ; the three cinematics of SM2 (MIDGAME.V06 to V08) all froze.
- **Cause** : `cn_obj` (briefing.i), the copy of the objects and their scripts, held 2 560 bytes : the largest of the
  Vega campaign (2 305). SM2's take 5 088 to 7 262 : the scripts cut, nothing drawn, no end of scene.
- **Fix** : CN_MAX 8 192 ; the copy takes the block's real size (header of IMAGES.DAT) ; `INTERR 65` if a block is
  missing or larger than the buffer, rather than a freeze.
- **Checked** (Hatari, 16 MHz, RGB) : SM1 V04 v1, V05 v0 / v1 and SM2 V06 v0, V07 v0 / v1, V08 v0 / v1 drawn ; all
  of SM2's and V05 v0 followed to the bar ; V00 as before ; V06 and V08 with 8 MB (the images' cache). The flat
  magenta birds of V06 : colour 185 in the original's images, flags 0 or 16 (mirror) ; not compared with SM2.EXE running.
- **Seen on the way** : on 4 MB the program did not load any more (v1.0.12 too) : next section.

## 2026-12-17 : 4 MB again (the program 7.1 MB -> 2.9 MB)
- **What had grown** (text + data + bss of VOL.PRG, 7 086 076 bytes) : the Paula modules and effects, incbin (3.0 MB, in
  the program whatever the sound chosen), and MISSION.DAT of the three campaigns whole in the BSS (1.1 MB). Now 2 935 550.
- **Paula** : `DATA\PAULA.DAT` (paula.bin + sfx.bin, the same bytes), read by `paula_load` only when key 4 is chosen. No
  file, or no room : the line of the menu says so and key 4 is ignored. A release must hold the folder DATA.
- **MISSION.DAT** : in a block of memory, whole if >= 4 MB are left, else one campaign at a time, read when the campaign
  changes (`ms_select`, `INTERR 63` on a read error). The installation converts it section by section to the file.
- **IMAGES.DAT** : whole only if the missions and Paula still fit after it, else the cache of blocks.
- **Two faults found at 4 MB** : `images_out` took a failed Mxalloc (0) for an address (bus error at the first
  installation) : it now takes what there is, up to CV_STREAM, else the game's buffers. `mission_place` took the missions'
  block out of the largest free piece, the cache then too small : another piece first, if there is one.
- **Checked, Hatari, 4 MB, 16 MHz, RGB, EmuTOS** : start, introduction, title, attract demo, credits ; the automatic flight
  (VOLAC) ; a flight of SM1 (`-DSTART_CAMP=1`) ; the cinematics SM2 V06 and V08 v1 (to the bar) ; a first
  installation, the five files identical to the Python's. 14 MB : the same start and flights ; 32 MHz + fast RAM VGA, TT :
  the start. Paula on 14 and 8 MB and the AdLib on 14 and 4 MB sound, at v1.0.12's level (recordings not bit-identical :
  nor are two runs of the same program with the key at another moment).
- **Not checked** : a real 4 MB Falcon, the real TOS 4.04 (takes more memory than EmuTOS ?), a whole mission played by hand
  on 4 MB, the speed of the disk reads.
- PLANETS1.VGA, open here : next section.

## 2026-12-17 : Secret Missions 2, the planets of PLANETS1.VGA ("Internal error 61" in flight, v1.0.12 too)
- **Cause** : CAMP.002's scenery uses planet images 0 to 27 ; only PLANETS.VGA was converted. SM2.EXE `0x3ed61` (its
  f_3ede9) : image i < 12 : PLANETS.VGA block i + 1 ; else PLANETS1.VGA block i - 12. WC.EXE has no such test.
- **Choice** : PLANETS1.VGA's 16 blocks go into IMAGES.DAT as blocks 13 to 28 of file 12 (`SM_FIRST` in make_images.py,
  the number of the first block in `cv_sm_iblocks`, `cv_ifirst` in convert.i) : the game, which asks file 12 for block
  i + 1, is unchanged. +14 416 bytes. PLANETS1.VGA is in the check of the player's copy (`READS`).
- **An existing WCDATA is converted again** : IMAGES.DAT's size alone did not tell (any size up to the disk version's
  is accepted) ; the number of its entries must now be `DF_IMAGES_N` (718, 702 before ; the same for GOG and disk).
- **Test option** `-DLOOK_SCENERY=n` (with START_MISSION, START_CAMP) : from turn n the player faces each scenery object of
  the series in turn, invulnerable.
- **Checked, Hatari, Falcon 16 MHz, RGB, EmuTOS** : first installation and an old WCDATA, at 4 and 14 MB : the five files
  identical to the Python's, not converted again at the next start ; the disk version installs (4 MB) ; PLANETS1.VGA
  missing or altered : named. First mission of SM2's series 1, 2, 3, 5, 6, 8, 9 flown, their planets drawn (series 2 at 4 MB
  too) ; series 4 and 7 : their planets drawn with another ship put in the data (below). Images 22 and 26 (series 7, behind
  a big ship) seen in series 1's table. Vega and SM1 : the 702 former entries identical ; Enyo 1 and SM1 1-1, 15 turns
  each against the previous version : identical to the pixel.
- **Not checked** : a real machine, the TT, against SM2.EXE running.
- **Open, found on the way** :
  - **The captured Dralthi** (class 10 flown in SM2 4-1, 4-2, 5-2, 7-1 : "Data error 133") : done, section "Secret
    Missions 2, the captured Dralthi" below.
  - TALKING1.VGA, WINGMEN1.VGA (Doomsday and Jazz), open here : next section.
  - **TITLE1.VGA** (2 blocks) : not needed : SM2.EXE's own menu buttons (the port has its menu) and the poster of its
    barracks ("Check poster out", not in the port).

## 2026-12-17 : Secret Missions 2, the faces of Doomsday and Jazz (TALKING1.VGA, WINGMEN1.VGA)
- **In SM2.EXE** : close-ups (`0x354b9`) : speaker 0xB Doomsday : TALKING1.VGA block 0, 0xC Jazz : block 1 (scenes 31 and
  32, beyond WC.EXE's 20 to 30) ; places of the eyes and mouth : its table at 0x122E, two entries more than WC.EXE's
  `$12EA` (161, 60, 160, 90 and 161, 60, 160, 89). The "small portraits" of `0x36950` / `0x36a4b` are the bar's seated pilots : pilot
  0xB : block 2, 0xC : block 3, 6 images like RECROOM.VGA's. Absent if C550 (Doomsday) / C54A (Jazz) is set : the flags
  of pilots 5 and 2 (`$C260 + 2 p` here), whose places they take. Radio (`0x2547e`) : speaker 2 : WINGMEN1.VGA block 1, 5 : block 0.
- **Choice** : numbered after the existing blocks, like the planets (`SM_FIRST`) : TALKING1 = blocks 0xC to 0xF of file 6
  (0xB : the accessories), WINGMEN1 = 0xC, 0xD of file 11. `brief_face` : speaker >= 0xB : block + 1 ; `bar.i` : pilot + 3 of
  file 6 ; `face_258f4` : only when `campaign_num` = 2 (in SM2 pilots 2 and 5 fly in series 4 and 5 only : Jazz and Doomsday).
  Scenes 31, 32 : no line of Vega or SM1 uses them. IMAGES.DAT : 724 entries (718), +71 020 bytes ; both files in `READS`.
- **The bar's gestures are the port's own** (`bar_s_doomsday`, `bar_s_jazz`) : the original's scripts are in SM2.EXE, which the
  player does not have to copy and the port must not hold ; so are the two callsigns. `bar_script` : longs from a5.
- **Checked, Hatari, Falcon 16 MHz, RGB, EmuTOS** : briefing 4-1, debriefing 5-1, the bar of 4-1, 5-1 and 6-1 with the talks (Jazz
  4-1, 6-1 ; Doomsday 5-1, 6-1), the radio faces (`-DEMS_ON`) in 5-1 and, another ship put in the data, 4-1 ; 4 MB : briefing
  4-1, bar 6-1 ; 32 MHz + fast RAM, VGA : bar 5-1 ; TT : bar 6-1 and its talk with Jazz. First installation at 4 and 14 MB, a WCDATA of 702 entries (14 MB) and
  of 718 (4 MB) : the five files identical to the Python's, not converted again at the next start ; the disk version installs (4 MB) ;
  TALKING1.VGA missing or WINGMEN1.VGA altered : named.
- **Vega and SM1** : the 718 former entries identical ; bar and briefing (Vega 1-1, 2-3 ; SM1 1-1, 2-1) against the previous
  version, at equal steps : 80 captures of 80 identical ; Bossman and Paladin on the radio in SM1 ; aff68 (briefing, radio,
  landing and debriefing), check_briefing, check_anim -b : 0 gap. `BAR=1 aff68.py` stops on 17 bytes of the two pilots' names,
  before this change too (the case's pilots, not the port's).
- **Not checked** : a real machine, against SM2.EXE running, a dead Jazz or Doomsday (empty seat).
- Then open : the two pilots' names and the subtitles' colours : next section.

## 2026-12-17 : Secret Missions 2, the names of Doomsday and Jazz, the subtitles' colours
- **In SM2.EXE** : `0x3fff3`, called once between two missions (`0x40754`, after the date, before the TrainSim of the other
  pilots), as a series opens (mission 0) : 3 : `0x300c7(2)` (WC.EXE's `0x30447`) : Bossman killed, C260 = 12 ; 4 : Jazz's record
  over pilot 2's, flag cleared ; 5 : Doomsday's over pilot 5's (Paladin), flag cleared. `0x364c0` (a game loaded) : the records again by the series.
- **Port** : `sm2_between` (mission_end.i, in `fm_between`). The radio, the VDU, the killboard and the bar read the records
  `$9912` : nothing else to change ; `bar.i` takes the two callsigns there too. The two records (name, callsign, rank, missions,
  kills) : `WCDATA\SM2.DAT`, from the player's SM2.EXE (next section but one : first written in the source, which `make audit` refused).
- **A game loaded** (`sm2_loaded`, savegame.i) : a save from before this has the old pilots : put right (series 3 : Bossman dead ; 4, 5 :
  the records), a death noted since the series opened kept. **Choice** : the original copies the records at each load, the two
  pilots' missions and kills lost ; here they are kept.
- **Colours** (`brief_colour`, briefing.i) : SM2.EXE's table (0x2E38) : 11 Doomsday 7 (grey), 12 Jazz $50 (red), WC.EXE's entries from
  11 on two further : the titles, speaker 13 in SM2's files, had a wrong colour too. Its one reader (`0x349dc`) serves the
  cinematics also, whose lines kept speaker 11 : grey in SM2, as the table gives.
- **Checked, Hatari, Falcon 16 MHz, RGB, 14 MB** : killboard at 3-1 (Chen KIA), 4-1 (Colson), 5-1 (Montclair) by the real
  `fm_between` ; radio "JAZZ:" 4-1 (another ship), "DOOMSDAY:" 5-1 ; briefing 4-1, debriefing 5-1, talks at the bar 4-1, 5-1, a cinematic ;
  Jazz dead : empty seat. SAVEGAME.WLD made by a script, loaded by `sg_load_answer` : old records at 3-2, 5-1 and 5-2 (pilot 2 dead : KIA
  kept), new ones (kills kept). Vega and SM1 (bar 1-1, briefings 2-3, 2-1) against the version before : 80 captures of 80 identical ;
  aff68 (briefing, landing and debriefing, saved games) : 0 gap. TT : talk with Doomsday, 5-1.
- **Not checked** : a real machine, against SM2.EXE running, the whole campaign played.
- **Open** : SM2.EXE starts the eight pilots with more missions and kills (its table 0x1760) than WC.EXE's, used here for the
  three campaigns.

## 2026-12-17 : Secret Missions 2, the captured Dralthi
- **In SM2.EXE** : `0x3ef53` : class 10 -> cockpit 5 (PCSHIP.V05) ; its 17 tables per cockpit have a sixth entry (gauges 0x44B6,
  lights, fields, screens 0x4816 / 0x4846, radar, cracks 0x6C0...), the next table following at once : WC.EXE's DGROUP has no
  room for it. Class 10's record (its table at 0x4CAC) : energy 280 000, 7 weapons (2 guns of type 26, 3 of 29, 2 of 28) on
  points of departure 33 to 39, shields 60 / 50, armour 75 / 70 / 55 / 55 ; its points 33 to 39 (firing 0x65D2, weapons screen
  0x674C) are WC.EXE's Tiger's Claw's and the end of its table. Ctrl E ignored in class 10 (`0x63fb` : "You won't be able to
  eject from a Dralthi"). Hangar (`0x39447`, `0x3964a`, `0x399d9`, `0x39d2d`, `0x39f79`) : its own places, the canopy fixed to the
  fighter, its damage from block 5 of PCSHIP.V05 (table 0x23AC). The disguise (`[0F27]`, set by `0x30c63` for a wave naming
  itself, cleared by a hit of the Dralthi on a Kilrathi, `0x2b926`) : the Kilrathi (team 1) do not take a class 10 of the other
  side for an enemy (`0x45a56`, `0x45cb9`, `0x45d23`, `0x45dcf`, `0x43e60`, `0x2d368`, the "help me" of the radio).
- **Port** (`src/dralthi.i`) : `$bff4` = 5 as in SM2.EXE ; cockpit 5's entries go into cockpit 4's (the TrainSim's) while it is
  loaded (`dral_tables`, cockpit 4's saved and put back ; which ones are there is read in the tables, so a DGROUP reloaded
  cannot mislead it) ; `CK_SLOT` : entry of the loaded cockpit at each reader. `cockpit_file` : 5 and 10 -> file 73. Class 10's
  record SM2's in SM2 only (`sm2_records`, next section) : the enemy Dralthi of SM2 get it too, as in SM2.EXE. Its points of departure numbered `$40` to `$46` with the port's own tables (`dral_points`,
  `dral_places`). The disguise : `dral_disguise` (`DRAL_HIDDEN` at the seven readers, `dral_seen` in the hit of a shot).
- **Choice** : 9ACC (the canopy's place) set at take-off for the Dralthi too : only the sound's pan reads it (the original leaves
  the last fighter's). No converted file changes : MISSION.DAT has cockpit 5's views, IMAGES.DAT all of PCSHIP.V05.
- **Checked, Hatari, Falcon 16 MHz, RGB, 14 MB** : 4-1 (briefing, take-off, flight, landing, debriefing in the hangar, the commander's,
  the bar), 4-2, 5-2 (to the colonel's office), 7-1 at 4 MB ; death in 4-1 (`-DDEATH_AT`) to the funeral ; class 10's record in flight
  (energy, weapons, shields, armour read in the DGROUP) ; the disguise set when Nav 1's wave of 4-1 arrives. 4-2 at 32 MHz + fast RAM,
  VGA ; 7-1 on the TT (WINGTT). SM2 1-1 with and without the change : both fly (pixel gaps from the briefing on : the program's
  size moves the loading times). `make audit` on the program : nothing of the Dralthi's tables found (the words are stored in
  68000 order).
- **Not checked** : a real machine, against SM2.EXE running, a TrainSim right after a
  Dralthi flight (`dral_tables` at the entry of the loading of the cockpit : `BFF4` set to 4 by the TrainSim gives cockpit 4's
  entries back).
- **Found on the way** : SM2.EXE's ship records : "Internal error 61" in 4-1 as the first Hhriss is drawn : next section.

## 2026-12-18 : Secret Missions 2, its ship records (the Hhriss, the Snakeir)
- **In SM2.EXE** : its table of the classes is at 0x4CAC (WC.EXE : 0x49DC). It differs for 3 (Raptor) and 13 (Jalthi) : turning
  speeds (+0x20, +0x22, +0x24) ; 10 (the Dralthi, previous section) ; 14 : the Hhriss, an armed fighter (+2 = 0xC), where WC.EXE has
  "Spikeri", an unarmed big ship (0xD) whose images would be in a SHIP.V14 that does not exist ("Internal error 61", file 36 block 17,
  as the first Hhriss is drawn : SM2 3-x, 4-1...) ; 19 : the Snakeir's energy, weapons, shields, armour ; 8 and 21 (Tiger's Claw, Star
  post) : only their points of departure renumbered. Its table of the points of departure : WC.EXE's 0 to 32 and 40 to 55 ; 33 to 39
  new (the Dralthi's) ; 56 to 62 = WC.EXE's 33 to 39.
- **Port** : `sm2_classes` (dralthi.i) : the fields that differ, in 68000 order (the word and long fields of `state68.CLASS_WORDS`,
  `CLASS_LONGS`), the points 33 to 39 as `DRAL_MOUNT` + 0 to 6, and the name "Hhriss" over "Spikeri" (no mission of Vega or SM1 meets
  it). `sm2_records` (at the preparation of a mission, where `dral_class` was) puts them in for SM2, WC.EXE's bytes saved and put back
  for Vega and SM1. The lists of changes of the DGROUP (`pt_save`, `pt_set`, `pt_back`) serve the cockpit 5 too.
- **Checked, Hatari, Falcon 16 MHz, RGB** : 4-1 with the autopilot to Nav 1 : no error, the Hhriss there ("Target: Hhriss", its taunt) ;
  the disguise : no Hhriss targets the player until a shot of the Dralthi hits one (from a test hook, scratch only), then all of them
  do ; the flag set and cleared at those moments.
- **Where they fly** (the classes of the pilot records the waves name, MODULE.002) : the Hhriss in 3-1, 4-1, 5-1, 6-2, 7-2,
  8-2 (each stopped with error 61 before) ; the Snakeir in 3-1, 5-1, 7-1. 4-2, 5-2, 7-1 flown again on this code : briefing,
  take-off, landing, debriefing, then the bar ; 4-2's and 7-1's waves met without error.
- **Not checked** : against SM2.EXE running (the Hhriss's flight), a real machine.
- **The AI and combat test** (`scripts/ia68_test.sh 1`) : the same result as the tree without these changes (its
  gaps in objects, collisions, pilot : already there). A first run showed new gaps in shots and missiles : captured games
  hold mount numbers out of the tables (256), which WC.EXE reads beyond 6302 ; only the points `DRAL_MOUNT` to
  `DRAL_MOUNT` + 6 now go to the Dralthi's tables (`F_284c7`, `dral_place`), the others read as in WC.EXE.

## 2026-12-18 : Doomsday's and Jazz's records from the player's SM2.EXE (`make audit`)
- **Why** : `baebb59` wrote the two pilot records in `mission_end.i` as they are in SM2.EXE : `make audit` found them in VOL.PRG (the
  names and callsigns, 32-byte windows), and `scripts/release.sh` refuses such a program.
- **Now** : `WCDATA\SM2.DAT` (76 bytes : `make_sm2.py`, `cv_sm2` in convert.i) : the two records read from SM2.EXE at file offset
  0x14936 (its DGROUP 0x18B6 ; the same in the GOG and the disk versions), rank, missions and kills in 68000 order ;
  `sm2_r_doomsday`, `sm2_r_jazz` point into it (`sm2_data`, datafiles.i). SM2.EXE is now one of the files the converter checks
  (`READS`) : the readme and the installation's message ask for it. A WCDATA without SM2.DAT is converted again (a file missing).
- **Checked, Hatari, Falcon 16 MHz, RGB** : `audit_release.py --head` on VOL.PRG, WINGTT.PRG, WING8.PRG : nothing found. SM2.DAT's
  bytes those the source held. Installation at 4 MB, over a WCDATA of 702 entries (14 MB), over a current one without SM2.DAT (4 and
  14 MB) : the six files identical to the Python's ; the disk version (14 MB) : SM2.DAT identical ; SM2.EXE missing : named. SM2 4-1
  (`START_SERIES=4`, `sm2_loaded`) : pilot 2 COLSON / JAZZ, rank 1, 4 missions, 5 kills, read in the DGROUP.
- **Then the Dralthi's data too** (not found by the audit, being in 68000 order, but SM2.EXE's all the same) : SM2.DAT (936 bytes)
  holds, after the two records, the points of departure 33 to 39 (its 674C, 65D2), the damage in the hangar (23AC), the
  ship records that differ and the name "Hhriss" (4CAC, 6873 : the list `sm2_classes`) and cockpit 5's entries (the list
  `dral_ck5` : 4736 gauges, 4400 / 4454 / 4485 / 44AF lights, 47CA / 47E2 / 47FA / 4812 fields, 483E / 486E screens, 48B2 radar,
  48E6 / 4902 additional screen, 698 top of the view, 710 cracks, 6800 weapons ; each with SM2.EXE's cockpits 0 to 4 equal to
  WC.EXE's). One description, `make_sm2.SPEC` (source, destination, count, the fields : byte, word, long, point of departure
  33 to 39 -> `DRAL_MOUNT` + 0 to 6), makes both the Python's file and `cv_sm2_spec` for the converter. The labels of
  dralthi.i are `equ`s into `sm2_data` (`SM2_*`, datasizes.i) ; IAT.PRG includes `build/data/sm2.bin`.
- **Checked** : the 936 bytes those the source held (each piece compared) ; GOG and disk versions the same. Installation at 4 MB,
  over a WCDATA of 702 entries and over one with the 76-byte SM2.DAT (4 and 14 MB), disk version : SM2.DAT identical to the
  Python's. SM2 4-1 in the Dralthi (`START_CLASS=10`) : `sm2_data` the file's bytes, BFF4 = 5, the cockpit 5 gauges, the
  records of the Dralthi and the Hhriss and the name in the DGROUP as the lists give, the cockpit drawn. `audit_release.py
  --head` on VOL.PRG, WINGTT.PRG : nothing.

## 2026-12-18 : the AI test's gaps in objects, collisions and pilot
- **Seen** : `scripts/ia68_test.sh 1` : objects (0x2b06b) 237 gaps, collisions (0x2b89d) 159, pilot (0x4310f) 15 ; the same
  output, to the byte, from the program before the SM2 data (so not from it).
- **Collisions, objects : the test program** : the missile against an object (0x2bade) and an object of type 9 or a missile
  without shooter hit by a ship (0x2bbef) ask the display 0x48610 (on the view ?) and read the answer in `box_ans`, which
  cockpit.i's `disp_48610` sets in the game ; IAT.PRG's stand-in display (`c_display`) gave its simulated answer (the call's
  parity, as the model's `MemT.display`) in d0 only : the 68030 always took "off the view" (the object disappears,
  0x286e6) where the model alternated (an explosion, 0x2e7c5 : damage, random draws). `c_display` now writes it into
  `box_ans` too. Nothing changes in the game.
- **Pilot : the 68030** : order 10 (stage -1) of a team 0 ship with order 5 (0x41ea8) copies the first navigation point of
  kind 1 (0x30190) to its point (CA6A + 0xC i) ; with none (-1), the original copies the 12 bytes before the table
  (D263 - 0x19 = D24A : the word D24A, the bytes of FAILURES) as three of its longs. The 68030 copied them as they are in
  its memory (the bytes in the PC's order, the word in 68000 order) : another point. Now read as the PC's longs (`.none`,
  F_41ea8, ia.i). Rare : such a ship in a mission without a navigation point of kind 1.
- **Checked** : `ia68_test.sh 1` : the 24 operations 0 gap (35 805 cases, 131 710 continuous steps).
- **2026-12-24 : the history public, cleaned of the game's quotes** (owner ; closes the history point of 2026-10-31).
  The repository moved to github.com/bandersnatch75/wingcommander-030 (account plageman75 hidden). `git filter-repo`
  on a copy (github-migration/wc_scrub.py, outside the repository) : every 32-byte window of `orig/gog`, found as
  `audit_release.py` finds it, in every version of every file ; the lines holding one replaced by
  `[quote of the game's text removed]` : 75 versions (`docs/analyse.md` 58, `docs/analysis.md` 13,
  `tools-py/wc/title_menu.py` 3, `tools-py/wc/attract.py` 1), 133 lines. **Checked** : `audit_release.py` on the
  whole rewritten history 0 window ; 437 commits, authors, dates and messages kept (one message names a commit :
  its new hash) ; the trees of master and of the 23 tags identical to the bit. Pushed to main with the tags (forced :
  the flat commits of each version replaced ; the releases and their archives unchanged). `audit_release.py
  --since REF` : the commits a push publishes (the default, every ref, reads the local stash of 1.0.1 and its
  files of the game) ; `scripts/publish.sh` pushes master to main after it. The old history : a copy of `.git`
  in ~/Projets/wingcommander-falcon.avant-nettoyage.git, never pushed.

## 2026-12-24 : the AdLib on the TT : the OPL2 on the 68030 (owner, in Wing Commander II 030's session : "lance ce portage")
- **What** : WINGTT's sound screen : 1 none, 2 "68030 AD-LIB EMULATION", 3 the MT-32 ; no key in 10 s : 2 (as WC2's). The same
  driver (adlib.i) ; each Timer A tick (`mu_timer` -> `snd_dma_send`, sound.i) its writes (ad_buf) go to `opl68.i`, an OPL2 on the
  68030, and the TT's DMA sound's ring (2 KB in ST-RAM, looped, mono, 12 517 Hz) is filled 512 samples ahead of the DMA's reading :
  output() of opl2.py (as opl.a56's), >> 8. All under `TT_GAME` : VOL.PRG and WING8.PRG the same to the byte (md5).
- **From Wing Commander II 030** (its decisions.md, 2026-12-24) : `src/opl68.i`, `tools-py/wc/make_opl68.py`, `test_opl68.py`,
  `scripts/opl68_test.sh`, `src/oplt68.s` unchanged (OPLT68 in TT-RAM : flags 7) ; `opl2.Tt` added to opl2.py (WC2's opl2.py now
  the same file) ; `snd_dma_send` without the speech's mixing and its gain (WC1 has no speech). WC1's adlib.i writes register BD
  in the rhythm mode ; the model (Light, Tt) and the DSP ignore it, as before.
- **Checks** : `scripts/opl68_test.sh` : 0 difference with opl2.Tt on the introduction's writes (ticks 49-1800 : 365 280 samples)
  and on random writes of every register (`test_opl.py fuzz`, 1200 ticks : 250 336 samples) ; load on a 32 MHz TT : 26 % for the
  introduction, 22 % for the random writes (in ST-RAM : 51 %, 46 %) ; `scripts/opl68_live.sh 1500` (VOLTTAL : VOLTTAC with the AdLib, `-DO68_LOG`) : 16 626 writes,
  201 600 DMA bytes (16.1 s), every one as the model's ; VOLTTAL ends its flight as VOLTTAC ("End of the flight : AE = 5, turns :
  401"). WINGTT under Hatari (TT) : 2 or no key : the introduction heard (`scripts/sound.sh`, Hatari's TT DMA quieter than the
  Falcon's DAC) ; 1 : silent ; 3 : the MT-32's start, then the introduction.
- **Cost** (`VOLTTMA` = VOLTTMF + the AdLib, the fight of Enyo 1, Hatari TT 32 MHz, TT-RAM) : a drawn turn 6.79 + 1.41 = 8.20 ms ->
  9.58 + 1.83 = 11.41 ms ; a turn without a frame 2.95 -> 5.16 ms : ~28 % of the processor, as WC2's FIGHT8 (15.1 -> 13.9 images/s
  there). With the copy to the screen (TTCOPYT : 9.60 ms), a drawn frame ~18 -> ~25 ms under Hatari, still under the 40 ms of 25
  frames/s ; the real TT is slower than Hatari (the Falcon : ~2.1 times) : hardware test T10.

