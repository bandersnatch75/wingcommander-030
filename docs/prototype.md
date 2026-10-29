# Prototype of the flight engine (2026-10-21)

Goal (FRAMEWORK.md, phase 2) : measure the worst screen of the flight before writing the game, with several
architectures, and choose the engine on figures. Budget : **40 ms per frame** (25 fps, one
step per frame : `docs/decisions.md` 2026-10-21), logic, instruments and sound included.

## The scene (`tools-py/make_proto.py`, `src/proto.s`)
- **Front cockpit** of the Hornet (`PCSHIP.V00`, block 0 : 320x200, 39 143 opaque pixels). Its windows
  take **lines 10 to 114** over the whole width ; in this strip, 8 743 opaque pixels
  (struts, top of the dashboard) in 134 segments. Only this **320x105 strip** changes
  from one frame to the next : cleared, stars, ships, then the opaque parts of the cockpit
  on top ; the rest of the cockpit is set once (the animated instruments are not yet
  in the prototype).
- **6 ships** (`SHIP.V07`, `V04`, `V05`, `V06`, `V08`, `V15` ; 37 views each, the view changes
  every 4 steps), scaled to the nearest neighbour, clipped to the strip. Ship 0
  approaches from scale 0.3 to **2.2** (step 125 : it fills the view, it is the **worst step**) ; the
  5 others between 0.25 and 0.75. 100 stars. Precomputed scenario of 250 steps (10 s).
- Scaling : first provisional (nearest neighbour, measures below), then **that of
  the original** (section "Exact scaling").
- Check : `tools-py/proto_ref.py STEP capture.png [8|16]` redoes the rendering in Python with the
  same integer arithmetic and compares it with a capture of Hatari (`-DFREEZE=n`) : **0 different
  pixel** for the 3 engines at steps 0, 60, 125, 190 (colours at the precision of the mode). A
  first gap (1 pixel in 16 bits) revealed an address overflow in the drawing of the stars
  (y x 640 > 65535 with `add.w`), fixed.

## The three engines
| engine | screen | drawing | output |
|---|---|---|---|
| `ENGINE=8` | 8 bits, interleaved planes | chunky buffer (1 byte = 1 pixel) | chunky -> planes of the strip (`c2p8.i` of the kit) |
| `ENGINE=16` | 16-bit true colour (RGB565) | directly into the screen (index -> colour by a table of 256 words) | - |
| `ENGINE=816` | 16-bit true colour | chunky buffer, like `ENGINE=8` | chunky strip -> 16 bits by the table |

## Measures (Hatari 2.6.1, Falcon 16 MHz, ST-RAM only ; `scripts/bench.sh PROTO8B.PRG` etc.)
ms per frame ; average over the 250 steps of the scenario, and worst step (125) repeated 100 times.

| stage | 8 bits + planes | direct 16 bits | chunky + 16 bits |
|---|---|---|---|
| clearing of the strip | 4.5 | 8.9 | 4.4 |
| stars | 0.1 | 0.1 | 0.1 |
| ships (average) | 5.9 | 7.7 | 6.0 |
| cockpit in the strip | 3.4 | 4.3 | 3.5 |
| conversion of the strip | **66.4** (planes) | - | 16.0 (16 bits) |
| **full rendering (average)** | 80.5 | **21.2** | 28.6 |
| ships, worst step | 8.9 | 12.0 | 9.1 |
| **full rendering, worst step** | **83.4** (12 fps) | **25.4** (39 fps) | **31.6** (31 fps) |

- The chunky -> planes conversion is out of the budget on its own (2 us per pixel under Hatari ; the kit
  measures 115 ms for 288x200 with `BANCMEM.PRG`) : **the 8 bits in planes is discarded** for the
  16 MHz Falcon (12 fps at worst).
- The direct 16 bits is the fastest : it writes twice as many bytes (clearing 8.9 ms against
  4.5) but has no conversion ; margin at the worst step : ~15 ms for the logic, the instruments and
  the sound.
- The chunky + 16-bit conversion costs ~6 ms more at the worst step (the conversion, 16 ms, eats the
  gain of drawing in bytes) ; margin ~8 ms. Interest : a **common rendering core** (drawing in index
  into a buffer) for all the machines : 16 bits on the Falcon, planes on the TT (no true colour),
  and a buffer in fast memory on the CT60.

- Seen by the owner (2026-10-21, `scripts/run.sh PROTO16.PRG`, Hatari) : smooth, without
  visible defect.

## Exact scaling of the original (2026-10-21)
- `draw_ship` takes the rule of `SUPERTM.DRV` (without rotation : `docs/analysis.md`,
  "Scaling of the images") : scale 8.8 in the scenario, 8-bit accumulator of the
  fraction, `addx` for the number of pixels to write (0, 1 or several), lines the same ; fast
  path when the segment fits in the screen, else each pixel tested.
- **End-to-end check, 0 pixel of gap** at steps 0, 60, 125, 190, 240, for the 3 engines :
  captures of the 68030 = reference rendering (`proto_ref.py`) = scene whose ships are drawn
  by the **original code** executed in Unicorn (`tools-py/proto_orig.py`).
- Cost (Hatari, ms per frame) : it reads all the pixels of the image like the original (the provisional
  scaling only read the written pixels) :

| | 8 bits + planes | direct 16 bits | chunky + 16 bits |
|---|---|---|---|
| ships (average) | 9.1 (5.9 before) | 10.9 (7.7) | 9.1 (6.0) |
| ships, worst step | 12.7 (8.9) | 14.9 (12.0) | 12.6 (9.1) |
| **full rendering, worst step** | 87.4 | **28.3** (25.4) | 35.3 |

  The direct 16 bits stays below the budget of 40 ms (margin ~12 ms).

### Optimisation tried, abandoned (2026-10-21)
- Idea : only read the written pixels. Table `table_col[k]` = column of the image that takes the
  screen column k (made once per ship, 8-bit accumulator of the original), then each
  segment goes through its screen columns (`move.w (a6)+,d0` / `move.b (a3,d0.w),...`) ; clipping
  by the interval, without slow path. Identical rendering (48 captures, 3 engines, 0 gap).
- Measure (16 bits, ms per frame, ships average / worst step) : simple version 10.9 / 14.9 ;
  **table for all the scales 14.5 / 22.3** (in enlargement, one table read and one
  colour conversion per screen pixel instead of one per image pixel) ; **table in reduction
  only 13.0 / 16.9** (the table is read in ST-RAM : the memory limits, not the instructions ;
  its construction per ship adds up).
- Kept : the simple version, with the colour converted only for a written pixel (10.8 / 14.8,
  negligible gain). At the worst step, the enlarged ship writes ~28 000 pixels of 2 bytes (55 KB,
  ~7 ms at the rate of the ST-RAM) : the remaining cost is mostly memory traffic. Next lead,
  later (profile of the real game) : do not clear the strip under what the ships and the cockpit
  cover anyway (clearing : 8.9 ms in 16 bits).

## Rotation of the reduced ships on the 68030 (2026-10-21)
- `src/scale.i` : `rot_reduced`, the turned reduction of `SUPERTM.DRV` (scale < 1, any angle
  except 0/90/180/270, four mirrors, clipped drawing, flag kept from one call to the next), one
  generic routine for the eight handlers of the original (table `scl_gest` : they only differ
  by signs) ; 8-bit output (index) or 16 bits (colour by the palette).
- **Check, 0 gap** against the model `tools-py/wc/scale.py` (itself checked against the
  original code) : in Hatari, `scripts/scale_test.sh` (ECHT.PRG / ECHT16.PRG : 1 300 cases
  drawn, 8 and 16 bits, clipped near the edges) ; on the host, `tools-py/wc/scale68.py` (the
  routine in Unicorn : 10 000 cases in a few seconds). The test detects deliberate
  errors (filling of the corner forgotten, unsigned comparison, exit counter ignored : 7 to
  33 % of wrong cases).
- In the scene (`PROT16R.PRG`, `-DROT=1` : the reduced ships take a variable roll angle,
  the enlarged ones stay straight ; capture of step 51 right to the eye). Measure
  (`scripts/bench.sh PROT16RB.PRG 6000`, Hatari, 16 bits, ms per frame) :

| | without rotation | rotation |
|---|---|---|
| ships (average) | 10.7 | **33.6** |
| full rendering (average) | 24.2 | **46.9** |
| ships / rendering, worst step (125) | 14.7 / 28.3 | 35.7 / 49.1 |
| ships / rendering, step 51 (ship 0 reduced to 0.98, turned) | - | 34.7 / 48.1 |

  **Out of the budget (40 ms)** as it is. Profile (instructions counted in Unicorn ; time in
  Hatari with `-DSCL_PROFILE=1`, which skips the pixel loops) :
  - pixel loops : 66 % of the instructions (11 400 source pixels gone through per frame, like
    the original which reads all the pixels of the drawn lines ; ~5 700 written) but **~10.6 ms**
    only : they fit in the instruction cache (1.9 cycle per instruction) ;
  - the rest (preparation of the 321 segments per frame, ~92 instructions each, and loop of the
    lines of the image, ~500 lines) : 34 % of the instructions but **~19 ms** (6.7 cycles per
    instruction) : straight-line code read in ST-RAM (the 256-byte cache does not keep it) and
    variables in memory.
  - First pass : pixel loop without jump in the most frequent case (no carry),
    segment without edge crossed handled as without clipping : 35.5 -> 33.6 ms.
- **Rewritten in registers (2026-10-21)** : loop of the lines of the image and preparation of the
  segments in registers (state of the lines : d3 to d7, a0, a6 ; cos', sin', palette and steps fixed
  for the whole image in d1, d2, a3 to a5, kept by the pixel loops ; saved by a single
  `movem` when a segment is drawn), one version per handler and per sign of
  cos' - sin' (macro `SCL_ROWS`, 16 versions : signs and mode of the flag fixed at
  assembly time, no test at run time) ; a whole segment inside the rectangle takes the simple
  drawing even if the image overflows (`scl_inside` : start and end computed like the clipped drawing,
  which would cross no edge there) ; the general clipped drawing stays for the others.
  Still 0 gap (Hatari : 800 cases, 8 and 16 bits ; Unicorn : 11 000 cases ; the fast path
  wrongly forced writes outside the rectangle : detected). Measure :

| | without rotation | rotation, 1st version | **rotation, in registers** |
|---|---|---|---|
| ships (average) | 10.7 | 33.6 | **22.6** |
| full rendering (average) | 24.2 | 46.9 | **36.1** |
| ships / rendering, worst step (125) | 14.7 / 28.3 | 35.7 / 49.1 | 23.6 / 37.1 |
| ships / rendering, step 51 | - | 34.7 / 48.1 | 24.5 / **38.0** |

  **Within the budget of 40 ms**, with little margin (2 ms at step 51 ; logic, instruments and sound
  not counted yet). Outside the pixel loops (`-DSCL_PROFILE=1`) : 23 -> 12.5 ms (of which ~4 ms
  for the enlarged ship 0, without rotation) ; instructions per frame : 45 000 -> 31 000,
  almost all on registers. The pixel loops (~10 ms) are now the bulk of the
  cost.
  - Trial : table of the addresses of the screen lines instead of `muls #640` : same time, removed.
- **Trial abandoned (2026-10-21) : jump from one carry to the next** in the pixel
  loops, for the distant ships. Table of 128 KB made once (T[c][f] = steps before the
  next carry from fraction f, M[c][j] = j x c) ; at each event, k = min(T[cos'][fx],
  T[sin'][fy]), the k - 1 pixels without carry skipped at once. Exact (0 gap, jump forced everywhere
  or never ; deliberate error detected : 55 % of wrong cases), but **not faster** :
  `scripts/scale_measure.sh` (us per image, Hatari, 150 cases per range, table made outside the measure) :

| scales (8.8) | without jump | jump, threshold 48 | jump, threshold 96 |
|---|---|---|---|
| 8 to 48 (distant) | **470** | 540 | 601 |
| 48 to 128 | 1 633 | 1 603 | 1 710 |
| 128 to 256 | 4 631 | 4 560 | 4 560 |

  Scene of the prototype : ships 22.7 ms without jump, 23.1 (threshold 48), 24.3 (threshold 96). Why
  (instructions counted in Unicorn) : a distant ship already costs only ~2 400
  instructions per frame, half of them in the loop of the lines of the image (all the lines
  and all their segments are gone through, even skipped) ; the pixel loops only do
  ~1 100, the jump saves ~300 but adds scattered table reads in ST-RAM (outside the
  cache), slower than the instructions gained. Removed.
  - Version kept (in registers), per range : 438 / 1 531 / 4 446 us per image.
- **Trial abandoned : table of the lines of the image** (first segment of each line, so as no longer to
  go through the segments of the skipped lines ; a distant ship goes through ~90 for nothing out of
  103). Exact, but distant 438 -> 415 us only, medium and close ones 4 to 7 % slower (the
  jump by the table costs more than going past 1 or 2 segments ; hybrid version even slower).
  The measures are reproducible exactly ; aligning the loops on 16 bytes changes
  nothing.

## Dirty rectangles (2026-10-21, `-DDIRTY=1`, `PROT16S` / `PROT16SB`)
- Before : each frame clears the whole strip (8.9 ms in 16 bits) then sets the whole cockpit of the
  strip again converting each pixel (4.4 ms). Simulation on the scenario : it is enough to clear
  43 % of the strip on average (31 % at step 51, 61 % at step 125).
- Now : each screen keeps the rectangles where ships were drawn the last time
  it was used (box of the original for the turned ships : `scl_box`, which contains all
  the written pixels, checked on 4 000 cases ; computed box for the straight ships) ; only
  the **windows** of these rectangles are cleared (`P_WINDOWS` : windows of each line), and
  the cockpit, already converted to RGB565 (`P_COCK16`), is only set again in the rectangles of the current
  frame. The overlapping rectangles are merged (bounding box) : without this, at
  step 125, the same pixels were handled several times (40.1 ms instead of 36.9). The stars
  under the opaque cockpit are removed from the data (never visible, but no longer covered at each
  frame) : 75 instead of 100.
- **Identical rendering** : `scripts/dirty_check.sh` renders the steps 0 to n in a row in both screens
  (`-DFREEZE=n -DSEQUENCE=1`), with and without `DIRTY` : 0 pixel of gap at steps 3, 51, 125, 200, 249.

| ms per frame (Hatari, 16 bits, rotation) | before | dirty rectangles |
|---|---|---|
| full rendering, average | 35.9 | **30.9** |
| full rendering, worst step (125) | 36.9 | **33.9** |
| full rendering, step 51 | 37.8 | **32.0** |

  Margin over 40 ms : ~9 ms on average, 6 ms at worst. (With `DIRTY`, the "clearing" and
  "cockpit" lines measured alone no longer make sense : they depend on the rectangles of the previous
  stage ; only the full rendering counts.) Copy of the cockpit by longs : without effect.
- In the game : the stars move (rectangles of one pixel, or cleared at their old place), and
  the instruments or shots that draw into the strip will have to note their rectangles.

## Full SUPERTM on the 68030 (2026-10-21)
- `src/scale.i` (`scl_draw`, like entry 0x15e9 of the original) now covers all the
  cases, to the pixel : turned reduction (`rot_reduced`) ; **turned enlargement**
  (`src/scale_enl.i`, 16 bits : 8 handlers by a table, 8 drawing routines by two
  macros ; `src/scale_dec.i` : the 8 clipped drawings, families 41, 42, 5c, 5e, head + three
  phases + return into the simple routine, by "routine + 4") ; **angles 0, 90, 180, 270**
  (`src/scale_straight.i`, 8 and 16 bits : tables of intervals per axis, mirrors, quarter turn,
  and the defect of the original at 90 degrees enlarged that does not draw the segments of 128 pixels and
  more). In 8 bits, the turned enlargement was not written yet (`scl_missing`) : done on 2026-10-24
  (see below).
- Check, **0 gap** : Unicorn (`tools-py/wc/scale68.py`, more than 40 000 cases : each
  clipped family alone, segments and columns ; right angles in 8 and 16 bits ; 54 cases of the defect
  of the 128 pixels) ; Hatari (`scripts/scale_test.sh`, `S="2 1024 1"` : 1 600 cases). Deliberate
  errors detected. The 68030 revealed an inexactness of the **Python model** : at x = -1,
  the original writes at the end of the previous line (linear address), the model wrote at
  (319, y) ; fixed (`scale.py`), the model stays at 0 gap against the original.
- Dirty rectangles : box of the original + 1 pixel (and the whole width at the edge of the screen : this
  pixel at x = -1) ; `scripts/dirty_check.sh` : 0 gap.
- **Measure** (Hatari, 16 bits, `-DROT=1` : all the ships turned, the enlarged ship 0
  included) :

| ms per frame | average | worst step (125 : ship 0 at 2.2, turned) | step 51 |
|---|---|---|---|
| ships (before : ship 0 straight) | 22.6 | 23.6 | 24.5 |
| ships, all turned | 39.7 | **71.8** | 24.5 |
| full rendering, dirty rectangles | 49.2 | **79.7** | 32.3 |
| ships, angle 0 by `rot_straight` (`-DANGLE0=1`) | 20.7 | 26.4 | 18.3 |

  **Out of the budget** when a big enlarged and turned ship fills the view. Profile (instructions
  in Unicorn, step 125) : ~194 000 instructions for this ship alone, mostly in phase 2 of the
  clipped drawing (whole segments) : each screen line only writes 2 or 3 pixels but pays about
  twenty instructions, including three counters in memory (c559, c571, c56f). At 0 degrees,
  `rot_straight` is twice as slow as the old scaling of the prototype (tables read again
  at each screen line, no fast path).

### Optimisation guided by the profiler of Hatari (2026-10-22)
- `scripts/profile.sh [STEP [N]]` : step STEP rendered endlessly (`-DPROFILE_STEP`), profile of Hatari
  (cycles and instruction cache misses per address). Lesson : **the instruction cache
  (256 bytes) decides**. At step 125, 17 % of the instructions miss the cache, each miss costing
  a read in ST-RAM.
- Counters of the clipped phases and of the simple routines (c559 / c558, c571, c56f) moved into
  registers (high words of d5 to d7, used as bytes only ; countdown `add.l #$10000`,
  "still > 0" by the sign) : **without effect** (73.4 ms at the worst step) ; kept (simpler for what
  follows).
- The profiler shows the real cause : the next pixel of the image (`bsr dc_next` / `rts`) takes
  the loop out of the cache at each source pixel (two misses each time, 1.6 million). Inline in
  the phases (macro `DC_NEXT`) : **worst step 79.4 -> 48.9 ms, average 48.3 -> 41.0 ms** (full
  rendering, dirty rectangles), 0 gap.
- `rot_straight` : two fast paths tried and removed (identical rendering) : screen line
  built once in a buffer then copied (30.7 ms at the worst step instead of 26.4 : the
  buffer is in ST-RAM too, each pixel written twice) ; widths computed again with the
  accumulator at each line like `draw_ship` (22.3 / 28.9 ms instead of 20.7 /
  26.4) : the cost is in the memory accesses, not in the computation.
- State (Hatari, 16 bits, all the ships turned) :

| ms per frame | average | worst step (125) | step 51 |
|---|---|---|---|
| ships | 31.1 | 39.9 | 24.4 |
| full rendering | 44.5 | 53.2 | 37.7 |
| full rendering, dirty rectangles | **41.0** | **48.9** | 32.7 |

  Still above 40 ms at the worst step.
- **Without the TOS at the VBL** (2026-10-22) : `-DNO_FLOPPY=1` (`flock` : the TOS skips the handling
  of the floppy) and `-DVBL_BARE=1` (VBL reduced to the counters $462 / $466, like the game with the TOS cut off ;
  measures only : the TOS no longer changes the screen) : **only ~0.5 ms of gain** (dirty
  rectangles : average 41.0 -> 40.5 ms, worst step 48.9 -> 48.3 ms). The ~13 % of cycles seen in the ROM
  of the TOS were an artefact : the profile counted the start of EmuTOS (which polls the
  floppy) ; `scripts/profile.sh` now only profiles the VBLs 1000 to 2000. The measures of the
  prototype therefore represent the game well. **Real margin : about 0 on average, 8 ms missing
  at the worst step.**
- Corrected profile of the worst step (125, dirty rectangles) : clearing of the windows in the rectangles
  9 %, cockpit copied 6.5 % (the big ship covers almost the whole strip), then the pixel writes
  of the ships and the segment heads.
- `tools-py/profile_symbols.py` (called by `scripts/profile.sh`) : profile grouped by routine
  (cycles, instructions, cycles per instruction, cache misses). At step 125 : phases of
  `dec_s5e` 28 % (1.5 cycle per instruction), but the paths per segment and per line
  (loop of the lines of `rot_enlarged`, `dc_head*`, `dc_registers`, `enl_advance`,
  `enl_segment`) take ~17 % at 9-13 cycles per instruction : diluted code, outside the cache.
- **Variables of the enlargement addressed relative to a5** (`NAME-scl_vars(a5)`, 4 bytes instead
  of 6 per operand, ~570 operands ; a5 = `scl_vars` in these paths, reloaded after
  each `bsr enl_segment` and at the entry of `dc_registers_s` / `_c`) : shorter code, fewer
  cache misses. **Worst step 48.3 -> 46.2 ms, average 40.6 -> 39.9 ms** (dirty rectangles,
  same bench), WORST_R 32.4 -> 32.7 ms ; 0 gap (clipped families, scale68, scale_test,
  dirty_check). Traps : vasm shortens an explicit `bra.w` (the entries "routine + 4"
  of ENL_SEG / ENL_COL are encoded `dc.w $6000,label-*`) ; the Makefile did not follow
  `scale_enl.i`, `scale_dec.i`, `scale_straight.i` (`SCL_SRC`) : benches had run on
  old binaries.
- **Clearing of the windows and copy of the cockpit (dirty rectangles) : limited by the memory.**
  At the worst step, 10.3 % + 7.3 % of the cycles, but all in the writes into ST-RAM : `move.l
  d6,(a3)+` costs 8 cycles (4 per pixel). Loops unrolled by 16 (computed skip) : 46.2 ->
  46.0 ms, within the noise of the code alignment : removed. Only lever : touch fewer pixels.
  Python model (`scale.py`, scenario of the prototype), step 125 : rectangles 19 766 window pixels
  cleared and 5 584 cockpit pixels copied (13 563 pixels written by the ships) ; exact extents
  per line : 12 785 and 2 950 (~3 ms) ; convex hull of the written pixels : 14 814 and
  3 379. But the hull computed from the source image (turned, scaled) does not
  always contain the pixels of the original : gap of 1 to 4 pixels in general, up to 31 in
  a few cases (approximations and particularities of the drawings), over the 250 steps x 6 ships.
  Following the pixels in the drawings would cost more than the gain. **Abandoned** : the rectangles
  stay (box of the original + 1, safe).
- **Next pixel in registers** (all the families : `DC_NEXT` of the clipped drawings, `.su`
  of `ENL_SEG` / `ENL_COL`) : `ea_n`, `ea_f55f` / `ea_f55e` and `ea_Sp` / `ea_Cp` were read and
  modified in memory at each source pixel. The phases only use the low bytes of d1 to
  d3 : high word of d2 = -n (countdown `add.l #$10000`), high word of d1 = f55x : integer part,
  high word of d3 = fractional part << 8 (`DC_PREP` in `dc_registers_s` / `_c` and at the end
  of the initialisation of `ENL_SEG` / `ENL_COL` ; the restart "routine + 4" keeps the registers).
  **Worst step 46.2 -> 45.7 ms, average 39.9 -> 39.3 ms** ; `dec_s5e` 27.6 -> 26.1 % of the cycles ;
  0 gap (clipped families, scale68, scale_test, dirty_check 3 / 51 / 125 / 200).
- **Preparation of the clipped drawings in registers** (2026-10-22). Profile per instruction
  (`KEEP=file scripts/profile.sh`) : at step 125, the preparation of each segment (head
  `dc_head*`, entries, ends in x / y, `dc_registers`) cost ~1 130 cycles (138 segments per
  frame : ~9.8 ms). Executed once per segment, it is never in the instruction
  cache : ~7 cycles per long of code, the cost follows the number of bytes executed. The
  head stored 13 variables that what followed read again. The 8 clipped drawings now have their
  head inline and their variables in registers during the preparation (a1 = X, a2 = Y, a3 =
  y567 / x565, a4 = dra, d5 = width / height, d6 / d7 = f4a6 / f4a7), in the exact order of
  the original (same writes of `dc_c56f` / `dc_c571` : `dec_s42` sometimes reads again those of the
  previous segment) ; macros `DC_HEAD42`, `DC_HEAD5C`, `DC_PIX` (jump of pixels or counter),
  `DC_REGS` (registers of the phases), `dc_reg_c` ; `dc_head*`, `dc_right`, `dc_registers*`
  removed. ~800 cycles per segment. **Worst step 45.7 -> 41.8 ms, average 39.3 -> 37.6 ms**, 0 gap
  (8 families x ~750 cases, scale68 16 and 8 bits, scale_test x 3, dirty_check 3 / 51 / 100 /
  125 / 150 / 200).
- Loop of the lines of `rot_enlarged` in registers (r, lines left, accx / accy, current
  segment in d4-d7 / a3, saved by `movem` around each `bsr enl_segment` ;
  `enl_advance` inline) : 0 gap but **without gain** (worst step 41.8 -> 42.0 ms) : at step 125,
  147 saves / restores of 5 registers per frame cost as much as the
  read-modify-writes in memory avoided on 102 lines. Removed.
- **State** : average 37.6 ms, worst step 41.8 ms (Hatari, without bus stealing by the Videl). What
  remains at the worst step : pixel writes and clearing / cockpit (memory), reduction loops
  of the small ships, ~800 cycles of preparation per clipped segment.

## Limits of the measure (to confirm on a real Falcon : `docs/hardware-tests.md` section P)
- **Hatari does not emulate the bus stealing of the Videl** : in true colour 320x200 at 50 Hz, the Videl reads
  128 000 bytes per frame (6.4 MB/s) in ST-RAM, where the 68030 writes/reads ~7.2 MB/s (BANCMEM) :
  on a real machine, each access of the processor to the ST-RAM will be slowed down, maybe a lot.
  The 16-bit engines (direct and 816) lose more there than the 8 bits (the Videl only reads 64 000
  bytes per frame there). **This is the test that decides.**
- The speed of the 68030 of Hatari (31.5 "MIPS" in pure computation in BANCMEM) is to compare with the
  real machine.
- Not yet in the prototype : animated instruments (radar, gauges, screens), shots, explosions,
  logic and AI, sound (DSP : little load on the 68030).

## Recommendation

**Provisional decision (2026-10-21) : 16-bit true colour, direct drawing** (`docs/decisions.md`),
to review after the tests P1-P5 on a real Falcon.

- **16 MHz Falcon : 16-bit true colour**, direct drawing (`ENGINE=16`) if the real machine confirms
  the margin ; the drawing code keeps the chunky variant (`CHUNKY`, writing of a pixel in a macro)
  for the TT (planes) and a possible CT60 version in fast memory (`ENGINE=816`).
- If the bus stealing of the Videl in 16 bits is too heavy on a real Falcon : `ENGINE=816` does not help
  (same 16-bit screen) ; an 8-bit version without a full conversion would then be needed (direct drawing in
  planes, or conversion of the changed areas only) : new prototype.

## Files
- `tools-py/make_proto.py` -> `build/data/proto.bin` / `proto.i` (data of the GOG copy :
  prototype never distributed) ; `src/proto.s` ; `tools-py/proto_ref.py` (reference rendering).
- Programs : `PROTO8`, `PROTO16`, `PROTO816` (interactive, Esc), `PROTO8B`, `PROTO16B`,
  `PROT816B` (measures ; 8.3 name : `PROTO816B` would be truncated to `PROTO816` by GEMDOS !).
  `make PROTO_OPTS=-DFREEZE=n -B build/tests/PROTO16.PRG` : frozen capture of step n.

## Turned enlargement in 8 bits (2026-10-24)
- The reference rendering of the flight is done in index (chunky buffers like those of the PC : view 232 x 81,
  screen 320 x 200), converted to true colour for the display : the turned enlargement
  (`scale_enl.i`) and its clipped drawings (`scale_dec.i`) now also write in 8 bits.
  In 8 bits, `a3` (palette) is no longer used : it points to the byte `ea_col`, index of the current pixel ;
  the writes become `move.b (a3),(a4)+` (macros `SCL_COL6`, `SCL_WRP`, `SCL_SCR`, step in x
  by `SCL_BPP`, second addition of x `SCL_X2`) : no register to free in the loops.
- **0 gap** : `scale68.py` (Unicorn) 10 000 cases in 8 bits (scales 2 to 2048, right angles
  included, 70 % near an edge : clipped drawings), `scale_test.sh` (Hatari) 800 enlargements
  in 8 bits and 600 cases in 16 bits (no regression).

## Display of the flight in 68030 : the real cockpit in VOL.PRG (R3, 2026-10-24)
- **Code** : `src/pilots.i` (far pointers and handles, SUPERTM.DRV around `scale.i`,
  TM.DRV : images, rectangles, points, lines, saves), `src/text.i` (contexts, characters,
  printf, paragraphs), `src/cockpit.i` (view, texts of the TrainSim, locking and marks of the
  target, dispatch `disp_hook` of the displays called by the logic), `src/instruments.i`
  (gauges, lights, speeds, radar, left and right screens), `src/departure.i` (heap,
  contexts of the start, loading of the cockpit `0x3f068`, cockpit on the screen `0x3ea73`, map of the
  bytes of the PC for `pc_word`), `src/display.i` (index -> true colour). Under `DISPLAY`,
  `mission.i` calls the versions that draw (`disp_3f068`, `disp_3ea73`).
- **Data** : `tools-py/wc/make_images.py` -> `build/data/images.bin` (66 blocks, ~800 KB, taken
  from the player's files : images in the prepared format of `scale.i`, fonts, recolouring table
  of the characters of TM.DRV, palette GAME.PAL, map of the DGROUP, trigonometry of SUPERTM).
- **Check** : `tools-py/wc/aff68.py [OPPONENT [TURNS [SEED]]]` assembles all the code of the
  flight and of the display as a raw binary, executes it in Unicorn from the same state as the world
  of the Falcon in Python (`world.py`, checked against the original) with the same inputs, and compares
  after the stage then at each turn : DGROUP, screen and view in index, far heap, DAC. **0 gap** :
  4 opponents x 3 seeds, 1 000 turns each (one game finished at turn 532), ~15 s per game.
  `-i FILE.png` : screen of the 68030 at the end ; `KEEP=start-end` : writes into the DGROUP (PC,
  routine). Errors found this way : d0 destroyed by `tx_desc`, fraction as a long in the enlarged
  box at 0 degrees (`and.w` instead of `and.l`), fields of the map that overflowed into
  strings (`64CE`, `9EB4`), pointer `80E2` in two PC words.
- **Display** : a single true colour screen (the game draws directly into the VGA of the PC) ; only
  the lines written since the previous frame are compared with a shadow copy and their changed
  longs converted (palette of the DAC in RGB565). The primitives mark the written lines
  (`pixel_addr`, `tm_image`, box of `su_draw`, characters) ; the copy of the view (`0x53bb`,
  the most expensive) only copies the lines of the view written since, or those of the screen written
  by something else (same entry of the table of the views ; else everything).
- **Measures** (Hatari, `scripts/bench.sh VOLB.PRG 3000` : 300 turns in a row, launch
  included, opponent 0, simulated commands ; ms per turn, budget 40 ms = 25 turns/s) :

  | stage | first version | marked lines | + partial copy | + characters |
  |---|---|---|---|---|
  | turn : logic and drawing in index | 34.9 | 33.9 | 32.4 | **31.5** |
  | of which copy of the view `0x53bb` | 7.1 | 6.1 | 3.9 | 4.1 |
  | of which texts of the TrainSim `0x6bae` | 4.7 | 5.4 | 5.0 | 3.4 |
  | of which instruments `0x24bba` | 4.4 | 4.8 | 4.9 | 4.5 |
  | conversion to true colour | 16.8 | 9.8 | 7.8 | **7.5** |
  | **total** | 51.7 | 43.7 | 40.1 | **39.0** |

  Profile in flight (`scripts/profile_flight.sh`, VBL 600-1100, after the launch) : 15 % of waiting for the
  VBL, conversion 12 %, copy of the view 9 %, characters 8 % ; logic of the flight ~25 %.
- **Limit** : Hatari does not emulate the bus stealing of the Videl ; in true colour 320x200 it reads 6.4 MB/s in
  ST-RAM : the real machine will be slower (test V1, `docs/hardware-tests.md`). Leads if the
  budget does not hold : extent in x of the marked lines (conversion), cache of the handles
  (`handle_addr`), and above all an 8-bit screen (the Videl reads half as much ; the indices of the game
  are already those of a 256-colour palette, but planes are needed : conversion of the marked
  lines only).

## 8-bit screen for VOL (2026-10-24, after the measure on a real Falcon)
- Real Falcon (V1) : **81 ms per turn in true colour** (turn 66.9 + conversion 14.2), 2.1 times
  Hatari : the Videl reads 128 000 bytes per frame in true colour and slows down each access of the 68030
  to the ST-RAM. VOL switches to **8 bits in planes** (`SCREEN8`, default ; `-DSCREEN16` : true colour) :
  the Videl reads half as much.
- `display.i` : in the marked lines, each changed block of 32 pixels (8 longs compared
  with the shadow) is converted by `c2p8.i` (kit) at the same offset (32 index bytes = 2 groups of
  16 pixels). Palette : that of the DAC given to the TOS (`VsetRGB`, applied at the VBL, and also when
  the TOS copies its palette after `Setscreen`) ; no more conversion of the whole screen ; border =
  colour 0 of the game (black). Palette of the desktop kept (`VgetRGB`) and given back at the exit.
- Hatari : conversion 14.2 ms (instead of 7.8 in true colour : the c2p is longer than the RGB565
  table, and does not fit with its loop in the 256-byte instruction cache ; unrolling the
  comparison : 18.3 ms, abandoned) ; total 44.7 ms against 38.5. Hatari does not count the bus
  stealing of the Videl : the real Falcon decides (test V6 : `VOLB` 8 bits and `VOLB16` true colour).
- **Measure on a real Falcon (V6, 2026-10-24)** : 8 bits 63.2 + 21.6 = **84.8 ms** ; true colour
  66.2 + 15.2 = **81.4 ms** (Hatari : 44.7 and 38.5). The bus stealing of the Videl only costs ~3 ms
  per turn ; the factor 2.1 between Hatari and the real Falcon comes from the processor and the memory
  (Hatari 2.6 too optimistic about the 68030 at 16 MHz : caches, wait states of the ST-RAM).
  **Conclusion : the 8-bit screen does not help ; the gain must come from the code** (logic ~25 %, texts,
  copy of the view, instruments), measuring on the real Falcon. The true colour stays the
  better of the two ; VOL back to true colour by default would be the logical choice.
- Return to the desktop : the palette through `VsetRGB` / `VgetRGB` (and a changed exit sequence)
  made the exit crash on the real Falcon ; redone like Beast (palette written into the
  registers of the Videl, saved and given back directly ; original exit of `falcon.i`) : OK.
- **CT60 (68060), 2026-10-24** : ~16 ms of turn + ~12 ms of conversion (~28 ms), in 8 bits as in
  true colour. Choice : **true colour by default** (`-DSCREEN8` : 8 bits). Objective : the 68060 as the
  high reference (25 turns/s held), the 68030 to make acceptable.

## Optimisation of the flight, batch 1 (2026-10-24, under Hatari)
Profiler of Hatari (`scripts/profile_flight.sh`, `-DIMAGE_EVERY=1`), exactness kept : `aff68.py`
(screen in index, with `SKIP=n`), `-DCHECK_TC` (true colour frame = screen in index, 0 wrong pixel ;
a deliberate error is indeed seen), `flight68_test.sh`, `ia68_test.sh 1 23`.
- Copy of the view directly in true colour (`su_copy`, `disp_tc`) : each group of 4 pixels
  compared with the screen in index, written (index and RGB565) if it has changed ; these lines no longer go
  through the conversion : conversion 7.3 -> 3.0 ms.
- Written extents per line of the view (`vz_x0` / `vz_x1`, `mark_zone`) instead of whole
  lines : the copy only reads again what has been written (2.6 -> 1.5 ms of work per turn), but
  the marking costs ~0.5 ms more ; a single area per image (`tm_image`, extents of the header).
- `surface` kept as long as the descriptor does not change (12 bytes compared).
- `flight_fmul` / `flight_fdiv` by 64-bit `mulu.l` / `divu.l` on 68030 / 68040 (`flight_fast`, not
  on 68060) ; division of the original kept for b = 0 and the quotients of more than 32 bits ; 0
  gap over 200 000 cases (Unicorn, 68030 model) and `flight68_test.sh`. Under Hatari : fdiv 0.59 ->
  0.37 ms ; fmul equal (Hatari counts the `mulu.w` little ; the real 030 does not).
- Hatari : drawn turn 38.8 -> ~33.5 ms ; turn without a frame ~10 ms. Hatari is already in exact mode
  (`--cpu-exact`, `--data-cache` : same figures) ; on the real Falcon the logic costs ~3 times
  more than under Hatari (16-bit bus of the ST-RAM, instruction cache misses) : only the real
  Falcon will tell the gain of this batch.

## Optimisation of the flight, batch 2 (2026-10-24, under Hatari)
- Written extents per line of the screen too (`ec_x0` / `ec_x1`) : the conversion only compares
  what has been written (by 4 pixels in true colour, 32 in 8 bits) : 2.3 -> 0.76 ms of work per
  turn.
- `tx_ctx` keeps the address of the font (same far pointer) ; descriptor read inline.
- Logic (profile of a flight almost without frames, `-DIMAGE_EVERY=1000`) : 9.1 -> 8.0 ms per turn
  - `m_fmul`, `m_fdiv`, `m_scal` without saved registers on 68030 / 68040 (`fm_r` : d0-d3) ;
  - `flight_factor` : table of the 65 536 quotients (`flight_factors_ready`, at the launch, by the code of
    the tree of the original : same result by construction ; 128 KB) : 0.83 -> 0.51 ms.
- Profile of the work per drawn turn : 22.8 ms (start of batch 1) -> ~20.4 ms.

## Optimisation of the flight, batch 3 (2026-10-24) and limit of the measure under Hatari
- `m_long` jumps into `flight_length` without registers to keep (table of the factors : d0-d3 only) ;
  `m_norm` does the normalisation by `flight_length` and three `m_fdiv` without registers to keep.
- Measure : the profile varies by ~5 % from one assembly to the next without change of the measured code (the
  256-byte instruction cache of the 68030, emulated by Hatari : the place of the code in the memory
  changes what fits in it) ; gains of this order are no longer visible under Hatari. What follows (logic
  ~8 ms under Hatari, ~3 times more on the real 030 ; texts) needs a measure on the real Falcon.
- **Real Falcon after the batches 1-3** : 030 62.0 ms per drawn turn (81.4 before), 18.8 ms without a frame ;
  CT60 18.0 and 3.6. On the 030 : 25 turns/s held with one frame in 3 (~8 fps) ; CT60 : each turn
  drawn. Ratio real 030 / Hatari ~x2 (instruments, texts, copy, objects, logic), x2.6 for the
  conversion, **x5.7 for the stars (0x8818)** : next target.

## Optimisation of the flight, batch 4 : the memory accesses (2026-10-24)
- The real 030 pays ~15 cycles per 16-bit word transferred (bus of the ST-RAM, stealing of the Videl) and
  almost nothing per instruction : `tools-py/wc/memprof68.py` (Unicorn, same binary as aff68) counts
  the words per routine and per turn ; total 60 000 words per drawn turn ~ 56 ms at 15 cycles, for
  62 ms measured on the machine : good predictor.
- Fills by longs (`fill_bytes` : rectangles, clearings, lines), copy of the
  segments of images by longs (in place), hash table of the displays (`disp_hash`, one
  read instead of going through `disp_table`), direct table of the handles (`hdl_table`), compiled
  glyphs (`tx_glyph` : only the opaque points, (column << 8 | colour) as words, line by
  line ; 4 sets font / colours ; search without saving registers in `tx_chr`).
- 60 000 -> 53 700 words per turn (characters 9 100 -> 5 200). Still on top : the copy of the view
  (8 500 : 1 280 groups of 4 pixels compared per turn, 156 changed, mostly the line of the score
  cleared and redrawn identically at each turn), the characters, `tm_image`, the marking.

## Optimisation of the flight, batch 5 : the logic and the calls (2026-10-25)
- Line of the score : trial to skip it in the copy when it is unchanged, abandoned (the time
  of the TrainSim changes at each turn, the score often : it is never unchanged).
- The logic runs at each turn (25 per second), the drawing about one turn in 3 on the 030 : it
  weighs as much. `memprof68.py ... 1000` (turns without a frame) : 17 055 words per turn (~16 ms predicted,
  18.8 measured).
- `m_scal` : the three products written in place (macro `FM_SUM`) ; `call_display` jumps to
  `hook_fast` (VOL : `disp_hook_r`, which only saves what it touches ; skipped or
  unknown display : one read of the hash table, marked `skipped` in the entry) ;
  `flight_length_r` (table of the factors : product written in place, intermediate values in a1 and
  the stack, without saving registers ; also at the entry of `flight_length`).
- Logic 17 055 -> 15 373 words per turn ; drawn turn 60 000 (start of batch 4) -> 52 400.

## Optimisation of the flight, batch 6 (2026-10-25)
- Most frequent call sites (Unicorn, return address) : `F_28434` (collisions : 35
  `v_copy` + 35 `v_minus` per turn) and the projection `F_28d7b` (21 + 14, 20 `v_frame`) : the
  difference of positions written in place ; `v_frame_r` (three `FM_SUM`, two registers
  kept instead of four).
- Logic 15 373 -> 13 784 words per turn (17 055 at the start of batch 5) ; drawn turn 52 400 -> 50 640.
- Limit of memprof68 : it counts each access as a bus access ; the data cache of the 68030
  (256 bytes) makes the reads of small variables and of the top of the stack almost free :
  the gains on these accesses are overestimated.
- **Real Falcon after the batches 4-6 (2026-10-25)** : 030 54.0 ms per drawn turn (62.0 before, 81.4 at
  the start), 17.2 without a frame (18.8) ; CT60 16.8 and 3.4. On the 030 : 25 turns/s with one frame in 2
  (~12 fps). The logic only gains 9 % on the machine (memprof68 predicted 19 % : the data cache
  already absorbed part of the removed saves and calls).

## Optimisation of the flight, batch 7 : cache model, text, images (2026-10-25)
- `memprof68.py` with `CACHE=1` : data cache of the 68030 simulated (256 bytes, direct
  mapping, one bit per long, write-through with allocation : CACR $3111), average over 8
  relative placements of the binary, the DGROUP, the stack and the buffers (`PLACEMENTS=n` : a conflict
  specific to the placement of the trial bench made the total vary by +-1 ms from one version to the next).
  Cost = 12.4 cycles per word + 4.9 per instruction, fitted on the real 030 (kit of 2026-10-25 00:43 :
  54.0 ms per drawn turn, 17.16 without a frame) : the instructions weigh almost as much as the
  accesses. Cost per display (hook) and `SUB=r1,r2` : cost of the subroutines, calls included.
- Text : ~2 700 cycles per character for ~14 points written. Marks of the characters merged
  (`txm_clear` : consecutive characters of the same lines in one area, marked before any change of
  surface and before `su_copy` / `disp_convert`) ; `s_kind` (screen, view or other, set by
  `surface`) instead of comparing `s_base` ; last set of glyphs kept ; `tx_ctx`, `tx_top`,
  `tx_desc` in place ; points of a glyph : colour copied from the memory to the screen (3 instructions
  per point instead of 5).
- `pixel_addr` marks the written columns (before : up to the end of the line, for a point, a
  line or a rectangle) ; `tm_save` and `tm_read_point` no longer mark (reading).
- `tm_image` : whole image inside the clipping (extents ; `make_images.py` checks that the segments are
  inside them) : path without clipping, ~22 instructions per segment instead of ~35 ; p_x / p_y in registers.
- `flight_factor` : normalisations by `bfffo` instead of bit-by-bit loops ; `vz_erase` : only
  the marked lines (`vz_ymin` / `vz_ymax`).
- Estimate (memprof68, 8 placements) : drawn turn 54.0 -> ~48.9 ms ; aff68 0 gap (4 opponents,
  SKIP 1 and 3), CHECK_TC 0 (with and without skipped frames), flight68_test 0.

## Optimisation of the flight, batch 8 : logic, copy, gauges (2026-10-25)
- 24.8 products (`FM_SUM`, `fm_r`, `flight_fmul_r`) by signed 64-bit `muls.l` : sign x (|a| x |b|
  >> 8) of the original = product >> 8 truncated towards zero (+255 before the shift if it is negative) ;
  bits 8-39 by `move.b d3,d0` then `ror.l #8,d0` : ~8 instructions instead of ~18. Divisions
  (`flight_fdiv_r`, `m_fdiv`) by 64-bit `divs.l` (truncation towards zero ; overflow : the division of
  the original). Equivalence checked in Python (edge cases, 200 000 draws) and in Unicorn.
- **Porting defect found** (combat.i, armour hit, `.d1`) : `moveq #0,d3` before the second
  `bsr m_scal`, which destroys d3 ; the old `FM_SUM` left 0 there by chance for the small
  products (the new one : -1 if the product is negative). On the 68060 (`flight_dot`, without
  `flight_fast`) d3 was already anything : the CT60 could hit the wrong side of the armour.
  Fixed (d3 set after the call) ; sweep of the other cases (work register written before a
  call, read after) : none.
- Collisions (`F_28434`) : objects of type >= 8 searched by `cmp.w #8,(a3)+` / `dbge` (2
  instructions per object instead of 9) ; difference of the positions and test of the box (`F_8ee0`)
  in the registers ; G_COLLISION and the radius ($4170) written before `m_long` and at the exit (last
  pair, like the original).
- `flight_length_r` : `flight_factor` in place (macro `FACTOR_R`), 4 stack words less per call.
- Copy of the view : equal groups by `cmpm.l` + `dbne` (2 instructions instead of 4), true colour
  address computed only for a changed group.
- Clipped `tm_image` : stop at the first segment below the clipping (segments by increasing lines).
- Gauges : `jg_image`, exact cache of the two images of each gauge (same descriptor, position and
  image, and nothing else written into the clipping since : `jg_dirty` called by `mark_zone`,
  `pixel_addr` and `su_copy`) : the 4 to 8 clipped `tm_image` of the gauges are no longer redone as long
  as their value does not change.
- Estimate (memprof68, 8 placements) : drawn turn 48.9 -> 45.6 ms (54.0 measured before batch 7),
  turn without a frame 16.0 -> 13.6 ms (17.16 measured). 0 gap : aff68 (4 opponents, SKIP 1 and 3),
  CHECK_TC (with and without skipped frames), flight68_test, IAT all operations.

## Optimisation of the flight, batch 9 (2026-10-25)
- `flight_hypot` : leading zero pairs of bits of the root skipped at once (`bfffo`).
- `image_addr` : handle of images.bin read in place in `hdl_table` (without `far_addr` /
  `handle_addr` or stack) ; a cache of the last image tried before : only 37 % of hits
  (55 % with 8 entries), more expensive than the direct path, abandoned.
- `surface` : descriptor compared with its copy by `cmpm.l` ; `jg_dirty` : empty cells at y1 = -$8000,
  test of y first.
- Profiler : `aff68.symbols` only keeps the labels (the equ constants of the same value
  took the name of routines : O_ADC4, O_RIGHT, SEG_DS... were the projection `F_28d7b` and
  `flight_factor`).
- Estimate : drawn turn 45.6 -> 44.9 ms, without a frame 13.6 -> 13.5. 0 gap (aff68 4 opponents SKIP 1
  and 3, CHECK_TC, flight68_test, IAT).
- Still on top of the drawn turn : logic 13, instruments 6.6, copy of the view 7.4, objects, line of the
  score of the TrainSim (3.7, plus the strip filled after each copy, 1.4, and its comparison in the
  copy) : skipping it exactly needs comparing the text character by character (the time changes
  at each turn), specific to the TrainSim.

## Line of the score of the TrainSim : trial abandoned (2026-10-25)
- Idea : only redo the changed characters. Order per frame : strip filled with the background (0x7A76, after
  the copy), objects cleared / drawn (0x8897, 0x8939, target 0x23C9E), text (0x6BAE), copy.
  Filling deferred as long as the record of the last text is valid ; foreign writes into the
  strip followed (rectangles D, F : mark_zone, pixel_addr, tx_chr, before writing ; old points
  cleared outside F) ; text recorded without drawing, changed cells alone cleared point by point and
  redrawn. Exact (aff68 0 gap over 200 turns, comparing the view as the original has it).
- Measure (memprof68, 8 placements) : 44.9 -> 48.9 ms per drawn turn. The text keeps most of
  its cost without drawing (context, surface, glyph : 4.2 ms instead of 5.0), the record, the
  comparison and the clearing point by point cost ~6 ms ; in this scenario, the target and
  debris keep passing over the strip (53 foreign writes in 100 turns). Maximal gain,
  zero overhead : ~1.7 ms. Abandoned (code kept outside the repository).

## Batch 10 (2026-10-25) and line of the score
- `tm_image` : 60 % of the segments have a single point (stars, debris of the scenery : 165 per turn) ;
  shortcut in both paths (without and with clipping). Estimate 44.9 -> 44.7 ms per drawn turn ;
  aff68 0 gap (opponents 0, 2, 3), CHECK_TC 0.
- The line of the score, its strip and the context of its texts (0x6BAE, 0x7A76, 0xD820) are only called
  in the TrainSim (`F_6bfa` / `F_6ca0`, `G_TRAINSIM`) : absent from the missions of the campaign ;
  their cost (~5 to 6 ms per frame : text 3.7, strip 1.4, comparison in the copy) only concerns the
  TrainSim, which is used as the measuring bench. Lead if needed (like Beast in Performance mode) : show
  the score outside the view, in a variant.

## Performance variant : score of the TrainSim outside the view (2026-10-25, `-DSCORE_SCREEN`)
- Like Beast in Performance mode : the line "Score / Time / 1 UP" is written on the screen, on the
  wall above the frame of the view, centred (offset of 44 pixels ; its own strip, x 50-270, y 3-14,
  background colour of the view, filled once). At each frame, only two small rectangles are
  redone : under the changed end of the score and under that of the time (positions by the table of the
  widths of the font), then these characters written. Another write into the strip
  (`sc_dirty` : mark_zone, pixel_addr, su_copy) makes it redone entirely. No more strip or
  text in the view (0x7A76 without effect) ; context of the text left as the original leaves it.
- `VOLP.PRG`, `VOLAP.PRG` (AUTOTEST), `VOLBP.PRG` (BENCH). Estimate (memprof68, `DEFS=SCORE_SCREEN`) :
  44.7 -> 40.2 ms per drawn turn. CHECK_TC 0 (with and without skipped frames) ; captures
  `shots/volap*.png`. Normal version unchanged (aff68 0 gap).

## Batch 11 (2026-10-25) : where we stand
- `F_2acf9` (lifetime of the objects) : types without effect (empty cells included) discarded by a
  bit mask before the cascade of comparisons ; logic 13.4 -> 13.3 ms per turn.
- Copy of the view : the comparison (2 instructions per group of 4 points, ~1 040 groups per turn,
  of which ~440 for the strip of the score of the TrainSim) is almost all of its cost ; the rest per segment
  is small. Logic : no more big piece (a dozen routines of 0.2 to 1.5 ms, already
  lightened) ; remaining gains of the order of a tenth of a ms each.
- Estimate : drawn turn 44.6 ms (40.2 in the Performance variant of the TrainSim), without a frame 13.3 ms.
  Measure on the machine to do (kit : VOLB, VOLBP).
