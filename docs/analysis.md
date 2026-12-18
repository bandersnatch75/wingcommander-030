# Analysis of the original : Wing Commander

Living document : everything learnt about the original (formats, routines, memory maps,
values). A deduction made from the static code only is noted **to confirm** until
it is observed (emulator of the original, saved state, test by the owner).

## The game
Wing Commander, Origin Systems, 1990 (designer : Chris Roberts ; music : George Sanger and
Dave Govett, to confirm in the manual). Space combat simulation : ships as precomputed
sprites (images under several angles, scaled according to the distance), star background,
cockpit overlaid ; between the missions, fixed animated scenes (bar, briefing, launch
room) and conversations, branching campaign according to the results.

## Existing versions (to confirm)
| version | year | screen | processor | remarks |
|---|---|---|---|---|
| PC DOS (original) | 1990 | VGA 320x200, 256 colours (mode 13h) | x86 (286/386) | de facto reference ; AdLib / Roland MT-32 ; Secret Missions 1 and 2 as add-ons |
| Amiga (ECS) | 1992 | 320x200, 32 colours | 68000 | slow port, reduced graphics |
| Amiga CD32 / AGA | 1994 | 256 colours (AGA) | 68020 | close to the PC ; music on CD tracks |
| SNES, Sega CD, FM Towns, Mac, 3DO (Kilrathi Saga) | 1992-1996 | | | not kept |
| Atari ST | - | | | **no known official version** |

## Choice of the reference version
- **PC DOS** : reference graphics and sounds (VGA 256 colours, 320x200 = exactly the 8-bit screen
  of the Falcon) ; but x86 code : impossible to execute it as it is on the 68030, the logic
  would be **rewritten** from the disassembly (16-bit x86, probably compiled C + assembler,
  to confirm). Data : `GAMEDAT/*.VGA`, `*.Vnn`, `.PAL`... (formats to study ; public
  descriptions exist in the community, to check on the files).
- **Amiga CD32 / AGA** : 68020 code, hence **executable on the 68030** as for Tempest 2000
  (original code at its address, hardware as stubs) ; 256 colours ; but a later version,
  adapted, and the files must first be extracted from the CD (track 1, MODE1/2352).
- **Amiga ECS** : 68000, but 32 colours and slow : less interesting as a reference rendering.
- **Decision (2026-10-20) : PC version of GOG**, provided by the player (`docs/decisions.md`). The
  CD32 stays an analysis help (same engine ? same formats ? to check), never executed.

## Source
### PC DOS (GOG)
- Location : `/Applications/Wing Commander.app/Contents/Resources/game` (GOG package
  `goggame-1207662643`), 27 MB with the PDFs ; WC1 + Secret Missions 1 (`WC.EXE`) and Secret
  Missions 2 (`SM2.EXE`), run from a DOSBox menu (`dosboxWC.conf`).
- `WC.EXE` : 304 976 bytes, md5 `c1813884f96f0554d69e66477dd8eed9` ; see "WC.EXE" below
  (not compressed, Turbo C++ 1990, VROOMM overlays).
- `SM2.EXE` : 305 024 bytes, md5 `0aa0828cce8db8481dd51aff1eb25b46`.
- `GAMEDAT/` : 85 files : graphics `*.VGA` (TITLE, COCKPIT, OBJECTS, PLANETS, PILOTANM,
  TALKING, RECROOM, BRIEFING, WINGMEN...), ships `SHIP.Vnn` / `SHIPTYPE.Vnn` / `PCSHIP.Vnn`,
  scenes `MIDGAME.Vnn`, campaign `CAMP.00n`, `MODULE.00n`, `BRIEFING.00n`, `CRUSADE.WLD`,
  palettes `GAME.PAL`, `CONVERT.PAL`, font `FONTS.FNT`, music `MUSIC.MID` + drivers `*.DRV`
  (`STRAX.DRV`, `SUPERTM.DRV`, `TM.DRV` : sound drivers, to identify).
- GOG's DOSBox : `cycles=4000` (slow machine imposed) : hint that the speed of the game depends on the
  processor (**to confirm** : look for a clock (PIT, int 8) in the code ; decides the
  conversion into ticks of 50 Hz).
- Copy in `orig/gog` ; manifest (91 files without the PDFs and the configuration of DOSBox, 7 812 380
  bytes) : `data/gog_manifest.txt`. All the names are in 8.3 (copyable as they are onto the Falcon).
- Manual and reference cards as PDFs (`manual.pdf`, `Ships Blueprints.pdf`...).

### Amiga CD32
- The owner's disc image (not versioned) : track 1
  data (MODE1/2352, 245 MB), tracks 2-10 audio ; also a `.chd` image.
- Contents not examined yet.

## Tools
- PC : GOG's DOSBox (in the package) ; no x86 disassembler in the project yet (capstone
  of the venv knows 16-bit x86).
- Amiga : FS-UAE installed (`scripts/amiga.sh` to adapt for the CD32 : CD32 model, .cue image).

## WC.EXE (observed, 2026-10-20)
- **No compression** : normal MZ header (1 134 relocations, 0x120 paragraphs of header,
  entry at `0000:0000` = file `0x1200`, Borland's `c0` start : `mov dx,DGROUP ; int 21h
  ah=30h`). Bytes `FB 30 6A 72` at `0x1C` : signature of TLINK 3.0. String "Turbo C++ -
  Copyright 1990 Borland Intl." : **Turbo C++ 1.0**, C code + assembler.
- Image of the program : 134 080 bytes (file `0x1200` - `0x20BC0`) ; then **170 896 bytes
  of VROOMM overlays** (signature `FBOV` at `0x20BC0`, "Runtime overlay error") : the bulk of the game
  (combat included, to confirm) is in overlays loaded on demand.
- Addresses of the image : `file offset - 0x1200` ; far calls `9A off seg` with segments
  not relocated (base 0) : `seg:off` = file `seg*16 + off + 0x1200`. DGROUP = `0x1231` (seen in an
  interrupt handler). Disassembly : `tools-py/wc/x86.py FILE START LENGTH`.
- "OriginFX Graphic System" / "OriginFX Sound System" : graphics and sound go through loaded
  drivers (`*.DRV`, "Failed to load ... drivers") ; `INSTALL.DAT` (table of files and
  disks, 37 entries of 16 bytes : name 12 bytes + 4 bytes) ; `WINGCMDR.CFG` = "v a904 z"
  (configuration chosen at the installation : video, sound ?, to confirm).

## Clock and rate (observed in the code, 2026-10-20)
- **Time base : 60 Hz** by the PIT. Function `0927:009B` (file `0xa50b`) : sets channel
  0 to the frequency passed as argument (divisor = `0x1234DE` / f = 1 193 182 / f ; f <= 18 :
  divisor 0 = 18.2 Hz of the BIOS), divisor kept at `[0x76C4]`, frequency at `[0x76C6]`.
- Calls : `0x3C` = **60 Hz** (file `0xc5aa`), or `0x1E00` = 7 680 Hz = 60 x 128 when
  `[0x772C] == 3` (`0xc5a5` : sound device wanting a high frequency, probably digital
  sound ; to confirm). `0xe38d` : if the PIT is already fast, counts `f / 60` interrupts
  per period (`cs:[0x20]`), else sets the PIT to `n x 60` Hz.
- Handler of int 8 of the game : file `0xe6c4`. Chains the old vector, then every
  `cs:[0x20]` interrupts (hence at 60 Hz) : routines of the sound driver (`cs:[0x14]`, `cs:[0x18]`
  every `cs:[0x28]` ticks), and **32-bit counter of ticks at 60 Hz at `DS:0x84B4`**.
- Second handler (music, file `0xc129`, installed at `0xc5ef`) : volume fades
  (`[0x773C]`, `[0x773E]`, `[0x773A]`).
- Readers of the counter `[0x84B4]` : commands (`0xe7de`-`0xe838` : key repeat, delays
  `[0x84BC]`/`[0x84BE]` in ticks), conversion to seconds (`0xcd16` : division by 60), joystick
  (`0xce91`...), and in the overlays (`0x219FF`, `0x33040`, `0x3744A`, `0x3852D`, `0x38C07`,
  `0x4A32F`) : timed events of the menus and scenes (delay `[0x84C0]`).
- Calibration : `0x9f56` sets the PIT to the maximum (divisor 0), measures a loop 9 times (`0x9e9a`)
  and keeps the maximum (`[0x76BC]`) : measure of the speed of the processor ; **no caller
  found** (neither far nor near call, nor pointer) : apparently unused.
- Second counter at 60 Hz, `[0x84B8]` (incremented by the same handler), for a small timer
  API : `0xee36` `wait(n)` (reset, busy wait of n ticks), `0xee5e`
  `arm(n)` (`[0x84C4]` = n, reset), `0xee52` `wait_deadline()`, `0xe1b6` `expired()`
  (-1 if n ticks have elapsed). Calls : `wait(20)` at `0x614b` (clearing of a message),
  `arm` at `0x695e` (pause), `0x7b16`/`0x7b30` and `expired` at `0x7b7d` (wait for a key or
  for a delay) ; **`wait_deadline` is never called**.
- `[0x84C0]` = 20 ticks : delay of the double click (event queue `0xe4da`) and of the blinking.
- No wait for the vertical retrace of the VGA in `WC.EXE` (the only `3DAh` is that of the Turbo C
  runtime, copy into text memory without CGA "snow") ; the drivers (`STRAX.DRV`) also program
  the PIT : to see.
- Conclusion : see "Flight loop" : the flight advances by one step per frame, without a clock.

## Flight loop (2026-10-21, static code : to confirm by measuring)
- Found by going up from the flight keys ("GAME PAUSED" `0x62b8`, "MESSAGES SPEED IS NOW
  %d." `0x62ff`, strings in DGROUP `0x221` / `0x244`) : function of the keys `0x6347` (big
  `switch`), called by the loop **`0x6ec3`-`0x6eed`** (resident code, segment `03BE`) :

  ```
  do :
      if read_keys() (0x6347) == -1 : [0xAE] = 5 (exit)
      else if [0xAE] == 0 :
          0x5515         (update : 03BE:07DE, 112A:0070/0043/0025, 06AC:0587)
          0x6ca0         (drawing : 10C8:01CE/01D8/01B5, driven by [0x7A76], [0x7A5E]...)
          10C8:0219      (file 0x24bba : cockpit and instruments, a dozen updates)
  while [0xAE] == 0
  ```
- **No wait in the loop** : no call to `wait`/`arm`/`wait_deadline`, no
  read of the counters `[0x84B4]`/`[0x84B8]` in the path of the flight, no wait for the retrace of the
  VGA, no read of the PIT (the only `in al,40h` is the calibration), no `int 1Ah` (the only one is
  the seed of the runtime at the start), no use of the speed measure.
- The only uses of time during the flight : animation phases of the interface at 20 Hz (ticks / 3,
  modulo : `10C8` `0x219d1` (ticks / 3 mod 40), `115C` `0x32e7f` (ticks / 15 mod 2 : blinking),
  `1185` `0x38517`, `122A` `0x4a2df`) and the duration of the messages.
- **Hence : one simulation step per frame, as fast as the processor allows** ; the speed
  of the game depends on the machine. That is why GOG freezes DOSBox at `cycles=4000` (~ a PC of 1990).
  Consistent with the reputation of the game ("too fast" on more recent machines).
- **Consequence for the port** : there is no "official" rate to take over ; the
  reference is the number of steps per second of the reference machine (GOG's DOSBox,
  `cycles=4000`), to **measure** (and it probably varies with the load : number of ships).
  Leads : one step every n ticks of 50 Hz (25 or 16.7 steps/s) chosen from the measure, values
  of the original per step kept as they are ; or, if the measured rate is not constant,
  a fixed rate close to the average (decision to note in `docs/decisions.md`).
- **Confirmed by the measure (2026-10-21)** : combat of the simulator (rec room) recorded
  in GOG's DOSBox at `cycles=4000` (`scripts/dosbox.sh 4000`, Ctrl+Option+F5 ;
  `emu/dosbox/capture/wc_000.avi`, 44 s, 3 093 frames at 70.09 Hz), read by `tools-py/wc/zmbv.py`.
  - The "Time" counter of the simulator (at the top of the screen, digits at x 200-228, y 36-47) changes
    as many times as it loses units (2-10 s : 223 changes for 2145 -> 1924 = -221 ;
    10-20 s : 232 / -225 ; 20-30 s : 237 / -235 ; 30-40 s : 208 / -206) : **it loses 1 at each
    turn of the flight loop**, it is a step counter.
  - **Steps per second at 4000 cycles : 11 to 35, about 23 on average** (per second : 25 28 29
    23 30 31 27 25 30 28 21 25 22 18 18 19 18 27 29 35 29 24 27 26 27 25 23 19 17 20 27 28 26 26
    22 18 11 13 20 17 17 17 20 23) ; gap between two steps : 2 to 4 frames of 70 Hz most often
    (1 : 16 times, 2 : 323, 3 : 437, 4 : 191, 5 : 47, 6 : 13, 7-8 : 5). A rhythm that varies with
    the load : it is not a clock (60 or 20 per second fixed).
  - The whole image changes more often (~32 times per second) than the counter : the copy of an
    image to the screen sometimes overlaps two frames of DOSBox (image drawn in two parts).
  - At 8000 cycles : **the game goes clearly faster** (seen by the owner while playing,
    2026-10-21). Recording `wc_001.avi` too short for a measure (5 s, one second of combat :
    36 steps, then the end of the game).
- **For the port** : reference rate ~23 steps/s, variable. Proposal : **one step every
  2 ticks of 50 Hz = 25 fixed steps/s** (close to the average, regular ; the values per step of
  the original kept as they are ; the game will be a little faster than the measured average and more
  regular than the original in the dogfights). **Decided (2026-10-21) : 25 fixed steps/s** (`docs/decisions.md`).

## VROOMM overlays (2026-10-21)
`tools-py/wc/overlays.py` (list), `tools-py/wc/calls.py ADDRESS` (callers : far calls,
including through the stubs of the overlays).
- Header at `0x20BC0` : `FBOV`, size 170 880, `0x11840`, 178 (segments).
- 40 overlays (162 KB of code). Stub in the image (paragraph starting with `CD 3F`) : `+4`
  offset of the code (32 bits), `+8` size of the code, `+A` size of the relocations, `+C` number of entry
  points ; entry points at `+0x20`, 5 bytes (`CD 3F`, offset, `00`). Code of the overlay :
  file = `0x20BC0 + 0x10 + offset` (checked : the 40 start with `55 8B EC`). A call to an
  overlay function aims at the stub : `9A (0x20 + 5 k) stub_seg`.
- Biggest : `10C8` (file `0x215a0`, 14 253 bytes, 120 entries : cockpit and instruments of the
  flight), `1135` (`0x2c8b0`, 13 963), `110B` (`0x26ad0`, 11 061), `112A` (`0x29800`, 10 739, called
  by the update of the flight).
- **Far calls in the code of an overlay** (2026-10-27) : `rel` bytes after the code, words
  = offsets of the segments to relocate ; these raw segments (`0x8`, `0x10`, `0x460`...) are
  **selectors** : selector / 8 = index into the table of the segments (header FBOV : `+8` file
  offset of the table, `0x11840` ; `+C` 178 entries of 8 bytes, `+0` paragraph in the image).
  Paragraph of a stub : call of the overlay by its entry point ; else root
  (`0x1200 + 16 p + off`). E.g. `0x8:0x1f9d` -> `0x3be` -> `0x6d7d`. `overlays.py WC.EXE calls ADR` :
  the resolved far calls of the overlay that contains ADR.

## Container of the data files (observed, all the files of GAMEDAT, 2026-10-20)
`tools-py/wc/container.py` (summary, `-x` : extraction of the blocks).
- `+0` : size of the file (32-bit little-endian, = real size : it is the recognition
  test) ; `+4` : 32-bit entries = offset on 24 bits + flags byte ; the table
  stops at the offset of the first entry. Flags : `01` = LZW compressed block, `02` = raw
  block, `FF` = empty entry (same offset as the next one).
- Files concerned : `.VGA`, `.Vnn`, `.DRV`, `BRIEFING.00n`, `CAMP.00n`, `MODULE.00n`, `FONTS.FNT`,
  `MUSIC.MID` (41 blocks), `INTRO.DAT`, `INTRO1.DAT`, `WINGLDR.TIM`. Outside the container : `GAME.PAL`,
  `CONVERT.PAL`, `INSTALL.DAT`, `*.WLD`, `COMMUNIC.DAT`, `COMMSM2.DAT` (text "My honor..."),
  `DISK.00n`.
- **LZW** (`tools-py/wc/lzw.py`) : that of Ultima VI (Origin) : 4 bytes = decompressed size,
  codes of 9 to 12 bits read least significant bit first, `0x100` = reset, `0x101` = end.
  Checked : all the `01` blocks give exactly the announced size (the blocks of `STRAX.DRV`
  end just before the next block).
- Only the drivers, the text (BRIEFING, CAMP, MODULE), the font, the music and the loader are
  compressed ; the graphics (`02`) are raw (already RLE coded).

## Images (observed, 2026-10-20)
`tools-py/wc/images.py FILE [sheet.png]` : ~1 700 images decoded, 0 error, sheets
checked by eye (ships, cockpit, explosions, titles).
- A graphic `02` block = **collection** : size (32 bits), table of 32-bit offsets (up to the
  first offset), one image per offset.
- Image : 4 signed words (extent to the right, to the left, above, below the hot spot), then
  lines : 16-bit key (`0` = end ; length = key >> 1 ; bit 0 = RLE line), x and y 16 bits signed
  relative to the hot spot, then the pixels : raw (length bytes) or RLE (byte `b` : odd ->
  `b >> 1` times the next byte ; even -> `b >> 1` literal bytes). Pixels = palette indexes ;
  outside the lines = transparent.
- `SHIP.Vnn` (11 ships, 38 blocks) : **37 views under different angles, a single size** (the
  scaling according to the distance is done at drawing time : to find in the code) + small views
  (radar, sheet). `SHIPTYPE.Vnn` : 40 images + a block of a table of words (`4a00 6400 7e00...` :
  offsets ? to study). `PCSHIP.Vnn` : ships of the player (cockpits ?), block 6 not graphic.
- `COCKPIT.VGA` : cockpit, screens, explosions, logo ; block 8 not graphic. `TITLE.VGA` : title,
  buttons, fonts, and **animations by differences** (partial images). `MIDGAME.Vnn` : blocks
  1, 2, 5 not graphic (animation scripts ?).
- **Palette** : `GAME.PAL` = IFF ILBM of Deluxe Paint (BMHD 320x200 x 8 planes, CMAP of 256
  8-bit RGB colours). The screens that have their own palette (title, scenes) : to find.
  `CONVERT.PAL` (256 bytes) : colour correspondence table ? to study.
- Screen : 320x200 in 256 colours, like the 8-bit mode of the Falcon : the indexes are kept as
  they are ; only the coding changes (VGA chunky -> interleaved planes, or true color : choice of the engine).

## Graphics drivers and scaling of the images (2026-10-21)
Tools : `tools-py/wc/supertm.py` (the original code of `SUPERTM.DRV` executed in Unicorn, x86 16
bits, on our calls), `tools-py/wc/scale.py` (reimplementation, compared with the original on
random cases : `scale.py SEED N`).

- **`TM.DRV`** : "OriginFX" graphics driver, 3 variants (blocks 0, 1, 3 ; block 0 = VGA : it
  programs the DAC, 3C8h ; block 1 : EGA sequencer). Table of 22 entry points at the head (words) ;
  `WC.EXE` copies them as far pointers (`0xf3f6` : `[0x80CE]`, `[0x80D2]`, then
  `[0x7A3E]` ... `[0x7A86]`, `[0x7A9A]`). Identified (block 0) : **6** `0xe86` = image without scale
  (format of the images, clipping ; `[0x7A4A]`, 221 calls), **7** / **8** = save / restore
  of a screen block, **14** `0x3a12` = line, **15** `0x1a37` = filled triangle, **16** `0x237f` =
  shaded triangle (Gouraud). No scaling in `TM.DRV` nor in `WC.EXE`.
- **`SUPERTM.DRV`** : engine of the scaled and rotated images, 3 variants (blocks 0, 1, 3 ;
  block 0 assumes VGA : linear chunky writes, **to confirm** by the loader of `WC.EXE`) ;
  sine tables at `cs:0x10`... Main entry of block 0 : **`0x15e9`**, C convention, far
  return : `(desc, x, y, image (far : block collection), index, angle (degrees), scale
  (0x100 = 1), flags)`. `desc` (inside DS) : segment of the buffer, table of the lines (read through SS:BP),
  clipping x0, y0, x1, y1. The callback `cs:[0xC]` locks the resource (pointer -> pointer).
- Dispatch (`0x16c0`) : `di` = octant of the angle (tables `cs:0x1d2` + `cs:0x33a` : 0, 2, 4, 6,
  48... by steps of 45 degrees) XOR flags ; scale < 0x100 -> table `cs:0x4ac[di/2]`, else
  `[di/2 + 4]` ; scale = 0x100 without angle nor flag -> direct copy (`0x71be`). 8 handlers
  per family : the symmetries of the square (flag 2 : horizontal mirror, 4 : quarter turn...), the
  intermediate angles by shearing (sine `cs:[0x10+angle]`, cosine `cs:[0x6a+angle]` ;
  x/y loops at `0x29af`...).
- **Without rotation nor symmetry (angle 0, flags 0) : exact rule, checked on 3 000 random
  cases (scales 1/256 to 4, images of 6 files, any positions and clippings) :
  0 pixel of difference with the original.** With s the scale (8.8), G and Ht the left and top
  extents of the image :
  - X0 = x - ((G*s) >> 8), accx = (-(G*s)) & 0xff ; Y0 = y - ((Ht*s) >> 8), accy = (-(Ht*s)) & 0xff ;
  - column c of the image (0 = left edge) covers the screen columns
    X0 + [(c*s + accx) >> 8, ((c+1)*s + accx) >> 8[ : empty (skipped), one pixel, or several ;
    line r likewise with Y0 and accy ; transparent pixels (outside the segments) not written ;
  - reduction (`0x1723`, `0x7f8`, `0x1a4f`) : 8-bit accumulator, one pixel written at each
    carry ; enlargement (`0x3627`, `0xdea`, `0x3916`) : bh + carry pixels per pixel, each
    line copied to the next ones : both come down to the rule above.
  - Limit of the driver : line lengths counted on 8 bits (`mul dh` on AL, counters `ah`,
    `bl`) : an image 256 pixels wide or more is drawn wrongly (cockpit of 320 px : never
    scaled) ; the ships and objects are at most 189 px.
- Flags used by the game : 0x10 (horizontal mirror), 0x20 (vertical), 0x30 (both) :
  dispatch `di` = octant XOR flags -> handlers 8 to 15 of the table `cs:0x4ac`.
- **Mirrors, quarter turns, rotation (2026-10-21)** : `tools-py/wc/scale.py` (`draw(...)`,
  `python scale.py N` : check by domain against the original code, random cases of which
  half clipped). **Complete (2026-10-21) : 0 difference on 45 000 cases** (`scale.py 5000` : 9
  domains, including all angles, mirrors and scales 2/256 to 4 near the edges, state included) :
  - dispatch : angle >= 180 -> angle - 180 and flags ^ 0x30 (half turn = two mirrors) ;
    `di` = angle case (0 : 0 degree, 2 : 1-89, 4 : 90, 6 : 91-179) + 8 if s >= 0x100 + flags
    (0x10 horizontal mirror, 0x20 vertical) ; |cos| and |sin| in bytes (255 = 1), tables
    `cs:0x10` and `cs:0x6a` of the driver (read in the player's file) ;
  - **0 and 180 degrees, mirrors** : per axis, from the opposite extent for a mirror, drawn from the
    bound (+1 in reduction, -1 in enlargement : asymmetry of the original) ;
  - **90 and 270 degrees** : lines of the image -> screen columns, columns -> lines ; extents and
    directions specific to each flag (combinations found by systematic search, checked) ;
    enlargement : starting fraction not inverted and extent + 1 in x (`0x11b5`) ; image outside
    the rectangle (`0x5860` downwards, `0x5a02` upwards) : the number of pixels left in a
    segment after clipping is tested as a **signed byte** (`or ah,ah / jle`) : a segment of
    128 pixels or more is not drawn (only its pixel cut by the arrival edge is, with the
    value of the first pixel) : columns are missing on the big ships (SHIP.V07, 130 to
    155 px) at 90 degrees, to reproduce ;
  - **rotation 1-89 in reduction without flag** (`0x1d55` ; `0x986`, `0x9f8`, `0x1f49`, `0x29a7`,
    `0x2a09`) : forward drawing by 8-bit accumulators : cos' = |cos|*s >> 8, sin' likewise ;
    rotated top-left corner (products truncated one by one) ; from one line of the image to the next, x
    goes back at the carry of `dl += sin'`, y advances at that of `dh += cos'` (line skipped without
    carry) ; within a line, the first pixel is written, then one pixel per step (x : carry of
    cos', y : of sin') ; a secondary step of the line (**signed** comparison of the bytes cos' and
    sin' : `cmp cl,ch / jl` : a peculiarity of the original) chooses the routine that fills the
    holes (also writes the previous pixel at the corner of a diagonal step) ;
  - **state kept from one call to the next** : this indicator (`cs:[0x4aa]`) is not reset
    before the first line : the first line of a rotation depends on the previous rotation
    (to reproduce in the game : a global variable) ; image entirely outside the clipping :
    rejected by the bounding box (8/16-bit arithmetic of `0x986`), state unchanged.
  - **rotation in reduction, all angles and mirrors** (quadrants 1-89 and 91-179, 4 flags) :
    same drawing, direction (sx, sy) per handler ; exact clipped drawing (`0x1fe3`, `0x2a32`...) :
    skip by division at the entry into the rectangle, exit counters, filling of the entry corner
    (not "the whole drawing restricted to the rectangle", which differs by one pixel in some corners) ;
  - **rotation in enlargement** (s >= 0x100, 16 handlers : 4 preparations x 4 loops,
    drawings `0x411f`, `0x4298`, `0x5cc1`, `0x5e40`) : each pixel becomes a parallelogram of
    horizontal segments (|cos| < |sin|) or of columns ; transcription at the level of the registers
    (carries, borrows, signed jumps, register remainder) ; image outside the rectangle : 8 clipped
    drawings (`tools-py/wc/enlarged_cut.py` : heads `0x4424`, `0x4c0e`, `0x61f0`, `0x696c`,
    segments / columns) : entry through an edge along the line (skip of a whole number of
    steps, then of the covered pixels of the image), phases entry edge / middle / exit edge,
    return to the unclipped routine when no edge is to be feared any more.
- **For the 68030** : these Python models are the specification ; the Falcon code may follow
  another organisation (tables, unrolling) as long as `scale.py` stays the reference to the
  pixel (compare its outputs with those of the Falcon on the same draws).

## Drawing of the objects of the flight (2026-10-21)
Static code, partly checked (tables read in WC.EXE). Arrays per object (words, indexed by
`bx = 2 i`, 61 objects `i = 0..0x3c`) in DGROUP.

- **Rendering** (`0x6b06`, once every `[0xB2]` turns of the loop) : `110B:00BB` (projection,
  `0x28d7b`), ..., then the objects : `0x8818` sorts the visible objects from the farthest to the nearest
  (depth `[bx-0x479E]`, list at `0x42E8`) ; `0x8897` **erases each object at its old
  place** (rectangle filled with the background colour `[0x2E25]`, `SUPERTM` entry 1 `[0x7A8E]`) :
  no erasing of the whole view ; `0x8939` draws (`SUPERTM` entry 0 `[0x7A8A]`, descriptor
  of the view `0xA812`) with x = `[bx-0x533C]` + `[0x3BE4]` (half width), y = `[bx-0x52BC]` +
  `[0x3BE6]`, image (far) `[2bx-0x38AC]`, view `[bx-0x44FE]`, **angle `[bx-0x414E]`**, **scale
  `[bx-0x470A]`**, flags `[bx-0x4836]` ; types 2 and 4 : image without scale (`TM` entry 9).
- Table of the entry points of `SUPERTM.DRV` in DGROUP : `[0x7A8A]` entry 0 (`0x15e9`, 29
  calls), `[0x7A8E]` 1 (`0x1532`, filling of a rectangle), `[0x7A92]` 2, `[0x7A96]`, `[0x7A9E]`
  (`0xf54c`).
- **Mathematical functions** (resident ; in the overlays, a segment < 178*8 multiple of 8
  is an index into the segment table of VROOMM, file `0x11840` : `tools-py/wc/target.py`) :
  `0x70a0` min, `0x70b2` max (signed words) ; `0x89ec` **fdiv(a, b) = (a * 256) / b** (32 bits,
  signed, truncated) ; `0x8a7a` **fmul(a, b) = (a * b) >> 8** (64-bit product, signed, truncated) ;
  `0x8e41` length of a 3D vector (approximation by pairs, to reproduce as it is) ;
  `0x8bcb` angle (arc tangent, degrees) ; runtime : `0:3676` 32-bit shift left, `0:3697`
  right.
- **Projection** (`0x28d7b`, objects `i`) : coordinates in the frame of the camera (3 long words at
  `0xCE9A + 12 i` : vx, vy, vz, made by `0x27cc0`) ; L = width of the view `[0x3BE0]` :
  - x = fdiv(fmul((L/2) << 8, vx), vz) >> 8 ; y = fdiv(fmul((L/2) << 8, vy), vz) >> 8 (same
    factor : square pixels) ;
  - D = length (24.8), R = radius `[bx-0x3C50]` << 8 (if R >= D : D = R + 1) ; **scale =
    max(min((fmul(fdiv((L/2) << 16, D - R), size `[bx-0x392E]`) >> 8), 0x2000), 0)** ; scale
    <= 4 : object not drawn ; depth = D >> 8 ; objects too far (`[0xC42A]`) or behind :
    x = 0x8001 (not drawn). Types 3, 4, 11-13 : continued through the table `cs:0x2692` (110B).
- **View, angle, flags of a ship** (`0x29246`, types 11 to 13) : two angles of the ship seen
  from the camera (`0x27262`, degrees) : elevation e and azimuth a ; band = e / 30 + 3 (rounded to
  +-15 degrees, 0..6), direction = (12 - a / 30) mod 12 (rounded) ; **logical view** (62) : band 0
  -> 0, bands 1-5 -> (band - 1) * 12 + direction + 1, band 6 -> 61 ; image = byte
  `[0x4174 + view]`, flags = byte `[0x422E + view]` << 4 (3 sets of 62 bytes : +0x3E for
  type 11 or the class `[bx-0x4008]` = 0x1B, +0x7C for the class 0x15). Set 0 : images 0-36,
  directions 7-11 = images of 1-5 with flag 1 (**0x10 : horizontal mirror**) ; set 1
  (ships symmetric top/bottom) : flags 2 and 3 (0x20, 0x30 : vertical mirror, both) ;
  set 2 : 16 images. **Angle (roll) computed for each ship at each image** (`0x273f4`,
  `0x8bcb`, 0..359, +-90 for the poles) : **the rotation of SUPERTM is used all the time**. Type 13
  (big ships) : image set loaded according to the view (`[bx-0x4020]`).
- These tables are data of the game : read in the player's `WC.EXE`, never copied.

### Model of the drawing of the view (2026-10-24, R1 : 0 difference)
`tools-py/wc/view.py`, checked by `check_view.py` : at each call of the original in the bench, the
model starts from the DGROUP and the buffer of the view at the entry and gives the same DGROUP (written fields) and the
same buffer at the return. **0 difference over 4 x 1000 steps** (4 opponents, ~12 000 calls), pixels and
memory.
- **Buffer of the view** : descriptor `A812` = segment, table of the lines (DS), clipping ; TrainSim :
  232 x 81 (clipping 0, 0, 231, 80), lines of 232 bytes, outside the VGA screen (copied to the screen
  later in the turn). Background `[2E25]` (191 ; changes at an impact).
- **Sort `0x8818`** : selection of the deepest (`[B862]`, unsigned ; the first in case of
  a tie) among the 64 unmarked objects (marks : words at `3C0F`, odd) ; stop at
  depth 0 ; kept : X `[ACC4]` != 0x7D00, type `[BD1A]` != 0, and type <= 4 or scale
  `[B8F6]` > 4 (signed). List at `42E8` (bx = 2 i), end -1.
- **Drawing `0x8939`** : `[3C8F]` = current object ; EX `[BC0E]` = X + `[3BE4]`, EY `[BC8E]` = Y
  `[AD44]` + `[3BE6]` (kept for the erasing) ; types 2 and 4 (distant objects, dust) :
  image `[BB02]` of the block `[9F46]` without scale (TM entry 6, `0xe86` : same rule as SUPERTM at
  scale 1) ; the others : SUPERTM entry 0 (image `[C754 + 4 i]`, view `[BB02]`, angle `[BEB2]`,
  scale, flags `[B7CA]`).
- **Erasing `0x8897`** (end of the turn, `0x6d76` ; otherwise `[B4]` set : the whole view, TM entry 11
  `[7A5E]`, `0x192f`) : list of the last sort, objects at EX, EY : SUPERTM entry 1 (`0x1532`) =
  **bounding box** of the drawing (`0x708`, table `cs:0x4ec` : 0 and 90 degrees in reduction
  `0x7f8` / `0x8be`, 8-bit products ; in enlargement `0xdea` / `0x11b5` ; rotations : the
  preparations of the drawing) clipped and filled with the background ; types 2 and 4 : TM entry 9 (`0x17cc`) =
  rectangle of the extents of the image. `scale.box`, `erase`, `erase_tm` :
  `scale.check_erasures` (0 difference, positions outside the view included).
- **State of the rotation** (`cs:[0x4aa]` of SUPERTM) : passed from one drawing to the next, also compared.
- **Other writes into the view** (cockpit, for R2) : gunsight (`0x2efa6` : TM entry 6, and entry
  8 = restore of a block), target marks (`0x2ea1d` : lines, TM entry 14), texts of the
  TrainSim (`0xd8de` : TM entry 0, ~5 pixels per call), top band filled with the background before them
  (`0x6ca0` : TM entry 17 `[7A76]`, (10, 10) to (`[A81A]`, 17)). Drivers : entry k of TM.DRV =
  word k + 1 of its table (6 = `0xe86`, 9 = `0x17cc`, 11 = `0x192f`, 14 = `0x3a12`, 17 = `0x37f2`).

### Cockpit, texts and instruments (2026-10-24, R2 : 0 difference)
Models : `tools-py/wc/cockpit.py` (view, gunsight, marks, texts of the TrainSim, start of the stage),
`instruments.py` (0x24bba), `wctext.py` (fonts, printf of the game, paragraphs), `pilots.py` (entries
of TM.DRV and SUPERTM.DRV on the memory of the PC), `pc.py` (the first MB, descriptors of buffers).
Check : **`check_pc.py [-p] [-t] [-w] OPPONENT STEP [SITE...]`** : at each piece of
the original (call of a function : from the call instruction to the next one, or whole function), the
first MB is copied into the model ; at the return, DGROUP (except the stack and the state of the sound driver), VGA
screen, palette (DAC), state of the rotation of SUPERTM and any byte written by the model must be
those of the original. `-p` : from the preparation of the mission (launch, start of the stage), `-t`
: the mouse aims at the opponent and fires, `-w` : pause between the waves forced. Sounds (0xb343) and
functions outside the model (loading of a block 0x72db, memory 0x10612 / 0x70c4, buffer of the view
0xdc35 / 0xe101) : recorded on the original and replayed (`MemPC.boundary`) ; music (0x7eeb) :
boundary without effect (only the writes of the model are then compared).
**0 difference** : 4 opponents x 600 steps (mouse that aims and fires), start of the stage, pauses.

- **Order of an image** (0x6ca0) : rendering 0x6b06 (objects, then **0x23c9e** : lock of a
  missile 0x234a7, marks of the communications target and of the target, gunsight, mouse
  cursor with its saved background) ; 0x221e2 (duration of the communications target) ; **0x6bfa** (TrainSim
  : "Score: ... Time: ... 1 UP" in the view, context 9EE6 ; pause : "Wave n complete. Bonus
  Points" as a centred paragraph) ; 0x23dcc ; **0x53bb** (view copied to the screen by segments : the
  table of the views of the cockpit gives the shape of the window) ; **0x23de7** (background of the cursor restored,
  marks erased in the background colour, cursor of the messages) ; top band of the view filled
  (0x6cd6, TM 17). Then, at each turn of the loop (0x6ee3), **0x24bba** : choice of the target
  (0x240b1 : candidates 0x23f78, the nearest of the enemies), random failures (0x2deda, 1 / 250),
  gauges (0x21636 : two images, empty and full, clipped by the descriptor A854 ; fuel,
  guns, shields and armour), lights (0x21d42, redrawn when they change ; blinking
  0x21ce6), radar (0x231de : colour under each dot read, TM 13, and restored at the next turn),
  speeds (text fields 0x21889 : text then background up to the end of the previous one), left
  and right screens by modes (0x24a1f : mode 1 weapons 0x225d3, mode 3 "AUTO TARGETTING" 0x25480 /
  0x2575d : target, distance, silhouette in 4 parts and shields).
- **Start of the stage** (0x3ea73, view 0) : screen cleared (2E16), image 0 of block 0 of PCSHIP.Vnn
  (class + 0x11) at the origin, colours of the lights and of the background of the view (DAC, 0x3e9f7), four
  fixed lights (block 4, 0x245c7), left and right screens, radar, geometry of the view,
  buffer of the view (232 x 81) allocated.
- **Texts** : context [80CC] (descriptor, x, y, font, colours 1 and 2, buffer, alignment) ;
  printf of the game 0x10990 (%X %Y position, %F %B colours, %d %u %D %U %x %c %s %S, %P paragraph ;
  0x109b2 : into the buffer of the context) ; character 0xd8f2 (TM entry 0 : direct copy if the
  colours of the context are those of the font, otherwise recolouring through the table of the driver,
  0xFF transparent ; new line before x1) ; paragraph 0xd5a9 (lines broken at the spaces,
  left / right / centre ; justified `0xd72f` : the spaces at the start and the first word as they are,
  then the room left shared between the next spaces, the quotient `80F2` each and one more pixel for the
  first ones, the remainder `80F1` ; not the last line of a paragraph nor one that does not fit) ; new line
  `0xd955` at the bottom of the area : the area scrolls up by the font's height (`0xd996` : TM entry 1 copies a
  line, entry 2 fills one ; the lines from y1 - h + 1 filled with colour 2, cut at y1 : the last line, y1, not
  cleared ; y kept).
- **Drivers** (TM.DRV, entry k = word k + 1 of its table) : 0 character, 5 DAC register, 6 image
  without scale, 7 / 8 save / restore of the rectangle of an image, 9 erasing of this
  rectangle, 11 filled clipping, 12 point, 13 read of a point (0xFF00 + colour, 0xFFFF
  outside), 14 segment (horizontal, vertical, oblique ; clipped : `0x3ce7`),
  17 filled rectangle, 18 frame ; SUPERTM : 0 drawing, 1 erasing, 2 bounding box, 3 copy of
  the view by segments.
- **Peculiarities reproduced** : uninitialised `si` read by 0x2deda (register of 0x6e29 : [8501]
  before the loop) ; 16-bit products (x^2 + y^2 of the lock) ; negative indexes (target -1) ;
  0x8b45 / 0x8ae9 outside 0..359 read outside the table ; target marks as corners (a sixth
  of the sides + 1) or as a frame (manual lock 6641).
- Outside the model (rare, to do when needed) : modes 0, 2, 4 to 8 of the screens, cursor of the messages
  (0x24660), views 1 to 7 ; (messages of the screens, navigation, radio : done, section "Navigation
  points and radio").

## Bench of the original (2026-10-22)
`tools-py/wc/bench.py` : **the whole WC.EXE executed in Unicorn** (x86 16 bits, real mode), with a
minimal DOS and BIOS written in Python ; reference for the reimplementation of the logic (and
reference VGA image). Observed : intro, menus, bar, TrainSim and combat identical to DOSBox
(counters, target "Salthi", distance), two runs of the same script -> identical states.
- **Loading** : MZ, PSP at `0x0820` (image at `0x0830` : DGROUP = `0x1231 + 0x830 = 0x1A61`),
  environment, all the rest of the memory to the program (the game makes its heap of it through `4Ah` ;
  no `48h`), no EMS nor XMS ("No Expanded Memory Detected" : the game does without).
- **Interrupts** : `int n` always through the vector table ; initial vectors to
  `F000:4n` where a breakpoint executes the service in Python, whether reached through `int` or through a
  handler of the game that chains the old vector (the game hooks `int 21h`, `08h`, `09h`, `24h`,
  and VROOMM `3Fh`). Return like DOS (ip, cs popped, current flags, IF of the caller).
- **Clock** : 60 Hz (the game sets the PIT to it), one tick every 66 666 instructions (= GOG's DOSBox
  at 4000 cycles) ; pending hardware interrupts like the PIC, delivered as soon as IF = 1
  (the music driver masks for a long time). Channel 0 of the PIT read in a loop by `STRAX.DRV` (waits
  between AdLib writes, `388h`/`389h` ignored) : counter that goes down at each read.
- **Video** : mode 13h (A000:0000) ; DAC through `3C8h`/`3C7h`/`3C9h` (fades : read back through `3C7h`) ;
  **base of the CRTC read at 0040:0063** (wait for the retrace on `[0x63] + 6` = `3DAh` : to fill in).
- **Keyboard** : the game has its own `int 9` handler (`111E:02C6` : reads `60h`, keeps a table
  of the keys, does not chain the BIOS) ; the bench injects press then release (code | 0x80).
- **Mouse** (`int 33h`, functions 0, 3, 4) : the game reads the position (x from 0 to 639) and puts it back
  at each image (`AX=4`) ; cursor of the game at **DGROUP:84A4 / 84A6** (x, y in pixels) ; the bench
  aims by feedback (`aim`) then clicks. The TrainSim is flown with the mouse (one read per step).
- **Flight step** : breakpoint on the update (file `0x5515`) : DGROUP saved at each
  step (`-p states.npz`, `tools-py/wc/state.py`). **Time counter of the TrainSim : DGROUP:9D96**, -1 at
  each step (confirmed on all the steps : the breakpoint does count the steps) ; ~20 steps/s of
  game, like DOSBox.
- **Path to the combat** (`tools-py/wc/scripts/simulator.txt`, 2 370 ticks, ~8 s of computation) :
  Esc x 3 (intro), click "Start Vega Campaign" (170, 55) : **a new campaign starts at the
  TrainSim** (scripted explosion and "Game Over", as the manual says), name and callsign on the
  keyboard, score table, Return -> bar ; TrainSim on the left (50, 120) ; "SELECT ENEMY" : Salthi
  top left (72, 45), Dralthi bottom left, Krant top right, Gratha bottom
  right. Combat : Time ~2 400 at the start.
- GOG's `WINGCMDR.CFG` ("v a904 z") : AdLib (music "Full music will play").
- Fields decoded by `state.py` (to confirm : fields of the drawing, see above) : at step 331,
  object 1 class 9 at a depth of 1 078 = "Range: 1078 m" of the Salthi on the screen ; class 59 :
  star dust ? class 55 : shots ? Positions and speeds in the world : to find
  (next step : the update `0x5515` and its calls).

## Flight logic : positions, orientations, speeds (2026-10-22)
Found through the code (overlays 110B, 112A, 1135 ; `tools-py/wc/target.py` resolves the far
calls) and confirmed on the bench (`bench.py -p`, `state.py`, TrainSim against a Salthi). Tools :
`tools-py/wc/writers.py SCRIPT [N]` (which functions write position, speed, axes during
N steps ; overlays found by approximate comparison, their far calls being relocated at
loading time), `tools-py/wc/step_calls.py SCRIPT [DEPTH]` (call tree of a step).

**State of an object** (DGROUP, object i from 0 to 60 ; the player is object 0) :
| field | address | format |
|---|---|---|
| position (world) | `A9C2 + 12 i` | 3 signed long words, 24.8 |
| speed | `CAE2 + 12 i` | 3 long words, 24.8, units per step |
| right / up / front axis | `AEB6` / `B1B6` / `B4B6` + 12 i | 3 long words, length 256 (orthonormal) |
| set speed | `B9F6 + 4 i` | long word 24.8 (shown x 10 : 20 -> "200") |
| pitch / yaw / roll | `BF42` / `BD9A` / `D1AC` + 2 i | words, degrees per step |
| type | `BD1A + 2 i` | 2 star, 4 dust, 5, 7, 8 (shots, impacts ? to confirm), 11, 12 ships |
| class | `BFF8 + 2 i` | index into the table of the classes (player of the TrainSim 0, Salthi 9) |
| flight state | `CA56 + 2 i` | -1 normal ; 1, 3, 5, 6, 9 : to study (ejection, explosion ?) |
| camera frame | `CE9A + 12 i` | 3 long words (projection, see above) |
- **Table of the classes** : `DGROUP:49DC + 0x6F x ship_class` (111 bytes per class ; loaded from the
  files of the game, to confirm which) : `+0x1C` long word = **acceleration** per step (24.8) ;
  `+0x14` word : used for the ejection speed (to confirm).
- **Vector computation** (110B) : `0x27038` c = b - a ; `0x26faa` c = a + b ; `0x2707f` vector x
  scalar (fmul) ; `0x273f4` dot product (sum of fmul : an axis of length 256 gives a
  24.8 component) ; `0x2748e` cross product ; `0x2754f` normalisation (length 256) ;
  `0x8e41` length (approximate, to reproduce as it is) ; `0x8a7a` fmul, `0x89ec` fdiv.
  Sine / cosine in degrees (`0x8b45` / `0x8ae9`, table of 91 words at DGROUP:3C92, 256 = 1).
- **Rotations** : `0x27641` (pair up / front : **pitch**), `0x277cc` (right / front :
  **yaw**), `0x27957` (right / up : **roll**), by an angle in degrees (cos / sin of the
  table) ; wrappers `0x27d1f`, `0x27d50`, `0x27d81` (object, angle), then `0x27c33`
  (reorthonormalisation : right = up x front, up = front x right, normalisations).
- **Into the camera frame** (`0x27cc0`) : relative vector (`0x27038` : position of the object -
  position of the camera), then its dot products with the three axes of the camera.

**One flight step** (`0x5515`) :
1. `0x55be` (resident) : maintenance (every 32 steps, every 16 steps : to study) ;
2. `112A:0070` (`0x2acf9`) : to study (weapons ? `0x2acd3` x 4) ;
3. **`112A:0043` (`0x2b06b`) : the objects** (after `0x450da`, overlay 11E9) :
   - first pass, i = 0 to 60 : type 1 -> `0x434cf` ; type > 3 -> `0x2b67b` (types 5 to 12 :
     objects placed relative to another : position = position of the other + front axis x k) ;
     type >= 8 -> `0x2b89d` (to study) and **`0x2b155` : rotations** (pitch, yaw, roll
     applied if not zero, each **brought from 1 towards 0** after use, `0x28ca3`) ; then, except
     objects 0-9 in state 9 : objects 1 to 60 -> `0x2c0d0` (to study : AI ?) ; ships (0-9, type
     >= 11, except the player) -> `0x2ceb6` (autopilot / AI, overlay 1135) ; type 12 ->
     `0x2fd92` ;
   - second pass, i = 0 to 60, type > 3 : **`0x2b1e0` : speed then position**, then for the
     types >= 12 `0x2fcbe` (recharges : shields, energy ? to confirm) and `0x2fc93` ;
4. `112A:0025` (`0x2988d`) : to study (camera ? vector copies) ;
5. `0x8247` (resident) : to study (shots ? uses vectors and projection) ;
6. step counter `[0xC0B8]` + 1.
- **`0x2b1e0`, speed of a ship** (types >= 11, states < 5) : target speed T = front axis x
  set speed ; D = T - V, L = |D| ; if L > 0 : A = acceleration of the class (`0x26bda` : + one third
  for the objects 0-9 whose byte `DGROUP:D1A2 + i` exceeds 8), at least 0x500 if `0x44df8(i, 1)`
  (afterburner ? to confirm), doubled in states 1 and 3 ; weighted by the alignment of D
  with the front : A' = A x (cos + 2) / 2 (cos = D.front / L in 8.8 : A / 2 backwards, 1.5 A
  forwards) ; **V += D x min(A' / L, 1)** (`0x26db6`). States 5 / 6 : other cases (to study).
  Then, **for any object of type > 3 : position += speed**. The player (i = 0) keeps the
  acceleration step at `DGROUP:BB82` (display ? to confirm).
- **Order confirmed on the bench** : the state saved at the entry of step k+1 satisfies position(k+1) -
  position(k) = speed(k+1) (speed updated, then added). Salthi : set speed 30 then 30 ->
  37.6 -> 45.2 -> 48 (raised by the AI), |speed| 30 -> 37.5 -> 41.9 -> 44.3 -> 47.3 -> 48 ; speed
  always along the front axis once reached. Pitch 12 (AI) : the front axis turns by
  11.9 degrees at the next step.
- **Player** : rotation through the same speeds (pitch, yaw, roll), given by the
  controls : see "Controls of the player".
- Objects of the TrainSim (a snapshot) : 0 player (type 12, class 0, speed 20 along the
  front), 1 Salthi (12, 9), 2 (11, 28 then 5, 48), 10-13 type 8 class 24 (speed 190 towards the
  player : shots of the Salthi ?), 14-15 type 7 class 55 (follow the player), beyond : type 2 / 4
  (stars, dust).

### Model of the movement (2026-10-22) : `tools-py/wc/flight.py`, 0 difference
Reference for the 68030 : fixed point to the bit, tables read in the player's `WC.EXE`
(initial data of the data segment, file `0x13510` + address : identical during the
game). **Check : `tools-py/wc/test_flight.py [N [STEP [SEED]]]`** (~15 s) : 1) the
original functions called in the bench (combat reached, overlay 110B found in memory) on
N draws : fmul, fdiv, sine, cosine, length, cross product, normalisation, rotations,
reorthonormalisation, pitch / yaw / roll wrappers of an object ; 2) the real steps of the combat
(STEP steps, the player manoeuvres with the mouse) : entry and return of `0x2b155` (rotations) and
`0x2b1e0` (speed, position) for each object. **Result : 0 difference** (2 000 draws per
function ; 2 664 rotations of which 798 not zero ; 7 456 movements of which 904 with acceleration).
- **fmul** (`0x8a7a`) : absolute values, 64-bit product, `>> 8`, 32 bits kept, sign put back
  (truncation towards 0). **fdiv** (`0x89ec`) : absolute values, long division of 32 rounds (leading
  zeros skipped) then 8 rounds where the outgoing bit of the quotient does not enter the remainder, sign put back.
- **Cosine / sine** : table of 91 cosines (DGROUP:3C92, 256 = 1), quadrants by symmetry ;
  `0x8b45` cosine, `0x8ae9` sine ; negative angle + 360.
- **Length** (`0x8e41`) : absolute values ; biggest component M, then hyp(hyp(M, b1),
  b2) (x max : z then y ; y max : x then z ; z max : x then y) ; hyp(A, B) = (A x f) >> 8 (unsigned),
  f = factor of the table : ratio q = B / A in 8.8 by a 16-bit division after
  scaling (A and B brought below 16 bits ; otherwise B normalised to the left up to 8 times and A shifted
  by that much less), then nearest key in a binary tree (root : key `[4060]`, links
  of node 0x2A ; keys DGROUP:4008 + 2 n, left / right links 3F54 / 3F55 + 2 n, end 0xFF ;
  factor 40BC + 2 n ; A zero : `[416E]`).
- **Rotations** : pitch a' = a.cos - b.sin, b' = a.sin + b.cos (a = up, b = front ; roll :
  a = right, b = up, same code) ; yaw a' = a.cos + b.sin, b' = b.cos - a.sin (a = right,
  b = front) ; then reorthonormalisation. A zero rotation speed is not applied by
  `0x2b155` (the wrappers, however, rotate and reorthonormalise even for 0).
- **Acceleration of the classes** (`+0x1C`) : player of the TrainSim (class 0) 819 (3.2 per step), Salthi
  (9) 972, class 28 : 1 433.
- Outside the model (35 calls out of 7 491) : ships in state 1, 3, 5, 6 (ejection, explosion... : to
  study). The roll does not appear in this combat (neither the AI of the Salthi nor the mouse) : checked
  only through the direct calls.

### Controls of the player (2026-10-22) : `flight.py`, 0 difference
Found with the bench (writes of the rotation speeds and of the set speed of the player, chain of the
calls through BP) ; checked by `test_flight.py` on real steps where the player manoeuvres (random mouse,
right button, stick keys, Shift, speed, afterburner) : 0 difference (seeds 2, 3, 4 :
up to 1 000 combat steps ; stick on the keyboard ~300 calls of which ~150 with Shift, mouse with and without
button, set speed, afterburner, rotations of the player including roll).
- **Order** : the flight loop calls `0x6347` (controls) before the update `0x5515` :
  `0x5aed` (event queue : mouse, keyboard, joystick -> stick), `0x5a2e` (stick -> rotation
  speeds), then dispatch on the pressed key (`DGROUP:6609`, PC code ; `660A` : that
  of the previous step ; Ctrl / Alt / Shift read in the key table of the int 9 handler,
  segment `08EE` : `+0x122 + code`).
- **Stick** : `DGROUP:C3AA` pitch, `C3AC` yaw, `C3AE` roll, notches from -9 to 9.
  - Keyboard (`0x5725`) : arrows up / down (pitch), left / right (yaw), `.` / Del
    (roll +), `,` / Ins (roll -), keypad 7 9 1 3 : diagonals (two keys), keypad 5 : stick
    centred. Per step, while the key is held : opposite direction -> 0 ; Shift -> +-9 ; below 9 :
    +1 ; at 9 : +1 if the previous key is released, otherwise -1 (the stick oscillates 8 / 9).
  - Mouse (branch of `0x5aed`) : cursor relative to the centre of the view (rectangle
    `DGROUP:A816..A81C`, x + 1) ; notch = rank of the first threshold exceeding the offset (x thresholds
    `DGROUP:00D1` : 10, 37, 52, 57, 62 ; y `00DD` : 5, 18, 27, 35, 38), +-8 at 4 pixels from the edges,
    bounded to +-8 ; without button : yaw = x notch, pitch = y notch ; button (bit 4 of the event) :
    roll = x notch, and the set speed varies by -y notch / 2.
- **Rotation speeds** (`0x5a2e`) : maximums of the class of the player (`DGROUP:C242` ; table of the
  classes `+0x20` yaw, `+0x22` pitch, `+0x24` roll ; class 0 of the TrainSim : 8, 9, 8 ; Salthi
  14, 12, 22 = the "Maximum Yaw / Pitch / Roll" of the manual, in degrees per step) : pitch = max x
  stick / 8, yaw and roll = -(max x stick) / 8 (product truncated to 16 bits, division towards 0).
  State 8 : if `BB8E` = -1, exit when the three maximums exceed the speeds, otherwise the stick
  brakes (subtraction).
- **Set speed** : + / - (codes 0x0D / 0x0C ; with Ctrl : another setting, `DGROUP:B2`) at each step
  while the key is held : `0x2fe2e(+-1)` -> `0x2d09b(0, +-256)` : set speed + delta,
  bounded by the maximum speed (`DGROUP:AE60 + 2 i` << 8 ; recomputed by `0x26b0d` : speed of
  the class x (4 - byte `C3A0 + i`) / 4, 5 without fuel) then by 0 ; control out of order
  (`0x222c0(0)` : draw 0..15 < damage `D24C`^2) : delta - 2 and a sound. Backspace :
  set speed = 0.
- **Afterburner** : Tab (`0x2fe88`) if there is fuel left (`DGROUP:BE6C + 4 i`, long word) :
  `0x2f80d(0, 8)` : if |speed| < 5 x speed of the class (`+0x14`, + one third for the objects
  0-9 whose byte D1A2 exceeds 8) << 8, state 1 (`0x4588f`) and timer `C68A` = 8 (Tab held :
  extended by 2 when 2 steps or fewer are left). In state 1, `0x2b1e0` aims at front x ((speed of the
  class x 2 + 40) << 8), acceleration doubled, -200 of fuel per step ; timer at 0 : state -1,
  the set speed takes over again. State 3 : zero target speed, -140 (not met). `0x26b7d` (fuel)
  tests a constant address instead of the value : the maximum speed is never recomputed there
  (to reproduce).

### Input module `0xcfc` and flight loop (2026-10-24, disassembled)
The loop `0x6ec3` calls at each turn `0x6347` (controls : `0x5aed` then `0x5a2e`, dispatch
on the key), `0x5515` (step), `0x6ca0` (rendering `0x6b06`, time of the TrainSim `0x6bfa`, pause between
the waves `C4`), then the cockpit `0x24bba`. `0x5aed` reads the input module (segment `0CFC`,
in DGROUP `84A4..8510`) :
- **Event queue** of 16 bytes (8 words : class, code, y offset, time (2 words, counter
  `84B4` of the clock handler), buttons, x, y ; head `84E0`, tail `84E2`, bounds
  `84E4..84E6`, count `84AE` ; queue full : the oldest is lost).
- **`0xcfc:0x7d0`** (flags `0xff`, called at the head of `0x5aed`) : empties the queue, then rebuilds it
  from the state of the moment : one class 3 per pressed key (table of int 9, segment `08EE`
  `+0x122 + code`, from code `0x7F` to 1 ; not Ctrl `0x1D` nor Alt `0x38`, but Shift yes) ; mouse
  (`0xe5a1`, int 33h function 3, x / 2) : buttons changed -> class 2 (press) or 1 (release),
  code 1 left, 2 right, 3 middle (the position is then noted : no movement this step),
  movement -> class 13 (code = x offset, y offset) ; joystick callbacks (class 6) ; then
  removes the first event (`0xd8e:0xa`) and returns it. Empty queue : only the class (0) and x, y
  are written, the other words stay those of the buffer (stack of `0x5aed`).
- **`0xd8d:0`** (`0xe456`, posts an event) : `0x5aed` puts back at the end of the queue the removed event
  (class, code, y offset ; time, buttons and position of the moment). Buttons (`84DA | 84DE`) : bit 0 a
  button, bits 1-3 left, right, middle ; bit 4 double click (press less than `[84C0]` = 20 ticks
  after the previous one, the y offset becomes the code of the previous press).
- **`0xcfc:0x795`** (state of the control n) : n if an event of the queue is of class n
  (low byte), otherwise 0. `0x5aed` asks for 6, 13, 3 | 5, 2.
- **`0xb87:6`** (cursor put back, int 33h function 4) : the mouse is put at the centre of the view ; the
  movement appears at the next step.
- Decoy of the player (Return, `0x6347`) : `0x2f67e(0)` -> `0x2f228` -> **`0x2244c`** (weapon launched
  in the cockpit : `8D9E` type, `76D` image ((type + 0xE8) x 2 + 1, -1 without cockpit), `8CC2` / `8CC4`
  position : hardpoint `6452 + 4 x hardpoint` + `8DE6` / `8DE8`, `76E` = 3) -> `0x2c9c0`
  (removal), `6632` = -1, **`0x24fad`** (choice of the weapon : the first of the same type, otherwise the
  first that is not a gun ; with a choice, the next one neither gun nor of the same type ; byte +5
  of the weapon : 0 chosen, 1 the old one ; then `0x221a9` if the screen is in mode 1). `6626` = the
  decoy ; `[6643]` = 1 : camera on the decoy (`0x2a1bd`, not modelled). Models : `ia.F_2244c`,
  `ia.F_24fad` (0 difference, `check_ia.py -k`).

### Preparation of a TrainSim mission (2026-10-24, bench : in progress)
For the Falcon to build the state of the first step itself (instead of a captured state), it needs
what the original does between the choice of the opponent and the first step, and what it did before.
- **Measured differences** (bench, `scripts/simulator.txt`, DGROUP compared) : file WC.EXE -> program
  loaded : 37 zones (relocated segment pointers, uninitialised zone `D6B0-FFFF`, stack) ;
  loaded -> screen of the choice of the opponent : 8 779 bytes (menus, campaign, and the scripted flight of the
  start of the campaign : explosion and "Game Over") ; choice -> first step : 4 436 bytes. Among the
  ~6 150 bytes read or written by the flight loop (model, 40 states x 40 turns) : 1 902 changed
  by the menus, 1 336 by the preparation of the mission ; none by the loading.
- **Files read after the click** : `MODULE.000` (the mission : waves and pilots, `687C-95C3`),
  `COMMUNIC.DAT`, and images (`OBJECTS`, `SHIPTYPE.V29` / `V00`, `PCSHIP.V04`, `COCKPIT`,
  `WINGMEN`) ; before : `CAMP.000`, `BRIEFING.000`, other `SHIPTYPE`.
- **Sequence** (function of the missions, segment `03BE`, `0x503b..0x5344` : parsing of a list
  of commands at `DGROUP:89C6`, `0x17ad` = atoi) : TrainSim -> **`0x305c7(a, b)`** (preparation :
  `0x4a0:0x43`, `0x4f8:0x25`, `0x4f8:0x39` -> `9D88`, `5D57` = `5CE8`, **`0x30627`** (waves :
  `0x2cacc` records, `0x314aa` placement, `0x307f9`...), `0x4f8:0x4d(class C242, 4 without a)`), then
  the loop **`0x6e29([C0])`** : `B0` = 1, cursor, `0x3f6f7`, `0x30e9f(pilot)` (`[C0]` = -1 :
  pilot of the record `9560`), `0x2a1bd(0, 0)` (views of the camera), `0x27bc4(0, 0x3E)`, `0xb87:6`
  (mouse at the centre), `C6` = `AE` = 0, then the turns `0x6ec3`. Before the first counted turn,
  `0x6d7d` plays a step (`0x5515`) and a rendering (`0x6b06`).
- Call tree (`calls` of the trace) : ~110 functions under the preparation, part of them
  library (copies `0xabcc`, file reads `0x72db` / `0x10612` / `0xa03d`) and
  display ; about twenty already modelled.
- **The TrainSim does not go through the function of the missions** : its function (overlay `11C4`,
  `0x419ee`) plays 4 stages (`[3079]` = 0 to 3) ; each one (`0x41adb`) : `3077` = 1, `0x6b9b` (time),
  **`0x305c7(0, [3079])`**, **`0x3b4ee`** (launch : block 1 of file 9, `AC` = 1, view 0 imposed
  `0x2a1a4`, up to 40 steps `0x6d7d` = `0x5515` + rendering `0x6b06`, the name of the mission
  growing : `0xc800 / size`, size from 400 to 100 by steps of 10 ; a key stops it),
  `0x221a9` (0, 1), then the loop **`0x6e29([307B])`** whose start plays `0x3f6f7`,
  **`0x30e9f(wave)`** (ships 1-9 freed, `0x487be`, `0x30dfc`, ships of the wave
  `0x3166d`, state of the next waves, positions of the navigation points `0x22b25`, wingman
  `0x304a9`), `0x2a1bd(0, 0)` (already view 0 : no effect), `0x27bc4(0, 0x3E)`, cursor at the centre.
  Stage won : `[3079]` + 1 ; lost : `AE` = 4.
- **File of the missions** (`0x3601a(a, b)`) : number at `1E6E + 2 x [9D90]` (`0xF` : MODULE.000),
  name in the table of the files (`[8A54] + 16 n`) ; blocks 0 to 5 copied : record of the mission
  (`955C`, `0x18`, at index `4a + b`), 16 waves (`687C`, `0x4D` each, `64a + 16b`), `9156`
  (navigation points : records of 0x40 bytes, end -1, `0x400`), 32 pilot records (`6E80`,
  `0x2A`), `959C` (`0x28`), `9574` (`0x28`, per series).
- **Navigation points** (`0x31c3e`) : table of 0x19 bytes at `D256` (x, y of the map =
  position / 100 / 256, type, index, pointers, position), selectable at `C462`, count
  `BD18` ; the first chosen by `0x229d5` (navigation map : outside the model for now).
- **Scenery** (`0x2a893`, at each change of view) : objects `0x22-0x29` (class `0x3B`) around
  the camera, at random ; `0x2A-0x30` (type 2) far away in a random direction.
- **Space dust** (`0x2a9a6`, at each rendered image) : saves the reference point of
  the previous image (`B856` <- `BE1A`), new point = front of the camera x 200 + its speed x
  20 ; then the first scenery object 0x22-0x30 that left the screen is put back (only one per call) :
  type 2 far away on the side where the player turns, type 4 in front of the camera (random distance, farther
  when it moves forward), two chances out of eight. It draws random numbers : part of the logic.
- **Overlays, for the analysis** : in the code of an overlay, the segment of a far call is an
  index into the **segment table** (image + `0x10640`, one word per 8-byte entry) :
  `0x478` -> stub `1135`, `0x438` -> `10F0`, `0x430` -> `10C8`... The manager loads and
  **moves** the overlays during the game (return addresses corrected in the stack).
- **Fields read by the loop but written by image or cockpit functions** (to provide by
  the Falcon) : `0x3ea73` (view : scale `3BE0`, rectangle `A816..A81C`, offsets of the cockpit
  `8DE6` / `8DE8`, shake `9EFC`, rectangles `A868..A886`), `0x3f068` (cockpit of the class :
  `0769..076C`, modes of the screen `BF32` / `BF3A`, `D1A0`), images of the classes (long word +0x67 :
  tested against zero and copied by the logic ; `0x3f587`, `0x307f9`, `0x3e96f`).

### First mission of the campaign (2026-10-25)
- **Path** (`tools-py/wc/scripts/campaign.txt`, bench) : like the TrainSim up to the bar, then the
  barracks (back door on the right, 295, 70), "Mission Hangar" (300, 50) : briefing of mission 1
  of the Enyo system (Halcyon, Spirit as wingman, 3 navigation points ; ~6 000 ticks), take-off
  (SCRAMBLE), flight (first step at tick 8 620 ; cockpit of the Hornet, `PCSHIP.V00`).
- **Bench** : the overlay manager reads code again over zones already translated by Unicorn ;
  without emptying the translation cache after each file read (`ctl_remove_cache`), the
  take-off jumped into the void (apparently corrupted stack). A hook set on the way
  does not see the already translated code either : `ctl_flush_tb()` after setting it.
- **Sequence** : the function of the missions (`0x503b`) loops on **`0x40514`** (overlay 11BF) :
  ... `C242` = class of the player, **`0x305c7(C256, C255)`** (series, mission : **1, 0** for Enyo 1 ;
  the TrainSim is series 0 of `MODULE.000`, 16 series of 4 missions), **`0x3c0bb`** (launch :
  music, `9D58` = block 7 of file 1, `AC` = 1, view 0 imposed, sound, up to 25 steps `0x6d7d` with
  the launch tube `0x3c000` ; a key stops it), then **`0x6e29(-1)`** (wave of the record of the
  player) ; its returned value (end of the mission) dispatches what follows (`0x40609`).
- **Controls of the step outside the TrainSim** (`0x6347`, `3077` = 0) : jump table (cs `0x3be`) for the
  keys 1-9 (radio answers), E (ejection), A (autopilot), S, H, C (radio), V, B,
  N (map), M, F1-F9 (views), F12 ; all join the common part (`0x67a6`) ; without a new
  press, nothing.
- **Keys of the campaign** (detail, 2026-10-29) : 1-9 (2-10) `0x6607` : new press, right screen
  in mode 4, view 0 (`6624`), key - 2 < `[AD8]` -> **`0x25ed8(key - 2)`** ; C (0x2E) `0x647d` :
  message in progress (`0x221c4`) -> `0x26004` ; otherwise right screen not in mode 4 -> `0x24c6d(1, 4)`,
  otherwise `0x25a64` (menu closed) ; S (0x1F, with Ctrl) : sound (`0x8418` / `0x8427` according to `654`) ; H
  (0x23) : `[662C]` (the wingman) not in formation (tactical mode `CDE2` != 8) -> `0x267f7(0, 662C, 9)` ;
  V (0x2F, without Ctrl) : `ADF` (video images of the faces) toggles, message `0x271` / `0x288` ("VIDEO
  IMAGES SUPRESSED" / "ENABLED" : `0x23ee1`, colour 2E1A / 2E1C, 20) ; B (0x30) : the wingman in
  formation (`CDE2` = 8) and `0x45afa(0, 0x36b0)` -> `0x267f7(0, 662C, 7)` ; N (0x31) :
  `0x24c6d(1, 5)` (map) ; M (0x32, without Ctrl) : `0x62e7` (`ADC` = (ADC + 1) % 5, "MESSAGES SPEED IS
  NOW %d." through `0x61db`) ; F1-F7 (0x3B-0x41) : views
  `0x2a1bd(0 / 2 / 1 / 3 / 4 / 0xE / 7, 0)` (F7 : if there is a target `C284`), `C6` = 0 ; F8 (0x42) :
  `6643` toggles (message `0x29D` / `0x2AF`) ; F9 (0x43) : `0x5f6c`, `0x2a1a4(4, [6600])` ; F12
  (0x58) : `0x4843d`.
- **Radio (VID-COM, right screen mode 4)** : stack of the modes per screen (`BF32 + 8 i + 2 [D1A0 + i]` ;
  `0x220c6(i, m)` pushes, `0x220fc(i)` pops, `0x22048(i, m)` replaces the base). `0x24c6d(i, m)` :
  view 0 ; failure (`0x222c0(3)`, or `(4)` for m = 4 : random(15) < level^2) -> error message
  `0x222fa(i, 0x17)` ; otherwise sound `0x5de` (`0x24c1c`), if the mode changes : `0x24c3d` (stacked modes
  returned), `0x221a9(i)`, m = 4 : **`0x25e36`**, otherwise `0x22048(i, m)` ; `0x24a1f`. State of the menu :
  `ADD` (0 nothing, 1 recipient, 2 message), `B03` recipient, `AD8` options, `ADA` (0 : to redraw),
  texts `[8EC8 + 2 k]`, values `8E89 + k` (7 at most), title `[8E4A]` (text `8E4C`), `ADE` radio
  silence. `0x25e36` (new mode 4) : not in mode 4 -> `0x25dfc` (no message in progress and a
  possible recipient (`0x25aba` : wingman `662C` != -1, or valid target `C284` `0x451dd`) : mode 4
  pushed, `ADD` = 1, empty options, `0x25dc4`) ; in mode 4 : screen cleared (`0x2211a(1)`), title
  (`0x7597`, context 9F24, at (`9F4E`, `9F50`)), options "\n%d %s" (`0x10990`), image 0x19 of
  `[A822]` at (`9F4E` + 0x24, `9F50` + 0xA), `ADA` = 1. Each turn in mode 4 : `0x25f58` = `0x25dc4`
  (menu rebuilt according to `ADD` : 1 `0x25aea`, 2 `0x25bdc` ; `ADA` = 0 -> `0x221a9(1)` : redraws). Addition
  of an option `0x25993(wctext, value)` (different from the previous one at this place -> `ADA` = 0) ;
  `0x259de(k)` : message k (texts `[AE9 + 2 k]` : 0 "Never mind...", 1 "Attack my target!", 2 "Help me
  out here", 3 "Return to base.", 4 "Die furball!", 5 "Slag off!", 6 "Bite it cat face.", 7 "Break and
  attack.", 8 "Keep formation!", 9 "Form on my wing.", 10 "Keep radio silence", 11 "Broadcast freely",
  12 "Request Landing"). `0x25aea` (recipient ; title "VID-COM SYSTEM\n\nSend message to?\n\n",
  "SELECT") : no wingman -> the target ; target invalid or = the wingman -> the wingman (`0x25ad6` : `B03`,
  `ADD` = 2) ; otherwise the wingman (their name, 1), the enemy target of type 0xC ("ENEMY TARGET", 2) or a friendly one
  (carrier, or `0x45afa`) (name of its class `[49DC + 0x6F class]`, 3), "Never mind" (0).
  `0x25bdc` (message ; title "VID-COM SYSTEM\n\nTo: " + name (pilot `[98CA + 2 p]` + 0xE, ace `[ACF + 2
  p]`, or class), "CHOOSE") : to the wingman : 7 (carrier and `0x45afa`), 8 (`6647` != -1) or 9 (not
  the carrier), 10 / 11 (`ADE`) ; same team as the player (`BE94`) : 12 (carrier, `C9C` =
  0), 1 (enemy target), 2 (`0x4646e(0)` < 50 and `0x45afa`) ; to the wingman : 3 ; enemy : 4, 5, 6 ;
  none -> menu closed, otherwise 0. `0x25ed8(n)` : sound `0x5de` ; `ADD` 0 -> closes ; 1 -> value 0 closes, 1
  the wingman, other the target, then `0x25dc4` ; 2 -> closes, **`0x267f7(0, B03, value)`**. Quirk : the
  key n is accepted up to n - 2 = `AD8` (an empty slot : value -1 -> the target).
- **Effect of a message `0x267f7(sender, j, msg)`** (done : `radio.py`, checked against the original
  in the bench) ; answer `0x26678(j, aye)` = `0x24410(j, 0 aye / 1 no)` (text 0 / 1 of the speaker
  in COMMUNIC.DAT) : 1 attack my target : `0x42250` (breaks the formation) ; refusal if the target is j,
  of its team, or j in order 5 (`AE4C`) ; otherwise `0x46337(j, target, 6)` ; 2 help me : `0x42250`,
  first enemy fighter (state `CA56` != 9, other team) that aims at the sender -> `0x46337(j, it,
  6)`, none -> message 9 ; 3 return to base : according to the role `C94C` (`0x26787` : <= 5 aye, 6 no
  enemy within 5 000 of j, 7 and 11 no, 8 order 8, 9 `0x463c0`, 10 no enemy within 10 000 of the player)
  and `0x453a9(j)` -> `6645` = 0, yes ; otherwise no (the wingman goes home : `0x41ea8`, not modelled) ; 4-6
  insults : answer if `rand() x 100 / 0x8000` < 70 or an ace (pilot 9-12) (`0x24410(j, msg - 2)`),
  then j attacks the sender if it does not aim at it and is not in order 5 ; 7 break and attack :
  `0x42250`, j in mode 8 -> `0x457a6(j, 9)`, yes (`6645` stays at 1 : the jump avoids its reset to 0) ;
  otherwise no ; 8 keep formation : `0x42245` (`6645` = 0), engaged (`0x26695` : role 10 and an
  enemy behind the player `0x4549b`, or role 11 and a friend in flight `0x45299(0)`) -> `0x457d0(j, 9)`,
  no ; otherwise `6647` = -150, yes ; 9 form on my wing : `0x42245`, engaged -> no ; otherwise `0x457a6(j, 8)`,
  `6647` = -150, yes ; 10 / 11 : `ADE` = 0, yes, then `ADE` = (msg == 10) ; 12 request landing :
  `0x26470` (navigation points, to do), `0x266f9` -> `C9C` = 1, `0x24410(j, 8)`, otherwise (j, 9).
- **Maintenance** (`0x55be`, every 32 steps outside the TrainSim) : `0x6e09` -> `0x6dd3` : first of the 16
  waiting waves (`+0x1e` = 1) whose point (`+0x1f`) is within `+0x2b` of the player ->
  start of the wave (`0x30e9f`). (`0x49196`, every 16 steps if `BFF6` : zones, not modelled.)
- **Wingman** (team 0, order 4, `0x42466`) according to the tactical mode : -1 -> 8 ; 4, 6 combat ;
  **8 formation** (`0x422ac` : place in the formation `0x44473` ; an enemy that aims at the leader within
  12 000 -> counts `6647`, then the wingman breaks off (`0x42261` according to its pilot) or says so on the
  radio (message 3) ; an enemy within 16 000 : message 2 ; far from the leader (> 9 000) : joins
  it, afterburner if its back is turned to it and it goes slowly) ; **9 turn** (`0x423f4`).
  **Order 3** (attack of the designated ship, `0x42ee7`). Radio messages of the situation (`0x449d4`) :
  4 when the wingman becomes aggressive, 8 / 4 sometimes when the player weakens.
- **Big ships** (type 13, Tiger's Claw : class 8) : decision `0x4334e` (sequencer, then
  the order ; -1 : nothing, except class 0x15) ; images (`0x294c0`) : when the image changes (`BFE0`),
  pointer taken in the cache of the class (`D94 + 0x94 k`) or read in the file `0x16 + class`.
- **Check** (`check_ia.py -s tools-py/wc/scripts/campaign.txt 400`) : **400 steps out of 400
  identical** (`0x5515` and all the modelled functions, 0 difference, no branch not
  modelled) ; `-p -s` : the preparation, the launch and the start of the loop
  (`mission.F_mission(1, 0)`) against the original, stack really used excluded.
- Left for this mission : autopilot, map, radio (keys), combats (Dralthi) and
  waves of the navigation points (images of the escorts : 0x30afb), landing, end of the mission.

### Navigation points and radio (2026-10-26)
- **Arrival** (`0x22bb7(n, force)`, from `0x22d4f` : within 1 500, 6 000 for a ship of
  type 3 or 4) : chosen point (`660D`) : message of the right screen **"Objective Reached"**
  (`0x8F6` ; already visited, bit 1 of `D25E` : **"Already Visited"**, `0x8E6`), 4 blinks,
  then the next objective (`0x22ab4` : first point of the list `C462` neither to skip nor visited ; at the
  end : `0x22a5f`, the next valid one, three rounds of the list at most ; right screen to redraw).
  Unless a ship of the group is waiting (`0x22b9c` : player in mode 1 (`AE4C`), or a ship in
  mode 10 whose point `C8AE` is not beyond `C684`) and the point belongs to another
  group than `[D3E6]` : **"Wait for <class>"** (`sprintf` into `[779]`) ; type 1 (carrier)
  whose ship is in state 1 : nothing. Any point of another type than 1, not chosen or reached :
  visited (bit 1) ; if it was not visited and its ship is of the group : radio message 6.
- **Messages of the cockpit screens** (records of 15 bytes `8D20` left, `8D2F` right : context,
  x, y, colour, displayed colour, blinks, far text) : `0x21b11` / `0x21b81` (at the bottom of
  the right screen, y = `[9F54]` - 6), `0x21bac` (if it is not there already), `0x219d1` (redrawn at
  each image ; background colour `2E16` a third of the time : **clock `84B4`** in ticks of 60 Hz,
  thirds of 40 ; one blink fewer at each return to the colour ; at 0 : erased), `0x21aa4`
  (removed = redrawn in the background colour). The clock is kept by the interrupt : on the
  Falcon, 2.4 ticks per turn (VOL.PRG : turns x 12 / 5).
- **Radio** (`0x2498d` -> `0x26230(k, msg)`) : communications target `B04` = k ; speaker :
  named pilot (`D1A2 + k` -> `B06`), texts `B08` = `0x258c0` (pilot 0-7 ; 9-12 : - 1 in
  team 1 ; none : 12 Confederation, 13 Kilrathi) ; text : far pointer
  `8ED6 + 0x2C B08 + 4 msg`, read at the start of the mission in **`COMMUNIC.DAT`** (`0x3118d` /
  `0x3107a` : 80 bytes per text, 11 per speaker ; speakers of the 32 pilot records, `6EA0` - 5,
  then 13 and 12 ; beyond 8 : flags of the pilot `0x44dc4`). Message `"name: wctext"` (name :
  callsign `[98CA + 2 p] + 0xE`, table `ACF` for 9-12, otherwise name of the class), codes replaced
  (`0x26108` : `$C` callsign of the player `[C240] + 0xE`, `$N` / `$P` their name, `$R` their rank, table
  `17BE` ; other : nothing), copied to `8DF8`, then `0x23ee1` : message at `70A`, colour `2E19`, duration
  `8D96` = (min(5, length / 2) + 5) x (`ADC` + 1) turns. In the view (`0x235b0`, from
  `0x23c9e`) : frame `[780 + 4 cockpit]` of (0x13F - 2 x) x 0x3C, broken every (width / 6)
  characters after the last space (the place of the line break is computed ahead of the
  copied text, like the original) ; text context and buffers **on the stack of the original**. End
  (`0x221e2` : duration at 0 -> `0x26004`) ; message erased by `0x2372e` (`0x23de7`). Faces (`AE0`
  and `ADF` = 0, paged memory ; the bench, without EMS, has `AE0` = 0) : WINGMEN.VGA, right screen in mode 6
  (`0x258f4`, `0x26058`, animation `0x2486d`, end `0x25fb7` / `0x25f61` ; docs/decisions.md 2026-10-31) ; the
  Falcon : on the 68040 / 68060 only (`ems_on`).
- **Pilot records** : at the start of the campaign, the 8 records of 0x26 bytes (`TANAKA` /
  `SPIRIT`...) are copied from the DGROUP of the file (`180C`) to `9912`, addresses at `98CA` ; the
  player at `9A42` (`[C240]`) : name, callsign (+0xE), rank (+0x1E), given by the player at the end
  of the first flight simulator (default values of the original : Blair / Maverick).
- **Check** : `check_pc.py -n -r -s campaign.txt 600` (player placed at the chosen point every
  100 steps, radio message forced every 60) : all the sites 0 difference, no branch not
  modelled ; the clock `84B4` changed during a site is replayed with each of its values ;
  key table (`79B9 + code`) written by the keyboard interrupt : outside the comparison.
  The model stores the local variables of the original in `FC00` (context, frame, texts) : the
  pointers `80CC` / `80E2` to the stack of the original are accepted.
- **Limits** : a message longer than the screen (`"Wait for Tiger's Claw"`) makes the text scroll
  (`0xd996`, see Texts).

### Briefing (2026-10-26)
- **`BRIEFING.000`** : block 4 x series + number (Enyo 1 : block 4) ; at the head, 10 offsets (long
  words) : lines and texts of the briefing, of the debriefing, then of the conversations of the bar (Shotglass,
  Angel, Paladin). Line of 13 bytes : scene (0 title, 1-5 room and map, 20 commander, 21
  wingman, 29 player ; 254 : end), speaker (colour), a byte (?), duration, then the offsets of the name
  (empty), of the text, of the phonetics (lips : "wevgotalotofwerk...") and of the animation of the face
  ("RA45,81,01,...").
- **Subtitle** (measured in the bench, 24 lines out of 24 to the pixel : `check_briefing.py`) :
  font 0 of FONTS.FNT, centred paragraph (alignment 2) at y = 160 over the whole width (0-319),
  colour of the speaker in the table **`2E34`** (words : 0 -> 37, 1 -> 182, 9 -> 71, 11 -> 11), same
  palette as the flight. The text is not drawn by `0x7597` but off screen then copied (not
  followed) ; the model redoes it with the paragraph of the game.
- **Codes** (`0x355e4`, jump table from A to W) : `$C` callsign, `$N` / `$P` name, `$R` rank, `$S`
  series (`9574`), `$T` time (`[9556]` : bytes hour, minutes, `%02d:%02d`), `$D` date (`[9558]` :
  day, year, `%03d.%03d` of the year then of the day), `$E` (`12E8`, `12E6`), `$K` / `$L` (kills :
  `9E12`, `9E16`), `$A` (medal, `1418`), `$W k` (the string `[986A + 2 k]`, k the next character : `'0' + n` gives `98CA + 2 n`, the name of
  pilot n ; not used by the Vega campaign's texts) ; other : nothing.
- **Date and time of the campaign** : `C274` (day 110, year 2654) and `C278` (6 h 00), copied at
  startup from the DGROUP of the file (`17FC`), just before the pilot records (`180C`) ;
  `[9556]` = `C278`, `[9558]` = `C274`.
- **Scenes** (dispatcher `0x34b2e`, called by the briefing loop `0x33310` ; each scene animates
  its own loop at the rhythm of the phonetics) : 0 room and wall screen (`0x33c57`, 22 frames), 1
  room (`0x33da0`), 2 commander in front of the screen (`0x35061` then the animator `0x4a0:0x25`), 3
  "Computer, display Alpha" (`0x34037` : tracking shot), 4 **navigation map** (`0x4a0:0x20` ->
  `0x32c84`, overlay `0x31940`), 5 end (`0x33e5e` : the audience stands up), 20-30 close-up of the speaker
  `s - 20` (`0x357c2` then `0x35b0c` : eyes, mouth ; TALKING.VGA block `s - 20`, positions `12EA + 8 si`).
  Buffer of the scene `9ED6` : 320 x 128 off screen, copied to the screen at y = 24 (`[7A5A]`) ; subtitle
  in `A98E` (lines 152-199). Images : `[988C]` BRIEFING.VGA block 0 (backgrounds), `[975A]` block 1 (wall
  screen), `[987E]` block 4 (bodies), `[9872]` block 5 (heads), `[9888]` block 2 (commander) or the face ;
  audience : 8 records of 16 bytes at `136E` (body x, y ; head x, y ; scale ; presence, image of the
  head, number of images, table of the images per frame), angles per frame `14E8 + 0x18 p + 2 f`,
  offsets `1428` / `1488 + 0xC p + f` : heads and bodies scaled by SUPERTM (`[7A8A]`).
  Background of the close-ups according to the 3rd byte of the line (`[1659]`, table of `0x357c2`).
  The dispatcher's two tables (preparation, `cs:0x1cd9`, 60 entries ; animation, `cs:0x1c73`, 51) : scenes
  18, 19, 31 to 49 have no preparation (the previous scene goes on, like beyond 0x3b) ; the animation's
  default (and before any scene, `si` = -2) is the close-up's (`0x4a0:0x2f`). The Vega campaign's lines use
  none of them.
- **Check** (`check_scenes.py`) : first image of each scene (at the moment of its first
  copy to the screen), model on the memory of the original : 16 scenes out of 16 identical (pixels
  drawn ; 129 transparent pixels of the room keep in the original the previous contents).
- **Navigation map** (scene 4 : `0x3633b` -> `0x32c84` -> `0x32a62` ; overlay `0x31940`, the same
  as the map in flight) : chosen point `660D` = `[1659]` (at each line of the scene) ; buffer 9ED6
  reallocated (260 x 156, `0xdc35`), copied to the screen at y = 4 (`[7A5A]`, entry 10). Panel on the right
  (clipping 0x9B-0x103 ; font 1, context `96A4`, `0x31940` = printf into the buffer of the context +
  paragraph) : title, "Sector: %s" (`1184`), "System: %s" (`9574`), wing (`959C`), order (`1192 + 2
  [6E86 + 0x2A [9560]]`), "Notes", note of the chosen point (`D261`, without the leading `?`). Map (`0x3259c`)
  : frame and stars (image 0 of COCKPIT.VGA block 2, `[117C]`, at (1, 1)), context of the names `9692`
  (font 2) ; extent of the points and of the player, centre `95C6` / `95C8`, scale `1116` (150 x 135
  with a margin of 50 %, `0x31ac5` ; positions of the ship points taken from the ship in flight) ;
  zones of the waves (pilots of type 0x16 "Asteroids", 0x17 "Mines" : circle of radius `+0x1C` / (100 x
  scale) at the point of the wave + offset of the pilot) ; points (except lost ship, flag 2, to
  skip) : a dot if it is not seen yet, symbol of the type (table `1118`, 10 bytes : shape 1
  square, 2 circle, 3 triangle, 4 cross ; size ; colours), name (2E19 if chosen). **Names** placed without
  overlap (`0x31fae`) : occupied rectangles `95F2` (symbols of less than 5, names), tries on the
  right, below centred, on the left, below, above centred, farther and farther (12, at the last one even if
  occupied) ; one name per ship ; drawn at the end ("%X%Y%F%s"). Circles : **ellipse of TM.DRV**
  (entry 19, `0x401d` : midpoint, two regions, 32 bits ; radii r and 7 r / 8). The entries of
  TM.DRV are at word n + 1 of its table (entry 6, the image : `0xe86` ; 18 frame, 19 ellipse, 20 filled
  ellipse).
- **Check** (`check_map.py`) : map of the briefing modelled on the memory of the original (buffer
  first filled with a witness colour) : **40 560 pixels out of 40 560 identical**.
- **In flight** (key N, the right screen in navigation : `0x32e7f`, modal ; 2026-10-29) : the same map
  with the player, "MISSION FLIGHT PATH" / "HOME BASE", the location and the time of the mission ; the
  point under the mouse selected at each turn ; N : next point ; Return, Space, click : back ; Esc :
  the selection put back. Details : `docs/decisions.md` (2026-10-29, "the navigation map in flight").
- **Animations** (2026-10-26 ; a step = an image shown by `8:0x718` = `0x54f8` : wait for the
  vertical retrace of the VGA, port 3DA bit 3, then copy 9ED6 -> 9EA2 ; `[B2]` = 1 : an image at
  each step, hence **70 steps per second** on a real PC ; timer : `0x2d0:0xe` sets `84C4` = duration,
  `84B8` = 0 ; `0x260:6` : expired if `84B8` (60 Hz) >= `84C4` ; `0x7adb` / `0x10:0xa3b` : wait for the
  duration or for a key) :
  - **0** (`0x33c57`) : 22 frames si : background, wall screen image si, pilots with v = byte
    `[137B] + si` of their table ; then wait for the duration. **1** : wait. **4** (map) : wait.
  - **2** (`0x36424`) : the phonetics drive the **gestures** of the commander : image di of `[975E]`
    (BRIEFING.VGA block 3, loaded at the start of the briefing between the wall screen and the audience) at (0xE1,
    0x22), drawn over the previous image (cumulative) if di > -1, one image per step ; at the end of the
    list : timer started, exit, then wait for the whole duration.
  - **3** (`0x34037`) : **tracking shot**, 32 frames : backgrounds 1 and 2 at x0 and x0 + 0x140, commander
    image `15FA[di]` at (xc, 0x7F), background 3 at (xf, 0x7F) ; after each frame si : di = min(di + 1,
    0x22), step (v8, va, vc) = tables `15B2`, `15CA`, `15E2` [si] if si < 12, v8 = `15B2[0x23 - si]`
    if si > 24 (braking) ; x0 -0x60, xc 0xF0, xf 0xFC at the start. Then wait, commander restored.
  - **5** (`0x33e5e`) : the **audience stands up**, 40 frames : for each pilot, if they are seated and
    `random(5)` = 0 (`0x86b6`), they stand up ; frame `137D + 16 p` (0 at the start) drawn, then + 1
    up to 11 if they are standing. Then wait.
  - **20-30** (`0x3595f`) : **mouth and eyes** of the close-up ; lists (elements value, count ; end
    -1) : phonetics (`0x3553e` : letter a-z -> mouth = word `167A + 2 c`, `$` -> 9, digits that
    follow = count, 1 otherwise) and animation (`0x354a0` : "RA45,81,01," -> `R` repeat (-2), then
    hexadecimal digit = eyes and count up to the comma ; eyes 10 = closed, -1). Each list has
    a counter ; counter elapsed -> next element (the pointer advances **before** the read : the
    first element is never read, except after a repeat), duration = 2 x count of steps. End of the
    phonetics : mouth -1, timer started (duration of the line) ; image per step (`0x35b0c` : background,
    face, eyes image + 0xB at (`98A4`, `98A6`), mouth image + 1 at (`98A0`, `98A2`), foregrounds) ;
    exit when the timer has expired (the animation of the eyes loops through `R`) or if both lists
    are finished.
  - First image : close-ups, 1 and 2 show their preparation (`0x357c2`, `0x33da0`, `0x35061`)
    when the scene changes ; 0, 3 and 5 start with their first frame.
- **Check** (`check_anim.py`) : each line played by the model on the memory of the
  original taken at the last copy before it (except the map : 9ED6 describes there the buffer of the map) ;
  **21 lines out of 21, 2 557 images identical** to those of the original in order (audience that
  stands up included : same randomness). The bench does a vertical retrace at each read of 3DA : its steps
  are faster than 70 Hz, so the close-ups stop after fewer images (timer at
  60 Hz) : only the common images are compared.

### AI of the ships (2026-10-22)
Two layers, **both modelled (0 difference)** : the actuator, and the decision of the combat of the
TrainSim from the root `0x4310f` down to the shots.
- **Actuator** (`0x2ceb6`, ships 1 to 9 of type >= 11, after the decision, in the first
  pass of the object loop) : the AI does not set the rotation speeds but **angles
  left to turn** (`DGROUP:C6BE` pitch, `C378` yaw, `B8E2` roll, + 2 i, degrees) ;
  effort = sum of the |speed - angle left| ; each axis (`0x2cdd0`) : angle brought into
  -180..180, step = max(1, |speed - angle| x maximum of the class / effort) (product truncated to
  16 bits), the speed moves towards the angle by at most this step (nothing if already equal and
  |speed| <= step), then the angle left decreases by the speed without changing sign. The
  speeds are then applied at the next step by `0x2b155` (and brought from 1 towards 0). State 8 :
  separate handling (not modelled). `flight.actuator`, checked by `test_flight.py` : 2 561 calls
  (seeds 2, 3, 4), of which 968 with a non-zero angle, 0 difference.
- **Randomness** (`0x86b6`, 82 callers in the game) : 32-bit shift register
  (`DGROUP:3BD0` high word, `3BD2` low word), as many shifts as n has bits, 0xB400 on the
  low word at each bit shifted out, value = high word & mask, redone while it exceeds n.
  `flight.random`, 3 000 draws, 0 difference. An exact model of the decision will have to reproduce its
  calls in order (the AI, the shots, the damage... share the state).
- **Decision** (`0x2c0d0`, objects 1 to 60, first pass ; according to the type : 12 -> `0x4310f`,
  13 -> `0x4334e`, 1 -> `0x434cf`, 10 -> `0x43536`, 11 -> once every 4 steps, perception of the
  target then cases of the classes 0x1C to 0x1F). **Model : `tools-py/wc/ia.py`**, checked by
  **`tools-py/wc/check_ia.py [salthi|dralthi|krant|gratha] [STEP [SEED]]`** (~30 s for 500 steps ;
  each modelled function : whole DGROUP except the stack and returned value compared with the original at
  each real call ; zones written by the interrupts excluded : music driver
  `7700-7A03`, 60 Hz counters `84B0-84CF`, sounds `D400-D57F` ; branches not modelled
  counted apart). **0 difference** on the four opponents (functions executed : ~120).
  - **Fighter** (`0x4310f`) : sequencer `0x43e01` (state 9 : busy ; reaction `0x43db7` :
    nearest threat `0x45162` (delay before collision `0x44f12` < 30 steps), reaction `0x44e62`
    (flag 1), dodge `0x43cb3` (brake, accelerate or afterburner, random turn `0x43ed8`
    or `0x43bc7` according to the predicted position) ; duration of the manoeuvre byte `C9B0 + i`, reloaded from
    `CA4C + i`) ; when a decision is due : dispatch on the **order** (`DGROUP:AE4C + 2 i`) ;
    TrainSim : order 2, targets the player, a decision about every 5 steps.
  - **Order 2** (`0x42df7`) : tactical mode (`CDE2 + 2 i`) ; TrainSim : `0x420b3` (target : that
    of the leader `D3E6 + 2 i` if the health allows it, otherwise `0x42069` : pursuer, or new target
    `0x43e60`) then `0x421ac` : target (`C284 + i`), situation `0x449d4`, then `0x477e8`. Mode -1 :
    goes into mode 1 (`0x457a6`) ; other modes : not modelled.
  - **Leader lost** (`0x42c7c`, when `0x45353` no longer finds a ship of the group `D3E6 + 2 i`) :
    new order (`0x4573c`, which resets the manoeuvre and the mode to -1) : 5 if the group fled or
    was destroyed (`0x45f97`), otherwise 0. **Order 5, flight** (`0x41f68`) : nose towards the top of the world
    (the bottom for an odd number), afterburner (`0x2f80d`, 40) one time in two or if an
    enemy stays within 16 000, otherwise maximum speed ; beyond 16 000 from the player, end of
    the object (`0x286e6`) and the combat of the TrainSim stops. Escort of a fleeing ship
    (`0x44473`) and navigation (team 0, `0x41ea8`) : not modelled, never seen. Checked : 0
    difference, flight seen against the four opponents (Gratha seeds 9 and 13, Salthi 13, Krant 4,
    Dralthi 19 : 2 to 26 steps of flight).
  - **Situation** (`0x449d4`, stored at `31C4 + 2 i`) : -1 no more target, 1 slow target, 2 far
    (> 8 000), 3 it sticks to me, 4 face to face, 5 I stick to it, 6 aimed at by a type 11, 7 counter
    `C942 + i`, 8 target in state 9, 0 otherwise ; perception `0x27ead` (distance `[CE96]`, cosine
    x 100 seen from i `[B854]` and from the target `[ACC2]`).
  - **Aggressiveness** (`0x448ed`, byte `BE4E + i`) according to the situation, the pilot (`C94C + 2 i`,
    tables `37BC` / `37CE`) and the health (`0x4646e` : shields, armour, damage, in %).
  - **Manoeuvre** (`0x44859`, stored at `C69E + 2 i`, engaged by `0x45841`) : table of 3 bytes
    (threshold, A, B) chosen by pilot x 0x51 + situation x 9 + aggressiveness (0, 1, 2) x 3, at
    `DGROUP:320A` (named pilot, byte `D1A2 + i`) or `3627` (team 1) ; `0x44740` : keeps the
    manoeuvre if it is A or B, otherwise 10 % to change, 5 % anyway ; change : A if
    random(100) < threshold, otherwise B ; pilot without a table : `0x44596` (cases per situation).
  - **Two generators** : `0x86b6` (shift register, `3BD0`) and the `rand()` of Turbo C
    (`0x2276` : 32-bit seed `87F2` / `87F4`, x 0x015A4E35 + 1, high word & 0x7FFF ; often as a
    percentage : rand() x 100 / 0x8000) : both modelled, order of the draws checked.
  - **Execution of the manoeuvre** (`0x477e8`) : perception of the target ; safety distance
    `9E46` = (radius x 4 if the target turns its back to me, otherwise x 6, + radius of the target) / 2 ;
    manoeuvre through the pointer table `DGROUP:38BB` (47 entries, stage in byte `BEA8 + i`,
    `0x46709` : next stage, `0x465fb` : end) ; then below the safety distance ->
    manoeuvre 2 (breaking away), otherwise random end (random(100) < byte `388C + manoeuvre`).
    **The 47 are modelled** (`ia.MANOEUVRES`). Examples : 29 pursuit (cruising speed
    of the class +0x16, aiming, shooting), 40 get behind or above the target (point at
    radius + 500 on its axis) then close in on it (`0x470dc`), 24 / 34 alternate yaws of 35 degrees,
    2 turn then afterburner, 10 get in front of the target (11 stages, ends in 14), 43 flight
    in formation at 900 in front of the target (`0x440ed` : set speed `0x44018`, roll aligned `0x27f90`,
    axes copied once in place), 21 flight (order 5, `0x453a9`), 6 / 28 decoy (`0x2f67e`),
    22 missile (`0x46513`). Oddities reproduced : 42 never ends (it compares
    (state == 0) with 9), 43 engages as manoeuvre the number of its stage.
    Those the TrainSim does not choose are checked by forcing them : **`check_ia.py -m N`**
    (at each entry into `0x477e8`, manoeuvre N at stage 0 if the ship has another one ; the
    calls that enclose a forcing are not compared). 22 manoeuvres x 2 opponents, 400
    steps : **0 difference**, each executed 70 to 133 times. Branches not reached : 21 always finds
    a type 13 (no flight), 32 is never aimed at by a type 11 (immediate end).
  - **Aiming** (`0x28026`) : vector to the point in the frame of i ; yaw = -asin(x / |(x,
    z)|), pitch = asin(y / length) (inverted if the point is behind), brought into
    -180..180 and stored in the angles left to turn ; mode 1 (byte `B84A + i`) : azimuth /
    elevation (`0x27262`). Resident : `0x8cd1` exact root of a^2 + b^2 (64-bit sum ; counter
    `3F52`), `0x8ba1` / `0x8bcb` arc sine / arc cosine through the table `3D48` (|x| > 1 : |x| returned). Root : remainder
    kept on 32 bits (big values : 1 or 2 off the exact root, checked in the bench).
  - **Shooting** (`0x45c3f` -> `0x2ea1d`) : the designated wingman (`662C`) does not shoot when the player is
    in its axis. Weapon slots `C472 + 0x33 i` (count, then 5 bytes : type, starting
    point in `DGROUP:6302`, ready) ; record of the class `49DC + 0x6F x type` (+2 category, +0xA
    energy, +0xC duration / range, +0x14 speed). Range : (+0x14, reduced if the target
    moves away) x (+0xC). Guns (category 8) : delay `BB8E + 2 i` elapsed (12 steps after a shot),
    target within range, cosine > 70 / 80 / 85 / 10 according to the type 0x18-0x1B. Category 11 (types
    0x1C-0x1F, decoys, mines...) : one time in 20 (random(19) == 0) and random(7000) > distance,
    cosine conditions per type, removed from the list after the shot. **Missiles (category 10)
    : never launched through this path** (the test requires cos_i >= -50 then < -50 ; it also reads an
    uninitialised local variable, without effect). Projectile (`0x2f228`) : free object (10-60 ;
    type 11 : 1-9, team 2) initialised from its class (`0x2cacc`), axes of the shooter, at the starting point
    of the weapon, speed = speed of the shooter projected on the axis + own speed, nose towards
    the point at range in front of the shooter ; sound effect `0x84b2` (volume according to the distance to the camera,
    nothing below 10). The sound driver `0xb343` stays outside the model (it writes only into its state,
    `7700-79FF`) : `check_ia.py` records the handles it returns and gives them to the model (`m.sounds`).
  - Check : 0 difference on the four opponents, seeds 1 to 26 according to the cases (500 steps
    each), about 190 functions including the whole chain `0x4310f` -> shots. Not modelled
    (counted apart, never met in the TrainSim) : the memory of a type 13 returned at its
    end (`0x70c4`), radio message of the wingman (`0x24410`), orders other than 2 and 5.
  - **Missiles** : launched only by manoeuvre 22 (`0x46884` : beyond 1 500, first
    weapon of type 0x21, `0x46513`) -> `0x2f228` -> `0x2f782` : free object (10-60) of the class,
    axes of the shooter, at the starting point of the weapon, zero speed, delay `BB8E` / byte `AE75` = 20
    steps, weapon removed from the list. The object is animated (`0x2b534`, one step at the creation then at
    each update) : script of words per class (+0x18, one step every +0x22) ; 0x9xxx
    jump (sound effect 0xD for the classes 0x2B / 0x2C), 0xAxxx end of the object (`0x286e6`) ; bits 10-11 size `C6D2` +- size / 64 x n, otherwise image `BB02` = n ; bits 6-7
    -> flags `B7CA`. Checked with `check_ia.py -m 22` (Gratha, seeds 3, 5, 7 ; Dralthi) :
    3 launches per game, **0 difference**. Replacement classes of `0x2cacc` (long word +0x67
    zero) : 0x23 -> 0x22, 0x25 -> 0x24, 0x27 -> 0x26, 0x2B -> 0x29, 0x2C -> 0x2F, 0x31 and 0x32 ->
    0x30.
  - **End of an object** (`0x286e6`, also called outside the animation : 180 to 400 times per game) :
    off the screen (`ACC4` = 0x8001), depth 0, removed from `DGROUP:7A6`, from the wingman (`662C`)
    and from the table `6610` (20 bytes) ; an object 0-9 (ship, decoy) : team 2, bytes
    `D1A2` / `D236` = -1, manoeuvre -1, flags cleared (`0x44e3f`), `BFE0` = -1 ; type 0, long
    word `C754` = 0. Type 13 : its memory is returned (`0x70c4`, allocator, not modelled). 0 difference
    (four opponents seed 9, manoeuvre 22 forced, end of a decoy included).
  - Written but not met yet in the TrainSim (loss of the target, teams) : `0x42069`,
    `0x43e60`, `0x45a56`, `0x45cb9`, `0x45500`, `0x4546b`, `0x46388`, `0x45afa`, `0x457a6`,
    `0x457fa`, `0x44596`, `0x444c9`, `0x2f637`.

### Complete step (2026-10-23) : `ia.F_5515`, 0 difference
**The model replays the whole update of the flight** (`0x5515`) and the whole data segment
(except the stack and the zones written by the interrupts) is identical to the original at each step.
`check_ia.py [-t] [-c] [-m N] OPPONENT STEP SEED 5515` (root function only : fast).
- **Order of the step** : `0x55be` maintenance (cockpit view : the six lights `A868 + 6 k` fade
  by 4 per step, `0x5549`) ; `0x2acf9` lifetime ; `0x2b06b` objects : threats `9E2E` reset
  to -1 (`0x450da`), then for i = 0 to 60 (type > 3) : animation / smoke of a damaged
  ship (`0x2b67b`), and for the types >= 8 : collisions (`0x2b89d`), rotations (`0x2b155`),
  except a ship in state 9 : decision (`0x2c0d0` : 12 fighter `0x4310f`, 10 missile `0x43536`,
  11 decoys every 4 steps : `0x435b0`, `0x436e0`, pursuit), actuator (`0x2ceb6`), energy
  `BE3A` (`0x2fd92`) ; second pass : speed and position (`0x2b1e0`), shields (`0x2fcbe`),
  energy -5 if the set speed is positive (`0x2fc93`) ; `0x2988d` camera (object 61 : view 0 =
  the player ; view 4 after their death : aims at the object `6600`, slides behind it, roll
  aligned by its own actuator `0x29800`) ; `0x8247` sound ; counter `C0B8` + 1.
- **Outside the model, recorded then replayed** (presentation, to redo separately on the Falcon) : sound
  driver (`0xb343`, handles), director of the sound and of the music (`0x8247` : sound effects of the
  engines and of the fly-bys, choice of the piece), music (`0x7eeb`), display of the cockpit (text,
  lights, voice, weapon selection), colours of the lights (indirect call `[7A46]` of the graphics
  driver), test on the image of a missile (`0x48610`). A sound or a display called by
  another one is in the record of the latter.
- End of the afterburner : sound handle (`9152`) stopped and reset to 0 (`0x2b1e0`).
- Checked : four opponents, seeds 3, 5, 9, 11, up to 800 steps, with and without shots of the
  player and forced impact, manoeuvre 22 forced ; view 4 included. Not modelled (never seen in the
  TrainSim, counted apart) : maintenance outside the TrainSim (`0x6e09`, `0x49196`), other views, types
  1 and 13. States : 5 drift (end one time in 10), 6 braking (speed brought back to the set speed,
  end when stopped), 8 shaken (actuator suspended ; resumes if flag 1, or timer elapsed and
  composure of the pilot `0x46036`).

- **Arrays per object** (2026-10-24, 68030 port) : 64 entries (objects 0-60, camera 61) :
  `POS + 64 x 12` = `ACC2`, `TYPE + 64 x 2` = `BD9A` (yaw)... ; those of the ships, 10.
  **Overflows** : the step reads and writes back state, timer, energy (`BE6C + 4 i`, long word),
  manoeuvre... of all the objects up to 60 : beyond 10, these arrays overlap their
  neighbours (team, pitch, impact vector, places in formation...) ; values unchanged, hence
  without effect. Reads that matter : team of object -1 (`BE92`, high word of the energy of
  ship 9 : shooter absent, `0x2d2b8`), team of an object 10-14 (`0x2e30a` : original shooter
  that is the object itself, e.g. a mine ; bytes of the stages `BEA8`), long word +0xC of the classes
  read as a word (timer of the projectiles). `0x2c9c0`, list of 10 weapons : byte `b + 5 n + 5` written
  into the weapon record of the next ship. Index -1 : position (`A9B6`), type (`BD18`), radius
  (`C3AE`) of object -1 (absent target).

### Collisions and damage (2026-10-22, in progress)
Read in the code, to model piece by piece (same method : `ia.py`, `check_ia.py`, 0 difference).
- **Detection** (modelled, 0 difference) : `0x2b89d(i)` (object loop, types >= 8) calls
  `0x28434(i)` : first object s (0-60, type >= 8, s != i) such that `0x8ee0(C6B2, r)` : vector
  i -> s (stored at `C6B2`) shorter than r = sum of the radii (half between two types 12) ;
  `0x8ee0` : quick tests on |x| and |y| (the original tests y twice, never z), then approximate
  length (`0x8e41`) <= r x 256 ; r x 256 stored at `4170`.
- **Reaction** (`0x2b89d`, dispatch on the type of i, table `cs:28C4`) : 8 shot -> `0x2b926`
  (side hit for the lights of the player `A868`-`A886` ; thrust and torque `0x28802` ; damage
  `0x2d349` ; the shot becomes an impact, class 0x33, size x 2) ; 9 -> `0x2bbb6` ; 10 missile ->
  `0x2bade` (`0x48610` : test on the image of the graphics driver, outside WC.EXE ; explosion
  `0x2e7c5`) ; 11 -> `0x2bb31` ; 12, 13 collision of ships -> `0x2bbef` (bounce of the speeds,
  torques `0x28ae9`, damage on both sides).
- **Shot that hits** (modelled up to the armour, 0 difference) : `0x2b89d` normalises `C6B2` and the
  direction (speed of the shot - speed of the target) ; shot (type 8) on an object of type >= 11 that
  is not its shooter : player hit -> light of the side hit (`A868`-`A886` = 0x38, according to
  the azimuth / elevation of the shot seen from the camera) ; last attacker (byte `CA3C`), counter
  `C942` + 4 ; damage = `C17A` - timer / 2 ; force = normalised speed of the shot x damage.
  Then the shot becomes an impact (class 0x33, size x 2, speed of the object hit).
- **Thrust and torque** (`0x28802`) : force and point of impact in the frame of the target ;
  rotation speeds (roll `D1AC`, yaw `BD9A`, pitch `BF42`) += cross product /
  inertia (`C9BA` / radius, dividend = last pushed argument), bounded to +-30 (`0x28cc1`) ;
  speed += force x (0x16a - root of the two other components of the point) / (mass `C0BA` x
  0x16a), components of the frame of the target added as they are to the speed (world) ;
  type 12 : `0x2cfd7` (sum of the |rotations| / class +0x20 +0x22 +0x24 ; if the composure of the pilot,
  `0x45fcd` according to their level, does not exceed random(min(8, impact)) : state 8, shaken 5 to 11 steps).
  `0x28ae9` (collision of ships) : same computation, not modelled.
- **Damage** (`0x2d349(source, target, damage, direction)`) : nothing on the player if `BA` = 0
  (invulnerable) ; type 11 : counter `C17A` up to the class +0x10, then destruction ;
  ships : player -> shake (`0x5537`, `9EFC` = 0x30) ; front shield (direction on
  the front axis > 0) or rear (`C430 + 4 i`) : absorbs, sound effect 0xA ; pierced, sound effect 9 then
  armour (`C85E + 8 i` : front, rear, left if direction on the right axis < -0xB5, right
  if > 0xB5) ; beyond : debris (`0x2df6d`, 1 time in 2 if visible), then 99 times out of 100 the
  systems (`0x2d78b`), 1 time out of 100 the direct destruction (shot : `bp-0xa` read uninitialised,
  without effect). Checked : four opponents, 0 difference.
- **Systems of an enemy** (`0x2d78b`, modelled, 0 difference) : hits = damage / 6 (named pilot :
  min(3 or 4 at random `0xae23`, damage / 40)), added to `C17A` ; for each one, random(9) (the
  last hit of a named pilot : 4) : 0 pilot wounded (`0x2d5f5` : byte `C8B8` - 1 ;
  shaken 30 to 50 steps if the composure gives way), 1 engine (rear : `0x26ba5`, byte `C3A0`, maximum
  speed `AE60` recomputed `0x26b0d`), 2 destruction (rear), 3 shields at 0 (`C988`,
  `C430`), 4 structure (byte `D22C` + 1 ; beyond the class +0x10 : destruction), 5 weapon
  lost (front, `0x2c9c0`), 6 byte `BD0E` + 1 (front, up to 5), 7 energy (rear : long
  word `BE6C` - class +0xC / 4 ; destruction one time in two or if negative), 8 byte `BFD6`
  = -1 (front) ; a case that does not suit the side hit is drawn again. Type 13 : not
  modelled.
- **Systems of the player** (`0x2db23`, modelled, 0 difference) : zone according to the projectile (shot 0 / 2,
  type 9 or ship 4, other 1 / 3 ; hits = damage / 16, 128 or 32), table of 9 systems
  per zone (`DGROUP:CB8`, 0x14 bytes) ; failures of the cockpit `0x2238c(system, +n, max)` : level
  byte `D24C + system` ; failure visible if random(0..15) < level^2 (`0x222c0`) ; lights,
  message according to the mode of the screen (`0x22029`). Systems : pilot, engine, destruction (1 time
  in 4) or failure 1 up to 4, shields (`0x2daa3` : maximum reduced by the class +0x5B / 4),
  structure, weapon lost (selection of another one in the cockpit), `BD0E`, energy, `BFD6`.
  **Display outside the model** (like the sound driver) : text (`0x2232d`), lights (`0x222fa`),
  voice (`0x247fe`), weapon selection (`0x24f77`, `0x24fad`, `0x221a9` ; overlay 10F0, recorded at the
  call site) : `check_ia.py` records their memory writes (a call made by another one is
  in the record of the latter) and the model replays them (`m.display`). Option **`-t`** : the
  player aims at the opponent and fires (covers the damage to the enemies).
- **New wave** (modelled, 0 difference) : when no ship of team 1 is in
  flight any more (`0x2e008`), `0x312dd` : TrainSim (`3077`) : music (`0x7eeb`), `C4`, time bonus
  (`0x6b50` : long word `9D9C`), time of the wave (`0x6b9b` : `9D96` = 0x960 + 400 x `307B`) ;
  wave record `DGROUP:682F + 0x4D x (660B + C178)` (byte +0x1E = expected number, otherwise end
  of the waves : `660B` = -1) : `0x30dfc` (display, escorts `0x30afb` / `0x307f9` not
  modelled), then up to 10 ships (`0x3166d`, pilot records `DGROUP:6E80 + 0x2A p`) :
  availability of the pilot (`0x30538`), place 1-9 (`0x2c945`), class (`0x2cacc` : shields,
  armour, energy, weapons of the class, maximum speed), record (`0x314aa` : navigation
  point + offset, yaw, pitch, roll, team, speed, level, order `0x4573c`,
  group, leader `C960`, predefined formation `0x313b8` : table `DGROUP:FE4`, place in `C1FA +
  6 i`), departure order (`0x31763`), duration of the decisions (`0x3160b` : `CA4C`, offset
  `C9B0`) ; random placement between 5 000 and 10 000 from the player, without overlap
  (`0x312a4`, `0x3121b`).
  **Order 4, escort** (`0x424f2`) : without a leader, order 0 ; leader lost, replace it (`0x45f18`,
  `0x45eaa`) ; take over the mode of the leader (4, 6 : `0x46337`) ; mode -1 -> 8 ; 4 / 6 combat
  (`0x42069`, `0x421ac`) ; **8 formation** (`0x44473` : place = that of the leader + offset on
  its axes + 3 x its speed ; `0x4432e` : catch up, set the speed `0x44018`, in place
  take the axes of the leader, bounded turns, roll aligned). **Modes 1 and 8 of order 2**
  (`0x42d29`) : join the leader (`0x42caa`) ; within 5 000 : mode 4 (combat). Not
  modelled : order 4 of team 0 (`0x42466`), departure orders 7, 8, 10. Checked : four
  opponents (`-c`, `-c -t`), complete wave each time.
- **Order 0, attack** (2026-10-27 ; waves of the navigation points of the campaign ; dispatch
  `0x4310f` : table `cs:0x1473` = `0x431b3`, order + 1 ; 0 -> `0x427bb`) : according to the tactical mode
  (table `0x42817`) : -1 -> mode 5 and stage `C364` = 0xB ; 6 -> `0x42069` then `0x421ac` ; 9 ->
  `0x421cd` ; 5 and 8 -> **`0x4264a`**, according to the stage `C364 + 2 i` (table `0x427a1`) : 10 cruise
  (`0x4593e`), enemy within 14 000 (`0x4260f` : `0x45a56` -> target `C284`, stage 11), otherwise
  more than 8 000 from the point of the order (`ADC4 + 0xC i`, `0x425f3`) -> 8 ; 8 : cruise, enemy ->
  11, otherwise back to the point (aim, angles bounded to 7), within 3 000 -> 10 ; 11 : maximum
  speed, target lost (`0x451dd`) -> new one or stage 10 (`0x45821`), within 10 000 ->
  **the group scatters** (`0x4567e` : group `AE3C` = i then its wingmen `C960`, `0x455ef` ;
  centre `0x45629` ; for each one a vanishing point `CA6A + 0xC s` = position + 10 x (position -
  centre), aimed angles at 0, mode 9), otherwise aim at it when the angles are reached ; -1 -> 11 ;
  others -> mode -1 (`0x41e94`). **Mode 9** (`0x421cd`, orders 0 and 4) : maximum speed, aim at
  the vector `CA6A` (the position of the point taken as a direction, like the original) when the angles
  are reached ; counter `C34E` > 9 -> combat (`0x46337` : mode 4 if order 2, otherwise 6). Order 4,
  other modes : mode -1. **Escorts returned** (`0x30afb`, start of a wave `0x30dfc`) : class of type
  0xD : images of its ships (`0x307ab`) ; if loaded, pointers of the place `C13A + 0xD p` and
  of the record of the class (+0x67, +0x18, +0x6B) reset to 0, ships of type >= 0xB of the class ;
  class 0x16 (asteroids) : not modelled. Checked (`check_ia.py -s`, campaign then
  autopilot, key A : arrival at Nav 1 and its wave) : 0 difference (`0x427bb`, `0x4264a`, `0x4260f`,
  `0x425f3`, `0x45821`, `0x424f2`) ; `0x4567e` and `0x421cd` not reached in the original (the
  player leaves again, or the wave attacks straight away in mode 6) : checked only 68030 against the model
  (aff68, player motionless at the point), **to confirm**.
- **Autopilot** (2026-10-27 ; key A, `0x6347` : right screen in navigation
  `0x24c6d(1, 5)`, then `0x210be`, overlay 10C4) : refusal announced at the bottom of the right screen
  (`0x21c4e(1)` -> `0x21b81` : texts 0x814 point too close, 0x821 enemy within 16 000, 0x82C
  asteroid field). Target : point `D263 + 0x19 C462[C684]`. Wingman (`0x304a9`, mode 8) ; ships
  of team 0 : set speed and speed at 0 ; those of the list of the mission (`0x315db`) without an enemy
  within 10 000 follow (aimed angles and rotation speeds at 0, state -1, count `704` except the
  wingman) ; the others are returned (`0x286e6`) unless the chosen point is at the arrival of the wave
  (`68A7 + 0x4D C178` + 25). Player : heading for the target, set speed 60 (`0x20fb7` : speed = front x
  set speed, `0x2d20f`). Followers (> 20 000 : wingman of the player 1, same point as the target 2, otherwise 3 ;
  nearer : wingman or same point 1, otherwise 3) ; 1 : place during the jump (`0x20fe0` : formation
  `C1FA + 6 s` for a wingman of the player, otherwise in a line behind, alternating at +-650 every 1 800,
  shifted by 500 upwards if they hinder the wingman `662C`), axes, set speed and speed of the player. AC
  = 4, **cinematic** (`0x20f70`) : view 12 (`0x2a1bd` : view 4 full screen 320 x 128 at y = 24 with the
  frame "WING / COMMANDER" COCKPIT.VGA block 6 if `2E06` = 1, camera 500 to the right and 2 000 in front of the
  player, motionless, nose on them ; each step `0x2988d` view 12 : it slides by 10 to its left and
  follows them), 120 steps (`0x5515`) shown (`0x6ca0`, view copied to the screen by TM [7A5A], `0x53bb`).
  Then the **jump** : leaps of 400 towards the target (`0x6e09`, `0x49196` : arrival at the points, zones)
  until within 1 000 of the target, a zone, a ship that does not follow within 4 000 or
  `0x45299(1)` ; last leap cancelled ; common speed = the slowest cruise (+0x16 of the
  class) ; followers placed again (1, 2), or at their point if they are nearer to it than at the start (3) ; one
  step, cockpit view. **Checked** against the original (`check_ia.py -a 20 -s`, A at step 20 after the
  take-off) : 179 calls of `0x6347` including that of the autopilot (whole DGROUP compared after
  the 120 steps and the jump), 0 difference. On the way : `0x286e6` returns the images of any object of type 13
  (`0x70c4`, even a null pointer).
- **Asteroid and mine fields** (2026-10-27 ; overlay `0x48610`, stub `0x121b`, 23 functions ;
  `asteroids.py`, `src/asteroids.i`) : a wave record of type 0x16 (asteroids) or 0x17 (mines)
  does not create a ship but a **zone** (`0x3166d` -> `0x49150` : table `CDF6`, 7 of 0x14 bytes :
  type, centre = point of the wave + offset of the record, radius `+0x1C` + 3000 (twice), count
  `+0x20` ; counter `BFF6`) ; `0x3166d` then returns `di`, the register of the caller (`0x312dd` : the
  number of the record in the wave), which `0x312a4` places like a ship (oddity kept).
  Every 16 steps outside the TrainSim (`0x55be` -> `0x49196`) : player in a zone (radius + 0x10CC) ->
  `0x49123` (zone `C362`, objects of the places 1 to 3 of `6610`), out of it -> `0x487be` (objects returned).
  In a zone, the scenery (`0x2a9a6`) erases the dust (`0x48f22`, objects 0x22-0x29) then
  `0x490b7` : speed of the player `39A2` ; each place followed one image in 20 (`C752 % 20`, `0x48fcb` :
  returned beyond the guard radius `0x48e80` (0x10CC, or according to the speed off screen), slow mine on
  the screen -> heading for the player `0x48f3e`) ; a free place : new object if random(0xD7) < speed +
  30 (`0x48ed8`). **Place** (`0x48cb9`) : axes of object 0x3F = those of the player, turned by
  random(+-20) and random(+-35) plus the rotation speeds (`0x46435`), point at 0xBEA in front, outside
  3000 from the player and inside the zone ; "in front" (cone of the class of the player `39AA`, or frame 5-20, at
  random). **Object** (`0x4897a`) : class 0x22 + random(5) (asteroids) or 0x21 (mine) ; in front : heading
  for the future position of the player, speed to meet them there ; otherwise heading towards the centre, axes
  swapped at random (`0x48818`), moved back by at most 1000 ; motionless if an enemy is within
  16 000 ; mine : coordinates (low words) multiples of 200. Images (`0x307f9`, class 0x16) : OBJECTS.VGA
  (file 3) blocks 0xD (class 0x28 : fragments), 0x10 (0x22, 0x24, 0x26), 0x11 (0x23, 0x25, 0x27 if
  `9D86` = 2) ; returned by `0x30afb`. **Collisions** : asteroid against asteroid (type 9, `0x2bbb6`) :
  off screen returned, otherwise `0x2b816(i, 0)` ; shot on an asteroid : `0x2b816(j, 3)` : one chance in n,
  2 or 3 fragments (`0x4868f` : class 0x28, at half the radius, heading turned at random, speed of j + 0 to 5)
  then explosion (`0x2e7c5`), otherwise one fragment one time in 8. **Checked** (`check_ia.py -s`, campaign,
  autopilot up to the field of Nav 2) : 1 500 steps in the field, 0 difference (225 objects created,
  31 062 collisions) ; entry into the zone ; shots (`-k`) : 20 asteroids hit, 4 fragments, 0 difference.
  Mines (`0x48f3e`, `0x49033` : `660E`) : not in this mission, not checked.
- **Death of the player** (2026-10-27 ; end of the flight `[AE]` = 4 : object 0 destroyed `0x2e449`, pilot killed
  `C8B8`, or counter `9D96` ; dispatch `0x40514`, table `0x4084e` : 4 -> `0x3b300`, then `0x3f63c`,
  funeral `0x3a385(1)`) : `0x3b300` : AC = 1 ; images of the escorts returned (`0x30cea` : buffer of
  the view `0xe101`, types 13 `0x30771`, `0x30afb` per place) ; **cockpit returned** (`0x3f459`, if `2E10`
  : lists `2DD0` / `2DB2` through `0x3e946`, `75B`, `769`, `75F`, `926`, radio `0x25f61` / `0x31063`,
  table of the views `9EB2` = 0, `9D64` = class + 0x11) ; music (`0x7f11`, `0x7cc4`, `0x7eeb` : outside
  the model) ; sound `0x536`. **View 9** (`0x2a1bd` -> `0x3ea73(6)` : geometry 5, full screen 320 x 200 ;
  `0x2988d` : camera at the place of the player, turned backwards) : 8 steps, the first 7 with the
  scene (`0x6d7d`) and the broken cockpit (file of the cockpit, block 3), the 8th on the background `2E17` ; on
  top, the pilot who shields from the blast (PILOTANM.VGA block 0, images 0 to 7 at (160, 199)) ;
  view copied (`0x53bb`). Then images reloaded (`0x30d29`), **view 4** (chase, camera 0x4B000
  behind the player, nose on them) : 60 steps, the player explodes at the 3rd (`0x2e449(0)`). Finally
  `0x30cea`, screen (9EA2) **faded** to the colour `2E16` (`0xee9b(1, c, 9EA2)` : colours
  present on the screen `0xefd6` / `[7A3E]`, read through `[7A42]` (3 words of 6 bits), led together
  by `0xf039` (Bresenham : differences |d|, M the biggest, errors M / 2, one notch when the error
  exceeds M ; M steps) ; before each step a wait for the vertical retrace `0xe19c` (port 3DA : 70 Hz)
  then `[7A46]`), screen filled with `2E16`, palette restored from its shadow (`0xcc00`). **Esc** shortens the
  cinematic (outside the model ; 2026-10-30) : flag `0268:0023`, set by a routine of the int 8 (file `0xe74c`)
  while Esc is held (key table of the int 9, scan code 1 ; Alt X sets `0022`), cleared before the steps,
  tested after each image : end of the 8 steps, view 4 skipped if already set (Falcon : `cine_esc`, `hook_esc`). **Checked** : against the original (`check_ia.py -g -q`, campaign
  scenario where the player dies) : `0x30cea`, `0x3f459`, 0 difference (the record of `0x23aa2` stays open :
  what follows cannot be replayed by the tool) ; the fade : the 3 calls of the bench (two in
  the introduction, the death ; 63 steps each, fade to black) identical step by step to the model
  (`mission.fade`).
- **Ejection** (2026-10-27 ; **Ctrl E**, `0x64c0` in `0x6347` : new press, Ctrl held, seat
  (system 7, `D253`) not destroyed (4) ; draw `0xae23(D253, 0)` : 0 -> `AE = 2`, otherwise the sound of
  the failure `0x2229e`). Dispatch `0x40514` : `0x3b960`, then `0x249ea` (campaign : wave of the player
  `6EA6 + 0x2A [8CF4]` in state 3, carrier destroyed, and no enemy within 30 000
  (`0x45afa`) -> `AE = 3`) ; `AE = 3` : `0x3be82` (pilot lost) ; otherwise rescued (`AE = 0`, `2FFE`
  = 1, `C27C` = max(`C27C` - 1, 0), `C27A` + 1 (ejections ; at the 1st `3006` = 3), `2FFA` = 1, then the
  end of the mission). **`0x3b960`** : images of the escorts and cockpit returned, sounds of the map
  (`0x3f764`), music ; **view 9** : 10 steps, cockpit without canopy (file of the cockpit, block 3) and the
  pilot going up (PILOTANM.VGA block 1 : images `[2530 + 2k]`, `[253A + 2k]` if != -1, then 5 at y + 1 ;
  k = min(step, 4) ; y = 199, then -4, -8... (20 at most) from the 3rd step) ; table of the views of the
  capsule (COCKPIT.VGA, block 8 : `0x76e1`, size `0x113e1`, malloc `0x4adf`, read `0x71f0` ->
  `9EB2`), `628B` = PILOTANM block 2 ; **capsule** : object `6628` (`0x286b8`), class `0x38`
  (`0x2cacc`), `BB8E` = `0x7D00`, axes and position of the player, speed = up x -5 + that of the player ;
  **view 10** (`0x3ea73(7)` : COCKPIT.VGA block 7 full screen, geometry 0 of the table of the capsule ;
  camera = object 6600) : 10 steps, the cockpit of the capsule (blocks 0 and 5) going down ; camera : axes
  of the player turned (front = their up, up = -their front), 600 below the capsule ; **scripted camera**
  (overlay `0x4a3b0` ; `0x4a6e5` : `3BCE` = 1, `C42A` = 100 ; script at `2544` : `3 11`, `0xE 70`,
  `3 10`, `0xE 80`, `3 4`, `-1` ; commands : -1 end (`3BCC` = -1, `3BCE` = 0), `0xE n` wait of n
  steps (`BC08`, `0x4a68d` at each step from `0x2988d`), 3 v : view v on `3BCC` (`0x2a1a4`), 0xD end of the
  batch ; the other commands (0-0x10 : position, rotations, speeds of the camera...) are not used
  here) ; **view 11** (`0x3ea73(4)`, zero rotations of the camera ; the camera aims at object 6600 and goes
  back to 600 from it if it is nearer, then moves forward by its speed) ; 201 steps at most (end of the
  music `0x7f2e`), the capsule turns (pitch 4, `0x27d1f`), at the 10th the abandoned fighter explodes
  (`0x2e449(0)`, sound `0x536`) ; fade to `2E16`, screen filled, palette, music stopped.
  **`0x3be82`** (pilot lost) : AC = 1, cockpit returned, **view 13** (`0x3ea73(4)` ; player and `662C`
  motionless ; camera with the axes of 6600, nose on the leader of the wave (`0x45353`), 10 below and 400
  behind, moving back by 35 per step, nose on the player), `9D60` = TITLE.VGA block 1 ; 400 steps, from the 160th
  the text `[255A]` ("With your carrier destroyed, you drift endlessly through the void..."), from the 300th
  `0x25B1` ("THE END") : **`0x3e665`** (lines of 16 centred in 320 x 128, the y argument is not
  read ; letters without scale, image = letter - 'A', '.' `0x3A`, ',' `0x3B` ; step = right extent
  (`0xd565` -> `0xd306`) + 2 ; space 6) ; fade. **Checked** against the original (`check_ia.py -g -q -e
  20`, campaign, Ctrl E at step 20 : pilot rescued) : `0x6347`, `0x2a1bd` / `0x2a1a4`, `0x2988d`
  (views 10 and 11), `0x4a6e5`, `0x4a68d` (152 calls), `0x5515`, `0x286b8`, `0x2cacc`, `0x249ea`,
  `0x30cea`, `0x3f459`, `0x30d29`, `0x45353` : 0 difference. The lost pilot (carrier destroyed) does not
  happen in mission 1 : `0x3be82`, view 13 and `0x3e665` are not checked against
  the original (68030 = model : aff68).
- **Landing** (2026-10-28 ; `AE = 1` : `0x2acf9`, carrier (class 8) within 700 of its hull
  in front of the player, `COS_I` > 75 (the player faces it), `COS_J` > 70 (its nose towards the player),
  `B8` and `C9C` ; dispatch `0x40514` : `0x3f459`, `0x3c22e(662E)`, `0x3f63c`, then the debriefing
  `0x39c55(0x6f38())`). **`0x3c22e`** : `2E06` = 0, images of the escorts returned (`0x30afb(1-3)`),
  ships 0-9 removed (`0x30d62` : `0x286e6`), music ; SCRAMBLE.VGA blocks 8 (deck of the carrier
  seen from above, 4 images) and 4 (hangar) ; fighter = image of the class `C242` (`4A43 + 0x6F c`) ;
  `9AAE` = A812 ; scripted camera (script `264A` : 12 position of 3BCC, 11 its axes, 1
  rotations (90, 90, 0), 9 object 63 with the axes of the camera turned by -90, speed + its front x 20,
  3 15 : **view 15** (`0x3ea73(4)`, zero rotations ; camera : position + speed, `0x2b155`,
  `0x29800`), -1). **100 steps** made by the cinematic (`0x2988d`, counter `B0` / `B2`, `0x556c`,
  `0x5415`, `0x2acf9`, `0x2b06b`, `0x28d7b`, `0x2a9a6`, `0x8818`, `0x8939`, `0x53bb`) : objects 0
  (fighter) and s (deck : image 3, `C754 + 4s` = SCRAMBLE block 8) drawn at imposed places
  (`ACC4` / `AD44` ; type 12 for the time of the drawing), scale of the fighter `B8F6` = (`C6D2` << 4) / n
  (n = 20, + 2 per step), its y and its image (`BB02`) through the tables `25C2` / `25F2` (24 steps going, 24
  coming back), the deck slides (`9AE6` - 2 per step). Then camera on the carrier ; **sprites** (overlay
  `0x38ea0` : `0x39424` sets, `0x392a5` draws ; table `2042`, 0x16 bytes : x, y, dx, dy, base, image,
  script (`+B` : one byte per word, 0x00-0x3F next, 0x40 back, 0x80 | n jump), image (`+D`), angle,
  scale, flags ; SUPERTM `[7A8A]` on `[9AAE]`, offset by (`9AE6`, `9AE8`)) : 0, 1, 3, 4 (hangar) ;
  **35 steps** (`0x6d7d` ; camera yawing -1 ; fighter at scale 0x6000 / n, n from 100 to 66), then
  **50 steps** of arrival (tables `260A` / `261C`), sounds `0x5a6`, `0x56e`, `0x5ae` ; end : music stopped,
  `0x30afb(0)`, `3BCE` = 0, `2E06` = 1. **Checked** against the original (`check_ia.py -g -q -l 20` :
  player placed in front of the carrier) : `0x392a5` (580 calls), `0x39424`, `0x30d62`, `0x2988d` (view
  15), `0x2acf9`, `0x2a1bd`, `0x3f459` : 0 difference ; 68030 against the model (`LANDING=30 aff68.py c 100`) :
  185 images, 0 different.
- **Modes of the cockpit's screens** (2026-10-31). Each screen i (0 left, 1 right) has a stack of modes : depth
  `D1A0 + i`, entries `BF32 + 8 i + 2 k` (`0x22029` the mode ; `0x22048` back to the base in a mode ; `0x220c6`
  push ; `0x220fc` pop). Modes : left 1 weapons, 2 damage (D : `0x25100` / `0x2523f`, not done), 8 ; right 3 target
  ("AUTO TARGETTING"), 4 radio, 5 navigation, 6 face ; 0 : damaged (both : `0x249ca` = `0x23f12(i, 1, 2E1B, 0x17, 0)`
  each image : sound `0x516 + 8 x 0x17`, SUPERTM entry 5 `[7A9E]` (`0x74c6`) : the screen's clipping in noise,
  colour where a byte of the PC's BIOS ROM (F000, random offsets) has bit 0 set, else 0 : not reproducible, the
  Falcon draws its own noise). **`0x24c6d(i, mode)`** : W (0 1), T (1 3), D (0 2), G (0 1), C (1 4), N (1 5 :
  `0x64fa`), A (1 5 if not), **the fire with a target, the right screen in navigation : (1 3)** (`0x59ea` ->
  `0x5a24`) ; view 0 only ; system 3 damaged (and 4 for the radio) : `0x222fa(i, 0x17)` (the noise, the message,
  then mode 0) ; else sound `0x5de` ; a new mode : pushed popped (`0x24c3d`), `0x221a9`, `0x22048` (4 : `0x25e36`),
  `0x24a1f` ; the same : 1 G `0x24f77` (next gun), else `0x24fad(-1)` (next weapon), 2 `8DF2` = 0, 3 `0x24022`
  (next target), 4 `0x25f58`, 5 `0x32e7f` (the map). Falcon (radio.i `F_24c6d`, instruments.i `scr_222fa`, pilots.i
  `su_noise`) : all but mode 2 (D does nothing), G's and T's "same mode" (nothing).
- **The pilot's hands** (2026-10-31 : seen in the original by the owner, not in the bench nor the port) : image
  block `[A88C]` (entry 16 of the cockpit's images `A84C`, list `2DB2` : 0 with the keyboard, apparently loaded with
  a joystick) ; `0x24250` : image `8D46` from the stick (C3AC / 2 : 8..12 or 4..8 ; C3AA / 2 : 12..16 or 0..4) ;
  `0x242b7` : images `8D46` and 0x11 (offset `717 + 4 x 8D46`) through a buffer (`A96E`, saved / given back
  `0x7a5a`) ; calls `0x243cc`, `0x243eb`, `0x2435d`, `0x246a6`, `0x24b6b`, `0x3f203`, `0x3f492`. **Loaded only
  with EMS** (`7680`, int 67h : `0x3fee5` loads the lists `2CDA`, `2D22`, `2D40` = (A84C, COCKPIT.VGA 0), (A88C,
  PILOTANM.VGA 3)) : GOG's DOSBox has EMS, the bench does not. `0x3f20f` (cockpit) : A97E = screen clipped to `4798 +
  8 c` (Hornet : 120,152 - 203,199), buffers A96E / 9F14 (`0xcc2f`, `0xdc35`) filled with 2E16 ; `0x243eb` (start of the
  stage) : 712 = FF, A97E -> 9F14, `0x243cc` ; `0x243cc` (each step, `0x24bba`) : `0x24250`, if 8D46 != 712 :
  `0x242b7` ; `0x2435d` (TrainSim, end of `0x24a1f`) : the right screen's part in the rectangle into 9F14 ; `0x24660`
  (cursor of the messages) : its image into 9F14 too ; `0x3f459` : the buffers freed. **Falcon (2026-10-31)** :
  loaded on the 68040 / 68060 (`hands_load`, `ems_on` : the memory of a PC with EMS ; 2026-10-31, cost on the 030), instruments.i `hands_*`, model instruments.py
  (buffers : segments B000 / B400, lines of 320) ; not compared with the original (no EMS in the bench) ; aff68
  0 difference ; cost (Hatari, VOLB / VOLBNH `-DNO_HANDS`) : turn 22.71 -> 23.48 ms, conversion 4.96 -> 5.10.
- **Pause, missiles, missile camera** (2026-10-31 ; keys of `0x6347`). **P** : `0x62af(Ctrl ? 0 : 1)` then
  `0xee5e(1)` (`84C4` = 1, `84B8` = 0). `0x62af(1)` = `0x61db(9999, "GAME PAUSED")` : `0x37b40(1, text)` opens a box
  (overlay `0x379c0` : window allocated at `1E64`, contexts stacked at `80CC`, the screen under it kept) : rectangle
  of `1E5C` (24, 40, 296, 60 : PC words) all `2E16` first, then x `159 - w / 2` to `161 + w / 2` (w : width of the text,
  `0xd20d`, font 1), frame `2E1A`, inside `2E18`, text "%P" (paragraph, centred) colours `2E17` / `2E18` at y0 + 6 ;
  then `0x6137` : `0xee36(20)` (20 ticks), `0xa318`, `0xe86e` (a key awaited), `0x79fe` ; `0x37c59` : the box closed,
  the screen given back (bench : 0 pixel changed by the pause ; DGROUP : the paragraph's variables `80E2`..., the
  heap). `0x62af(0)` (Ctrl P) : `0x6137` only. Falcon : `disp_62af` (cockpit.i ; context FD80, descriptor FDA0) and
  `pause_wait` (flight_game.s, hook_pause ; then the key released) ; `VOLPZ.PRG` : the box identical to the bench's
  to the pixel (123 pixels of text, 160 of frame). **Return** with a weapon of type 0x21 chosen (`6632`) : `0x303cf(0)` :
  the first weapon of category 0xA (word +2 of its ship_class) ready (+5 = 0), `0x2f782(i, k, type, 20)` ; for the
  player `0x2f782` calls `0x2244c(k)` (cockpit's display of the departure, weapon removed, `6632` = -1, `0x24fad`)
  instead of `0x2c9c0`. (The Hornet of the TrainSim has types 24 and 28 : Return there fires through `0x2f67e`, the
  first weapon of category 11 : what we called "the decoy" is the missile.) **F8** (campaign) : `6643`, the camera
  on the missile : Return then `0x2a1bd(6, s)` (`0x2a636` : full screen ; camera 600 along the missile's right, the
  player's top, its front towards it, still ; `9EA0` = 0x20, `9150` = 0) ; each step `0x29cd5` : towards it ; far
  (> 250) : speed = distance / (`9EA0` / 2) (`0x270da` : fdiv), `9EA0` - 1 down to 8 ; near : stays at 250 ; state 0 :
  turns only ; the missile gone (`6626` = -1) : still, `0x2a1bd(0, 0)` 20 steps later (`9150`). check_ia (campaign,
  F8 + Return) 0 gap ; aff68 0 difference.
- **Take-off** (2026-10-31 ; `0x40514`, after the briefing `0x35c61(series, mission)` : `0x3906a`, then `C242` =
  class of the player's record (`6E80 + 0x2A [9560]`), then `0x397f8` ; overlay `0x38ea0`). **`0x3906a`** : music
  0x1B (`0x7cc4` or `0x3f764`, then `0x7eeb(0x1B, 1, -1)`), `0x542b`, SCRAMBLE.VGA block 0 (`9AC8`), heads
  variant `9AD2` = (`0xae06()` + 3) & 3, sound `0x586` (vol 0x40, pan 0x40, id 10, prio 5) ; `0x38ea0(24)` :
  per image (`B0` / `B2`) 4 panels of the corridor (images 0, 1, 0, 1 at `201C` + 320 k), pilot `200E` at
  (`2018`, 0x7F - bottom of the image : `0xd565(3)`) and its head `[2010 + 2 v]`, pilot `200F` at (`201A`, 0x89 -
  bottom) and its head `[2011 + 2 v]`, `0x54f8` ; images 7-0x13 ; each step `201C` -12, `2018` +2, `201A` +3 ;
  then 24 images at the door (panels of image 2, pilots 0x15-0x1A at y -14), `0x38ea0(24)` again ; sound
  released (`0x8494`), `0x5490`. **`0x397f8`** : `9AE4` = `9B10` = `9ADE` = 0, `9AEC` = -1000 ; images : fighter
  (file class + 0x11, block 8), SCRAMBLE.VGA blocks 1 (hangar), 2 (pilot, image `9AE4`), 3 (support `9B10`), 4
  (sprites 0, 2, 3, 4 by `0x39424`) ; start by the class (jump table `cs:0xdad` : fighter `9AB8` / `9ABA`, canopy
  `9ACC` / `9ACE`, class 0 : angle `9AEA` = 316) ; `0x394d3` : 10 images (up and forward), 27 (forward, pilot
  `9AE4` + 1, support up to 0x19), then 23 (table `cs:0xda5` : class 0 canopy turned + 2, classes 1-3 slid - 2,
  class 2 at the 0x15th : down ; support up to 0x23), sounds `0x59e`, `0x58e`, `0x596` (pan by `9ACC`), wait
  `0x7adb(60)` ; `0xb76f`, `0x5490` ; music stopped if `9D86` = 0. Esc (`0268:0023`) ends each part. **Rate** :
  132 images in 610 ticks of 60 Hz (an image every ~5 ticks : the cost of the panels on the PC of reference).
  Falcon : `scramble.i` (`VOLSC.PRG`), images through `image_cine` at `cine_pace60` = 5 ; same sequence as
  the bench's captures (not compared to the pixel).
- **Music of the briefing** (2026-10-31) : the briefing loop starts it (`0x33365` : `0x7eeb(0x18, 2, 1)`, faded
  in 1 tick), scene 0 (`0x33c57`) queues `0x7eeb(0x19, 1, -1)` after its 22 frames (`0x33d99`), scene 5
  (`0x33e5e`) queues `0x7eeb(0x1A, 1, -1)` at its start (`0x33e84`) (bench : ticks 2 109, 2 324 and 7 371 of the
  campaign's path). Without the 0x18, the 0x19 waited for the end of the barracks' piece (a loop) : no music
  (real Falcon, 2026-10-31). Falcon : briefing.i (`brief_start`, `brief_step` scenes 0 and 5) ; `VOLBM.PRG`
  (`-DSTART_BRIEFING -DMUSIC_TRACE`) : the pieces at `$3f0` (scripts/memtrace.sh) : 0x18, 0x19 queued, then
  0x1A.
- **Red flash at an impact** (2026-10-31) : the view's background is colour 191 ; `0x556c` (view 0x13) calls
  `[7A46]` (TM.DRV entry 5 : a DAC register) with the components at `9EFC` (0x30 at an impact, - 4 per
  step : red fading) ; `0x55be` does the same for the lights (components `A868 + 6 k`, colours 185-190).
  `2E25` is never written.
- **Debriefing** (2026-10-28 ; after the landing : `AE` = 0, `662E` = -1, `0x3f63c` (end of the
  mission : to do), then `0x39c55(0x6f38())`). **`0x6f38`** : state of the fighter 0 to 3 (failures `C17A`
  x 5, + fuel lost `D22C` x 30 / class `+0x10`, + 2 x sum of the 4 lost armours (`C85E`...)
  x 4 / max (class `+0x5F`...) ; thresholds 5, 40, 70). **`0x39c55(g)`** : music ; `0x542b` (screen
  cleared, clipping lines 24-151, buffer of the scene `9ED6` 320 x 128 allocated, `0xdc35`) ; `[2330 + 2 g]`
  damage (0, 8, 16, 24) drawn at random among 32 without duplicates (`0xae23(31, 0)`, `9A90`) ; images :
  file of the cockpit block 8 (fighter, `9AD8`), SCRAMBLE.VGA blocks 1 (hangar), 3 (support), 4 (sprites),
  9 (damage), 5 (mechanic), 6 (mouth) ; `0x54aa` (context of the subtitles `A82A` : `A98E` = screen
  from line 152, font 0 through `0x74e5`, colours `2E17` / `2E16`) ; sprites 3, 4, 0, 2 ;
  places according to the class `C242` (fighter `9AB8` / `9ABA`, canopy `9ACC` / `9ACE`, angle `9AEA`).
  **30 images** (`0x394d3` : one image every `B2` steps ; hangar, sprites, support, fighter, canopy
  (class 0 : rotated by SUPERTM), damage (table `20B0 + 0xA0 c + 5 d` : image, dx, dy), mechanic,
  mouth ; copy `0x54f8`) : the fighter moves forward (y - 2) ; **30 images** : the mechanic comes in (x - 4,
  y - 1), the canopy opens, the mouth follows `[237B + 2 g]` (bytes, 0x40 at the end) from the
  8th ; subtitle `[2338 + 2 g]` (four lines of the mechanic, from "got away
  pretty clean" to "back alive", by the damage)
  through `0x109b2` ("%X%Y%F%s%P" : x 0, y 160, colour `2E18`) ; wait `0x7adb(300)` (ticks of 60 Hz, or
  a key) ; images returned, `0x5490`. **Checked** : against the original (`check_ia.py -g -q -l 20`) :
  `0x6f38` (23 calls) and the sprites (`0x392a5`, 580 calls with the landing) : 0 difference ; `0x394d3`,
  `0x54aa`, `0x74e5` : not recorded by the tool (calls close to boundaries, `0x74e5` -> `0x72db` ;
  `0x54f8`) ; 68030 against the model (`LANDING=30 aff68.py c 100`) : landing and debriefing, 245 images,
  0 different, identical final screen (subtitle) ; images similar to the captures of the bench.
- **End of the mission** (2026-10-28). **`0x3f63c`** (before the debriefing, if `2E12`) : buffer of the view,
  scenery (`0x3ef82` : `9F46`, objects `2E08` through `0x3eeb7`), asteroids (`0x487be`), objects 0 to 63
  (`0x286e6`), images of the lists `2CDA` / `2D22`, escort 3, image pointers of the classes reset
  (`0x3f66b`). After the debriefing (`0x406d8`) : **`0x40143`** : record of the player (`C240`, records of
  0x26 bytes at `9912` : +0x1E rank, +0x20 missions, +0x22 kills) : thresholds of 5 and 25 kills
  (`C250`, `C251`), class flown (`C24C`), missions 1, 5, 10, 15 (`C24B`, `C252`-`C254`), kills
  + `9E12`, step of 5 -> `C27C` + 1 ; wingmen 0-7 (`98CA`) : that of the mission (`662C`, `D1A2`) one
  mission and `9E16` kills, the other living ones (`C260`) 0 to 2 missions and 0 to `9E12` kills at
  random (`0x40120`). **`0x40301`** : date (`12E6`) ; points of the mission (`0x402af` : objectives
  fulfilled, `0x227ac` : `D25E + 0x19 i` bit 1 ; `0x4026e` : all ; equal -> `C27C` + 1) accumulated in
  `C280` ; next mission (`C255`) ; end of the series (record of the series `9A88 + 0x5A (C256 - 1)` :
  +2 missions, +3 threshold, +5 cinematic `3008`, +6/+7 series and class if the threshold is reached, +8/+9
  otherwise, `300A`) : series done (`C258`, `C257`), change of fighter (`3000`, `2FFA`) ; medal
  (`3006`) if the threshold of the mission (+2) is at most `9D94` (= `C27E` - 15, at least 0, if `9E42`).
  Table of the series : CAMP.000 block 1 (13 series of 0x5A bytes ; missions at +0xA + 0x14 k), at `DFCE`
  in the original (near heap). Then (`0x406e0`) : series and mission of before put back, promotion
  (`C27C`, `2FFC`, rank +0x1E), `0x35cf8`, ceremonies (`0x33511`), end cinematics (`0x3d7fc`,
  `0x3de42`, `0x4847b`, `0x3e189`), funeral (`0x3a385` : done), `0x35e33`, `0x40473`, `0x40c66`, then
  `0x40514` returns 1 and the loop of the missions (`0x503b`) calls it again : the bar.
- **Between two missions** (2026-10-30 ; `0x40514` after `0x406e0`) : next series -1 (`0x4077a`) : medal
  (`3006` : `0x33511`), cinematic of the end (`3008` : 0x40 / 0x41 / other), `300C` = 0, returns 0 (the menu, the
  introduction) ; otherwise : wingman's funeral (`9E42` : `0x3a385(0)`), `0x35e33` if `2FFA` = 1 (scene,
  music 0x24, BRIEFING.000 block 1, `0x34b2e(4, ...)`), medal (`3006`), cinematic (`3008`), next series and mission
  put back (`0x4082a`), **`0x40473`** : date (`[9558]` : day + `0xae23(1)`, + 5 more if `C255` = 0 ; past 365
  the next year), **`0x40c66`** : 3 pilots play the TrainSim (pilot `0xae23(14)`, not the player, not a dead
  wingman `C260` ; one absent from the table of the scores only if rand() x 100 / 0x8000 <= 20 ; his entry, else
  `0xae23(5)` ; score + 50 + `0x86b6`(gap / d) x d, gap = first score + 2000 - his score, d doubled while gap / d >
  30 000, kept between the pilots ; `0x40b68`), `1BB6` = 1, returns 1. Start of each call (`0x40539`) : `3006`,
  `3008` = -1, `2FFA`-`3000` = 0, `2FFE` = 0, `1BB6` = 0 before the bar. **Ejection** : pilot lost (AE = 3 :
  `0x3be82`) -> returns 0 (like the death) ; rescued : AE = 0, `2FFE` = 1, `C27C` = max(`C27C` - 1, 0), `C27A` + 1
  (ejections ; the first : medal `3006` = 3), `2FFA` = 1, then `0x406d8` (no debriefing by the commander : `2FFE`).
  Checked : `0x40473`, `0x40c66` against the original (`check_ia.py -s tools-py/wc/scripts/campaign.txt -g -q -l 20 3000
  1 40473 40C66` : 1 call each, 0 gap) ; 68030 against the model (`LANDING=30 aff68.py c 100`, seeds 2, 3, 5 : 0 gap).
- **Debriefing by the commander** (2026-10-28 ; `0x406e0` : series and mission of the mission put back, without
  ejection : promotion (`0x406fa` : draw 0-5, `C27C` + draw > 7 -> `C27C` = 0, `2FFC` if the rank
  (+0x1E) is below 3 (`9D90` zero) or below 4 (`9D90` positive), `2FFA`), **`0x35cf8(a, b)`**, rank + 1
  if `2FFC`). `0x35cf8` : music 0x21 if no point or more than 70 % of the points, otherwise 0x22 ; data
  of the mission (`0x3601a`), scene (`0x542b`, `0x54aa`, `A98E` cleared) ; `0x35f33` : BRIEFING.000 block
  4 a + b, its 10 parts (briefing `976A` / `9766`, **debriefing `9762` / `9756`**, conversations of the
  bar...) ; debriefing room BRIEFING.VGA block 6 (`[988C]`) ; lines played by **`0x34b2e(1,
  ...)`** ; images returned. **Conditions of the lines** (word +5 of the line : offset of a string ;
  `0x3455c`) : operations (byte) followed by decimal numbers ended by ',' or ')' (`0x34518`, atoi
  `0x29ad`), the last one being the target line ; the first true operation jumps to this
  line (without playing this one), otherwise the line is played. 1 go to ; 2 / 3 `C27E` < / >= a ; 4 / 5
  / 29 / 30 state of the wingman a (`0x344c2` : `C260 + 2 a` = mission of their death (4 series + mission), 0
  alive : 3 ; this mission : 1 ; before : 2 ; after : the original returns `C255`) != 3 / == 3 / == 2 / ==
  1 ; 6 / 7 `9E12` zero / not ; 8 / 9 `9E16` ; 10 `2FFA` zero ; 11 / 12 objective a (`D25E + 0x19 a`) bit 1
  no / yes ; 27 / 28 bit 2 yes / no ; 13 `976E` == 4, 14 < 3, 15 == 3 ; 16 `2FFC` != 1 ; 17 `2FFE`
  zero ; 18 `2FFE` == 1 and `C27A` == 1 ; 26 `C27A` > 1 ; 19 `3000` != 1 ; 20-23 `C242` != 0, 2, 3, 1 ;
  24 `C242` != 1 and < `3002` ; 25 the opposite ; 31-34 flags of `C270 + a` (bit 0 no, yes ; bits 1 and
  0 no ; bit 1) ; 35 / 36 points fulfilled == / < possible ; 37 / 38 all the objectives fulfilled
  (`0x34494`) / not. **Scenes of the debriefing** : 10 (`0x3436e`) : tracking shot of the room, 48 frames
  (background images 2 and 3, layers 4/5, 8, 7, the wingman of the series `D90` (image `D90` + 9, and 6) if they are
  alive ; positions `164F`-`1657` reduced by max(t + k, 0), t = table `161D`) ; 11 (`0x36424(11)`) :
  gestures of the commander (phonetics) in this room (image gesture + 0x11 at (`[1657]`, 0x35)).
  **Checked** against the original (`check_briefing.py -d`, forced landing) : order of the lines
  (conditions) and 13 subtitles out of 13 identical ; 68030 against the model (`LANDING=30 aff68.py c 100`) :
  lines chosen by the 68030 identical, 1 841 images, 0 difference ; end of a won series (`SERIES_END=3000` :
  Enyo 2, other branches), 1 237 images, 0 difference.
- **Funeral** (2026-10-28 ; `0x3a385(p)` : p = 1 the player, after `0x3b300` and `0x3f63c` ; p = 0 a
  wingman dead during the mission, `9E42`, after `0x35cf8` if the next series is not -1 (`0x407e1`),
  before `0x4082a`) : music 0x20 (`0x3f764`, `0x7eeb`), `7732` = 1 ; eulogies : BRIEFING.000 (file
  `[1E6A + 2 [9D90]]`) block 0 : player : offsets `4 (k + 2)` / `4 (k + 3)` of the header, k = 2 `[239D
  + 2 [C256]]`, then 0 / 4 (farewell in close-up, c = 6 : foregrounds 10 and 11 of `[9AE0]`, the salute) ;
  wingman : 0x30 / 0x34 (the commander ; operation 30 : the eulogy of the dead wingman), then 0x28 / 0x2C
  (the farewell of the player, scene 29) ; player : `9D60` = file 9 block 1 (letters). Scene `0x542b`,
  state (`9AA8` `9AAA` coffin, `9AB2` its scale 0x7000 / v, `9A8C` `9A8E` bay, `9B16` `9B18`
  images 7 and 6, `9B0C` scale of the streaks 0x1000 / v, `9AF0` 7 streaks, `9AB6` / `9AB0` guard
  of honour) ; `0x54aa`, `0x3eeda(0)`, `[9AE0]` = BRIEFING.VGA block 9 ; star field
  `0x3af36(9ED6, -1, 16)` : 10 fixed (images 0x20-0x25 of `[9F46]`), 16 moving (kind k = 0-15 :
  speed `[24D2 + 2k]` x direction, image `[24F2 + 2k]` + 0-3 ; `0x3b07b` : x + dx, next image among 4,
  out : new kind on the other side). Then `0x34b2e(3, ...)` (first eulogy ; mode 3 : background of the
  close-ups 2E25) ; 10 images (`0x3a15e`), "Company..." (`0x109b2`, 2E18), 15 ; "Atten-SHUN!" (sound
  0x636), 10 ; `9AB6` = 3, 10 ; "Prepare arms!", 10 ; `9AB0` = 5 (sound 0x60e), 10 ; second eulogy ;
  three volleys : "Fire!", 10 images, streaks (`2383` + bay, sound 0x5fe), 24 images, the coffin moves away
  from the second one ; finally `0xc942`, the coffin moves away until the end of the music
  (`0x7f2e`) or, without music (`772C` 0 or 3, `652` zero), 160 images ; player : "THE END" (`0x3e665`,
  `23B9`) from the 110th. End : images returned, `0x3ef82`, `0x5490`, fade (`0xee9b`), `7732` = 0.
  Image `0x3a15e` (B0 / B2) : stars, bay (0), coffin (8, `0x7a8a`), guard (1, `9AB6`, `9AB0`),
  streaks (9, - 6 per image), images 7 and 6, "THE END" ; `0x54f8`. Scene 17 of the engine (`0x3a314`) :
  subtitle (`0x109b2` "%X%Y%F%s%P", colour `[9886]`), images of the ceremony until the timer.
  Scenes beyond 0x3b (255) : no preparation, the animation of the previous one goes on ; speaker
  0xff : previous colour (`9886`). After those of the player, the original goes to the introduction.
  **Esc** (2026-10-30) : the flag `0268:0023` (Esc held, int 8 ; see the death) cleared before the first eulogy ;
  the replies' engine `0x34b2e` ends after the line where it is set (`0x34f32`), and the funeral tests it
  after each eulogy and each group of images : jump to its end (`0x3a9c3` : images released, fade).
  Space only moves to the next line of a eulogy. Falcon : `fu_esc` (images), `rl_esc` (lines), `fu_end`.
- **Collisions** (modelled, 0 difference ; `0x2b89d` according to the type of i) : **decoy** (11,
  `0x2bb31`) : except against its shooter during its delay, thrust = speed x mass (`0x28802`),
  then explosion, zero speed. **Missile** (10, `0x2bade`) : test on the image (`0x48610`,
  graphics driver outside WC.EXE : recorded at the call site and replayed), end or explosion.
  **Ships** (12, 13, `0x2bbef`) : a type 9 or a missile without a shooter hit -> end (test
  on the image) ; against a ship, once per contact (bytes `C078`) : sound effect 0x1C, j
  pushed back to the sum of the radii along `C6B2` (ratio bounded to 0x7D000), speeds along
  the impact (`0x27613`) : i += D x clamp((mi - mj) / (mi + mj)) + Cj, j += D x clamp(2 mi / (mi
  + mj)) + Cj (sic : 2 mi), ratios bounded to [0x40, 0x400] ; torque `0x28ae9` (inertia
  `C9BA` / (radius x 0x123c), force = transverse component x (|new speed| x mass x 6 +
  10)) and damage (|relative speed|^2 / 2, `0x2d349`) on each side ; against a type 13, i
  moves back and takes its speed. Checked : four opponents (sixteen games without forcing ; option
  **`-c`** : the opponent placed against the player every 60 steps, 28 impacts) ; collision of a
  missile written, its hit not confirmed in the games (manoeuvre 22 forced).
- **Destruction of a ship** (modelled, 0 difference ; `0x2e7c5`) : named pilot (byte `D1A2` >
  8) whose flag 0x20 is set (`C270 + pilot - 9`) : they escape once (flag
  cleared, aggressiveness -25, manoeuvre 0x15, structure `D22C` / 2, radio 6) ; other named
  pilots : one time in two nothing. Kill (`0x2e30a`, original shooter `0x2e647`) : music
  (`0x7fff` -> `0x7eeb`, outside the model) ; opponents : radio 5, points (`0x2e295` -> `0x2e213` :
  per class 9-21, ranks 1-8 -> 7 to 75 points, `C27E` ; player : `9D94`, long word `9D98` x 10),
  counters `9E12` (player) / `9E16` (wingman). Explosion (`0x2e449`, types 12) : radio 7
  (named pilot, leader of the group, or 3 %), death of a pilot (`0x30447` : team mate, or named
  pilot `0x44d53`), loss of the wingman (`9E42`), state 9, timer 8, group (`6EA6 + 0x2A x
  C974`) = 3, fireball (`0x2e36e` : class 0x31 instead, size x size / 256), blast
  (`0x2e67f` : beyond 1 point, thrust force / mass `0x287b1` and damage, at most 100, from the
  original shooter), sound effect 4. **Radio** (`0x24410`, modelled) : number of the message stored in
  the byte `D236 + i` (said later by the cockpit) for the ships 0-9 with a named pilot, of
  class 8, of the group of the player or of team 1 ; silent wingman (`ADE`) : -1. Checked : `-t`,
  four opponents, 1 500 steps ; kills on all four (Dralthi 5 and 7, Krant 3 and 5,
  Salthi 13, Gratha 15), explosions of ships, death of the player. Not
  modelled : type 13, new wave of the TrainSim after a kill (creation of a ship,
  order 4, mode 1). Named pilots : none in the TrainSim (ejection not exercised).
- **Lifetime** (modelled, 0 difference ; `0x2acf9`, each step, objects 0-60 ; timer `BB8E`
  counted down by `0x2acd2` to -1) : shot (8) at 0 -> end (`0x286e6`), or explosion for the
  class 0x1B ; missile (10) : byte `AE75` counted down, at 0 -> `0x2e7c5` ; decoy (11) : state
  `C364` 1 -> 4 when due (timer reloaded from the class +0xC ; class 0x1C : speed
  projected on the front), then explosion ; scenery 4 (class 0x3C) and 6 : end when the timer
  goes to -1 off the screen, 7 (classes 0x1B, 0x37) : immediate end ; ships (12, 13) : at 0,
  state 9 -> death `0x2e03b`, manoeuvre 0 -> end or new class (byte `C8AE`), 1 -> end ;
  class 8 near and in front of the player -> `662E`, `AE` = 1.
  **Explosion of a projectile** (`0x2e7c5` -> `0x2e449`) : class 0x30 (shot 0x1B, type 9) or
  0x32, blast `0x2e67f` (ships 0-9 within 1 000 : damage = power (class +0x12)
  / k^2, k = 40, 30, or 8 to 25 according to the distance ; player x 3/4 ; beyond 1 : `0x2d349`, not
  modelled), sound effect 4. **Death of a ship** (`0x2e03b`) : 7 debris (classes `DGROUP:D1C`,
  one series out of 4) and 8 fragments (type 4, class 0x3C), random positions and speeds (+ the
  speed of the ship / 2), 40 steps ; **third generator** `0xae06` (state `7728` / `772A`,
  in the zone of the music driver : e = 3 e + (low << 16), returns the high word ; `0xae23(a, b)` :
  integer between a and b). Checked : four opponents, seeds 3, 5, 9 ; manoeuvre 22 forced
  (end of the missiles) ; one death of a ship (Gratha, seed 9). Not modelled : blast that
  hits a ship, explosion of a ship (`0x2e449`, types >= 12), kill (`0x2e30a`),
  agony of a type 13.
- Frequency (TrainSim, 500 steps) : Gratha 9 hits (8 on the player), Salthi 4.

## Start of the game : main, title, menu, new campaign (2026-10-28)
Found in the code and the bench (`bench.py -s` : Esc x 3, "Start Vega Campaign", name, callsign, Return ;
captures every 60 ticks).
- **main** (image, `0x4fe0`-`0x5344`) : options of the command line (`argv` at `DGROUP:89C6` :
  `-?`, `-m`, `Z`n (`9A8A` = 1, `9D92` = n), `E` / `V` / `T` (`2E14`), `R` / `A` / `P` (`772C` :
  sound card), numbers through `0x17ad` = atoi ; series and mission at `C256` / `C255`, `17DE` / `17DD`),
  `0x3fa91` (once), then **the loop** : `0x492c0` (the introduction : the conductor ;
  skipped if a key already interrupted it, `0xcfc:23`), `0x104e8(0)`, `3004` = 1, **`0x3cb5a`**
  (title and menu) -> 0 : `0x404c3(0)` (Vega campaign), 2 : `0x404c3(1)` (Secret Missions), 1
  (Continue) : nothing ; then **`0x40514` as long as it returns non-zero** (one mission per call).
- **Title `0x3cb5a`** (overlay `0x3ca60`, 0xC1E bytes) :
  - **Attract demo** (skipped if `0xcfc:23`) : music 0x17, `AC` = 2, letters (file 9 block 1
    at `9D60`), images of the list `27BF` (`0x3e96f`, budget `9D7E` + 0x55F0 without a sound card), then
    in a loop : objects 32-45 freed (`6EA6`), wave 0x10 (`0x30e9f`), file 9 block 0 at `9D5C`,
    scripted camera (`0x4a6e5(664C)`) ; 25 steps (`0x5515` + `0x6b06`) with the text `[2666]` (the
    opening text, "In the distant future...", `0x3e665` at y 0x32), 110 steps
    (`0x6ca0`), 100 steps with the WING COMMANDER logo zoomed (`0x3ca60` : scale from 0xC8 to 0x10, -4
    per image) ; wave 0x11, `0x49123(0)`, 12 texts of the credits `[277F + 2k]` (70 steps with the
    text, 40 without) ; then until the end of the music (`0x7f2e`). A key (`0x7944`) stops
    everything : images returned, `0x3f63c`, music returned.
  - **Menu** (done : `title_menu.py`, to the pixel ; details : `docs/decisions.md`) : `0x4a2df`
    once (`27D1` ; reads the DOS date, draws day and month at random if it is invalid ; its
    next calls are neutralised (NOP) in this version : without effect with a valid date) ; buttons : file 9 block 4, images 0 "Start Vega
    Campaign", 1 "Continue Campaign", 2 "Start Secret Missions" ; `0x37c7e` (saved game ?) :
    buttons (0, 1, 2), otherwise (0, 2) ; places in the table `2797` (10 bytes per button : value,
    x, y, ... ; end -1), click zones `0xd306`, drawing at `9EA2` (`[7A4A]`) ; mouse cursor
    (`8501` = 9EA2, `0xea79(0x245, 0x168)`, `0xca76(0x64, 0xa0)` : starting position). Event
    loop (`0xe990` : 2 click, 3 and 5 key, 13 mouse moved) : keys of the table
    cs:0xBF2 (Return, S, J, C, Space) : S -> button 0, C -> button 1 (if there are three), Return and
    Space : like a click ; J : calibration of the joystick (texts `2A8F`, `2AB9`, `2AFA`, `76D6`...) ;
    other keys (M included) : `0x7ba1`. Click : button under the mouse (`0x3693e` / `0xd4f6`,
    bounds included) ; cursor : image 1 over a button (`0x3cb0c`), 0 elsewhere. `0x37c7e` :
    `9A8A` (option `z` / `Z`n : Secret Missions installed) -> true ; otherwise one of the 8 games of
    SAVEGAME.WLD (0x33C bytes, byte +0x11 not zero) -> true, and `9A8A` = 1 if its word -0x192 is
    positive.
    Secret Missions without `9A8A` : message `2B3C` (with `2668`) until a key, menu redrawn.
    End : images returned, mouse off, fade to 2E16 (`0xee9b`), screen filled, palette restored ->
    returns the chosen button.
- **New campaign `0x404c3(p)`** : `300C` = 1, `0x37869` (state of the campaign reset :
  copies `0x49c7`, `0x40ba8`), `3004` = 1, **`0x419ee`** (the TrainSim : with `3004`, no choice of
  the opponent : stage 2 (`3079`), score 4 000 (`9D98`) ; "Get Ready", wave won (`0x3b5c1` :
  bonus), the player destroyed (`0x3b755` : explosion `0x2e449`, "Game Over") ; then the high score :
  name and callsign in the cockpit, score table), `3004` = 0 ; `9D90` = `C282` = p ; table of the
  series (file `[1E66 + 2 p]` block 1 at `[9A88]`, `0x71f0`) ; `9D92` = -1, `1BB6` = 0.
- **The TrainSim `0x419ee`** (new campaign and bar) : `307B` = `3079` = 0, cursor, screen 9EA2 and
  `301E` kept (locals), `BFF4` = 4 (cockpit of the TrainSim), `9D64` = 0x15, score `9D98` = 0, `C4` = 0 ;
  without `3004` : choice of the opponent (`0x412d2` then `0x415d2(3079)`, 0 : back) ; with `3004` :
  **stage 2** (`3079`), **score 4 000**. Music 0x14-0x16, `0x2ccfe(9EE6)`, `C282` / `9D90` kept
  then set to 0 ; **stages** until `3079` = 4 : `3077` = 1, `0x6b9b`, `0x305c7(0, 3079)`, launch
  `0x3b4ee` ; with `3004` : time `9D96` = 100, `D22C` = byte `[49EC + 0x6F [BFF8]]` + 1, `D24E` = 4,
  `C430` = `C988` = `C432` = `C98A` = 0, `660B` = 2, `0x312dd` (next wave imposed), time = 25 ;
  `0x221a9(0)`, `(1)`, loop `0x6e29([307B])` : 1 (wave won) -> `307B` = 0 before stage 3,
  otherwise **"Victory"** (`0x3b5c1`) ; `3079` + 1 ; other (lost) -> `AE` = 4, **"Game Over"**
  (`0x3b755`), `3079` = 4. Then `C282`, `9D90` put back, `0x30cea`, `0x3f459`, `0x3f63c`, music
  returned, **high score** `0x4120e(9D98)`, table `0x412d2`, `3077` = 0. New campaign
  (bench) : "Get Ready", wave won (bonus), then the time elapsed : the player destroyed, "Game Over".
  - **"Victory" `0x3b5c1`** : fireworks (`0x3ade0` : 30 sparks at `9B1E`, 12 bytes : frame
    (-1 : free), x, y, colour 0-2, sound handle) ; TITLE.VGA block 0x11 at `9B1A`, letters (block 1)
    at `9D60` ; 80 steps (`0x6d7d`) : one chance in 8 (`0x86b6(7)`) a spark is born (after the
    first image), at random in the view (`A81A`, `A81C`), colour 0-2 ; image : `0x3ae00(A812,
    0x1E)` (image frame + 8 colour ; frame 1 : sound, placed according to x (`0x478d`) ; 7 : done, sound
    returned `0x8494`) ; "Victory" (`0x251E`) growing (`0x3e516`, scale 0xC800 / di, di from 500
    to 100 by 10), `0x53bb`. A key shortens it.
  - **"Game Over" `0x3b755`** : letters at `9D60`, the player explodes (`0x2e449(0)` -> `6600`), view 4
    (`6624`), `C42A` = 100 ; camera : position of the debris + its front x -0x2C00 (`0x2707f`, `0x26faa`),
    axes copied (`B1B6` -> `B492`), `B792` ; `0x27c33(0x3D)`, `0x26f4a(CDBE)`, `0x2988d`, `0x2a893`,
    music 0x16 ; 80 steps, from the 21st "Game Over" (`0x2526`) growing (di from 700 to 100).
  - **High score `0x4120e(score)`** : place in the table (`0x40b42(8)`, `0x40b68`), with `3004`
    : `0x411be` (entry of the name and of the callsign in the cockpit : the pilot of the player) ; otherwise
    `0x41116`, message (`0x3113` : the place, or `0x3157` : the score) `0x4118e`, wait `0x79fe`.
  - **Entry `0x410cf(y, x, prompt, field, n)`** : prompt (`0x10990`), empty field (`0x30AA`), then
    `0x40e8a(field, n, mode)` until it returns 1 : line editor in the current context
    (local copy of its descriptor, cleared to colour 2) ; cursor : a space with inverted
    colours (`0x40da3`), erased by `0x40df6` ; keys (`0x9ff2`) : Return (non-empty text) -> 1,
    Esc (non-empty text) -> 0 (field emptied again by the caller), Backspace (`0xcc53` :
    last letter erased), characters : alphanumeric (table of the types `0x304f`), space except as
    the first, n at most ; mode 1 : upper case (`0x281a`), 2 : digits. `0x411be` : name (13, at
    `[C240]`) at y + 2, callsign (13, at `[C240]` + 0xE) at y + 0xA, after "CONGRATULATIONS!..."
    (`0x30AE`) in the zone `300E` (`0x41116` : copy of 9EA2 clipped at `301E`, filled with 2E16 ;
    context `9DA0` font 1, colours 2E22 / 2E16).
  - **Reset of the campaign `0x37869`** : record of the player (`C240` <- `17C8`, 0x44 bytes),
    records of the pilots (`9912` <- `180C`, 9 x 0x26), score table (`0x40ba8` : base 10 000 +
    `0x86b6(2000)` ; 5 pilots drawn (`0xae23(14)`, not 8, not already taken), score - (100 +
    `0x86b6(1500)`) at each one ; 6th : the player (8), 0), pointers (`0x367a0` : `98CA + 2k` -> `9912 +
    0x26 k`, `C240` = `9A42`, `9558`, `9556`). Names of the table : pilot <= 8 : `9920 + 0x26 id`, otherwise
    `[3027 + 2 id]`.
  - **Table `0x412d2`** : screen cleared, cockpit of the TrainSim (file `[9D64]` block 0) ; context
    `9DA0` (font 1, colours 2E22 / 2E16) ; "HIGH SCORES" (`0x3026`) in a zone (`300E`, `0xdc35`)
    in the middle of the screen of the view, at a random height (`0xae23(0x4e)` + 0x1D) ; 6 lines
    (`0x40c49`, `0x40a52`, `0x40a1f` : name, score ; formats `0x319E`, `0x31A3`) ; wait
    (`0x408e8`, `0x40955`) ; zones returned (`0xe101`).
- **Close-ups (`0x357c2`, `0x35b0c`, `0x3595f`), complements seen at the bar** : the scene of a line
  is its byte masked on 6 bits (`[bp-0xa]`), bit 0x40 sets `1661` (accessory : `[9890]`,
  TALKING.VGA block 0xB, image max(`165B`, 1), drawn after the mouth) ; 0xFF : `1661` unchanged. Backgrounds
  `1659` = 2 (`165D` = 0 ; `0x3eeda(0)`, `9D46` = `9ED6` clipped at y 0x4C, stars `0x3af36(9D46, -1,
  0x10)`) and 8 (`165D` = 1, stars over the whole scene) : `165F` = 1, the stars move (`0x3b07b`)
  before each image of the close-up ; at the end of `0x34b2e`, `165F` : `0x3ef82`, `165F` = 0. `0x3595f` :
  one image every `[B2]` steps (`B0` = 1 at the start ; `B2` = 1 in the bench) ; a key (`0x7944`)
  shortens the line (the click of the bench, still held, shortens the first conversation).
- **A mission `0x40514`** (start) : `0x104e8(0)` ; as long as no mission is chosen :
  flags of the end of the mission reset (`3006`, `3008` = -1, `2FFA`-`3000` = 0) ; without `3004` : **the
  bar `0x36a71`** (returns 5 : the TrainSim `0x419ee`) ; otherwise **the barracks `0x38a1d`** (6 : back to the
  menu, `0x40514` returns 0 ; 7 : the mission ; 8 : the bar again ; `3004` reset to 0). Then the mission (`0x305c7`, launch, flight, end : already
  done).

## The bar and the barracks (2026-10-29, analysis)
- **Bar `0x36a71`** (overlay `0x367a0`, 0x10FB bytes) -> returns the chosen zone : 4 the door (barracks
  `0x38a1d`), 5 the TrainSim (`0x419ee`). Music 0x1E ; `0x35f33(C256, C255)` : conversations of the bar of
  the mission (BRIEFING.000, parts of the conversations ; lists at `9A6A` / `9A76`, 4 bytes per
  character) ; table of the series (`[1E66 + 2 [9D90]]` block 2 at `9A86` : per series and mission, 2
  bytes : the two pilots at the bar, FF : none ; their images : file 5 block pilot + 3, if they are
  alive `C260`) ; Shotglass : file 5 block 0xB (`98EA`) ; names : "Talk to %s." (`0x1C9A`) with
  the callsign (`[98CA + 2 p]` + 0xE) in `[1B9A]` / `[1B9C]`. Zones (table `1B52`, 5 words : value,
  x0, y0, x1, y1 ; end -1) : 0 (94, 59, 130, 95) Shotglass, 1 (161, 79, 180, 95) and 2 (210, 79, 240, 95)
  the pilots, 3 (180, 50, 250, 75) the kill board, 4 (275, 50, 319, 135) the door, 5 (0,
  100, 120, 190) the TrainSim ; places of the images (`1B42` : (94, 59), (161, 79), (202, 79), (158,
  28)). Scenery : file 5 block 0 (`9A82`) ; scene `9ED6` full screen, buffers `98B8` (`0x36973`,
  `0xdc35`), `98A8`, cursor `98DA` ; star field behind the window (`0x3af36(9D46, -1, 6)`,
  rectangle (54, 35)-(146, 72)). Loop : every n ticks (`0xee5e` / `0xe1b6`), the three
  characters animated (byte scripts : `[1B28 + 2 k]`, image per byte, FF : end -> idle gesture
  drawn at random : 9 + `0xae23(3)`), the stars (`0x3b07b`), copy ; events (`0xe990`) : click,
  Return, Space -> zone under the mouse (`0x3693e`) : 0-2 conversation, if the character is there
  (`[98EA + 4 k]`) (done : `bar.talk`, identical image by image to the original : `check_anim.py -b k`) :
  stars (`0x3ef82`) and scenery returned, scene `9ED6` clipped at y 0x7F and copied at y 0x18 (`9EA8`,
  `9EAC`), subtitles `0x54aa`, screen filled with 2E16, RECROOM.VGA block 1 (backgrounds of the close-ups) at
  `988C`, **`0x34b2e(2, [9A6A + 4 k], [9A76 + 4 k])`** (lines : BRIEFING.000 parts 4 Shotglass,
  8 pilot 1, 6 pilot 2 ; `0x35f33`) ; then `988C` returned, clipping of the whole screen, window and
  its stars (6), scenery reloaded, screen filled with 2E16, the next step redraws everything (`[bp-0x17]`) ;
  3 : **kill board `0x375d5`** (done : `bar.killboard`, to the pixel against the original, with
  a dead wingman), if more than `[84C0]` ticks (delay of the double click, 20) have passed since the last one :
  order `1BBC` (9 pilots, 8 = the player) sorted (key : kills `+0x22` x 1000 + 1 - sorties `+0x20`
  of the record `9912 + 0x26 p` ; each pilot swapped with a following one of bigger key) ; `1BB8` = the
  long at `[9558]` (the date) ; RECROOM.VGA block 2 on the screen (A83C) ; local context (font 3, colours
  2E17 / FF, paragraph 2) : "CARRIER - TIGER'S CLAW" centred at y 0xA, "PILOT" (0x3C, 0x18), "SORTIES
  KILLS" (0xB9, 0x18) ; per pilot, from y 0x2E by 0x10 : rank (`[17BE + 2 rank]`) and name in
  upper case (`0x3d35`) at x 0xA, sorties at 0xE6 and kills at 0x118, or "KIA" (dead wingman,
  `C260`) ; font returned, wait for a key (`0x79fe`) ; then 9ED6 filled with 2E16, the next step
  redraws everything ; 4, 5 : exit. End : images returned, scenery (`0x3ef82`), font, fade, music.
- **Barracks `0x38a1d`** (overlay `0x379c0`, 0x13B2 bytes ; done : `barracks.py`, to the pixel
  against the bench, 748 steps out of 749 : the only difference is the cursor at the first step) -> returns 7 (the mission :
  "Mission Hangar"), 8 ("Return to the Bar" : `0x40514` redoes the bar) or 6 (menu ; a game
  loaded, `0x38943` : to do). Music 0x23 ; scene `9ED6` full screen (`0x36973`, like the bar) ;
  scenery : file 5 block 0xC (image 0) ; status line (`0x368e0` : zones `1D12`, texts `1E0C`, 2 per
  slot then 16-19 : "Mission Hangar", "Return to the Bar", "Exit to DOS", "View your
  medals") ; SAVEGAME.WLD (`0x37d38` : rebuilt by `0x37cc8`, 8 empty slots "game %d", if its
  size is not 0x19E0) ; local state (`bp-0x80`, `0x37d83`) : per slot 10 bytes (occupied,
  counter `0xae23(13)`, period 13 + `0xae23(12)`, last t / 4), then the drop (y long `+0x52`,
  -99 : none ; speed `+0x56` ; wait `+0x50` = 20), the splash (`+0x5A`, 0x31 : finished), the
  lamp (`+0x5C` counter, `+0x5E` lit), the last t (`+0x60`), the last text (`+0x62`).
  `0x38385` : slot occupied (`0x381e3` : byte +0x11 of its 0x33C bytes) ; texts : empty ->
  `[1E04]` ("Save this campaign  ") for its two zones. Scene (`0x38429`) : scenery ; per occupied
  slot its image i + 1 at `[1DE4 + 4 i]` and light 9, otherwise 0xA, at (0x8F + (i % 2) 0x1F, 0xA7 +
  (i / 2) 5). Loop : every 2 ticks of 60 Hz (`0xee5e(2)`), `0x389f0` : panel 0x19 at (0x93,
  0xA7), wall of the tap 0x24 at (0x130, 0x90) ; t = `[84B4]` / 3 ; lights (occupied : counter + 1
  when t / 4 changes, reset to 0 at each period ; image 0x18 - counter, 0x18 beyond 12 ; empty :
  0xB) at (0x94 + (i % 2) 0xE, 0xA6 + (i / 2) 5) ; when t changes (its kept word, sign extended :
  beyond 0x7FFF, at each step) : wait - 1, at 0 the drop leaves (y -5, v 3), y += v, v + 1,
  beyond 0x73 : sound 0x62E, splash 0x25, wait 20 ; drop 0x1B + y / 40 at (0x12A, y) and
  tap 0x23 at (0x131, 0x2E) ; splash 0x25-0x30 at (0x12A, 0x8B), one image per step ;
  lamp : counter not zero -> lit inverted, at 0 : `0xae23(100)` < 90 -> lit ; otherwise one
  chance in 71 (`0xae23(70)` = 0) : counter 2-17 ; image 0x31 (lit) or 0x1A at (0x2D, 0) ;
  text changed : background of the status line (image 0x32 at (0x13F, 0xC7)) ; text (`0x36875`).
  Events (`0xe990`, table cs:0x139A) : mouse moved -> `0x7038` (text) ; click, Return, Space
  -> zone (`0x3693e`) : 0-15 `0x38943` (save / load) ; 16 (`300C` : a game) -> 7, 17 -> 8,
  otherwise `0x38061` ("Load a game first." `1F1A`, wait) ; 18 : confirmation `0x38812`, then exit
  to DOS (`0x4e65` : "You step out of the airlock...") ; 19 : medals (`0x33479`, if
  `[84C0]` ticks have passed). End : texts of the slots returned (`0x37eae`), scenery, font, music.

## Formats left to study
- Non graphic blocks (`SHIPTYPE` block 2, `PCSHIP` block 6, `COCKPIT` block 8, `MIDGAME` 1/2/5),
  `BRIEFING.00n` / `CAMP` / `MODULE` (scripts of the campaign and of the missions, text), `FONTS.FNT`,
  `MUSIC.MID` (41 blocks : Origin's MIDI format ? and `SUPERTM.DRV` / `TM.DRV` = music drivers ?),
  `*.WLD` (saves), `INTRO*.DAT`, `WINGLDR.TIM`.

## Routines
| address | name | role |
|---|---|---|

## Enyo 2 : the transport (2026-10-30)
- **Order 6 of a big ship** (type 13 ; `0x4334e` : orders by a table : -1 `0x43323`, 5 `0x41f68`, 6 **`0x42a64`**, 7
  `0x42ad1`, 10 `0x41ea8`, the others by ship_class : 0xF / 0x10 `0x43259`, 0xE, 0x11-0x15 `0x432f1`, else a
  generic one). `0x42a64` by the stage (C364) : -1 -> stage 0, first point (`0x4624e` : team 0, the list C462
  from the chosen point C684 - 1 ; `0x46164` : team 1 the point of its wave, else the next point of the list
  from C8AE + i + 1 : kind 0 its position D263, kind 1 the ship of the wave D25D or the point of that wave) ;
  0 `0x4283b` : `0x462c6` (disappears one time in 8 when a wave with an enemy waits near it and it is beyond
  10 000 of the player : `0x6dd3`, `0x46277`, `0x2e7c5(-1, i)`), own orders C236 & 7 = 6 : closest enemy
  within 15 000 as target, speed (cruise, half or maximum), own orders 2 : towards CA6A + 0xC i, within 1 500 :
  `0x22bb7` (team 0), its point = that of the order (ADC4, `0x26ec9`) : stage 1, state 5, else the next point ;
  1 `0x4296b` : waits (C34E up to 0x19, 0xFA for team 1), then faces the player, stage 6 and afterburner when
  20 steps more pass or the player faces it within 6 000 ; 6 `0x42a39` : maximum speed, at the 5th step **the
  jump** `0x30325` (view filled with 2E17 : the flash ; object of type 0x39 at its place and speed, then the
  ship : manoeuvre 1, BB8E = 6) ; others : tactical mode -1 (`0x41e94`).
- **Big ship destroyed** : `0x2e449` : 4 secondary explosions (`0x2d666` : object of type 0x32 at its place +
  a random vector of radius / 4 to radius / 2, `0x27167`), BB8E = class +0x10 / 4 + 8 ; agony (`0x2acf9`, state 9) :
  at BB8E = 7 the main explosion (`0x2e36e`, `0x2e67f`), else secondary ones while `0xae23(100)` < 50.
  **Damage** (`0x2d78b`) : accumulated in C17A (team 1 : damage / 8 ; a shooter without an enemy within 10 000 :
  the ships of the other team take it as target, one time in two, `0x2d723` ; else damage / 10, radio
  message 4 one time in 30 or so) ; past the class +0x10 : destroyed, else a secondary explosion.
- Tactical modes of order 2 (`0x42df7`) : 9 `0x421cd` ; 0, 2, 3, 5, 7 and others : mode -1.
- Bench : the original's debugging options (argument `Origin`, then `s`n series, `m`n mission, `300C` = 1 :
  "Continue Campaign" -> the barracks ; `w`, `l`, `t`... ; `bench.py` : `WC_ARGS`) ; `scripts/enyo2.txt`.
  Checked : against the original (`WC_ARGS="Origin s1 m1" check_ia.py -s tools-py/wc/scripts/enyo2.txt -g -q
  900 1` : `0x42a64`, `0x4283b`, `0x462c6` 225 calls, all the functions 0 gap) ; 68030 against the model
  (`MISSION=1 [AUTO=50] aff68.py c 3000`, seeds 1 to 3 : 0 gap, the transport destroyed included). Not met yet :
  stages 1 and 6 (the jump) : the transport escorted to its last point.

## Landing requested by the radio (2026-10-31)
- Message 12 to the carrier (`0x267f7`, offered while `C9C` = 0 and the carrier, class 8, is the target :
  recipient 2) : **`0x26470`** (objectives of the points not yet done, flag 2 of `D25E + 0x19 n` ; kind
  `D25B` until -1, ship record `D25D` : `6E80 + 0x2A r`) : kinds 0, 1, 3 done when visited (flag 1) ; 4 when
  the record's state (+0x26) is 3 ; 2 by the kind of its ship (+6) : 7 / 10 escort (state 1, set when its
  ship is within the radius `68A7` of the wave `955C` of the ship of the wave `955E`), 6 state 2, others
  state 0, the point seen (flag 4) ; then `0x2e213(0, 5 or 9, -1)` (5 if the record's +0 is 0 or 6).
  **`0x266f9`** : refused with an enemy within 20 000 of the player (`0x45afa`) ; granted if his health
  (`0x4646e`) is below 50, he has victories (`9E12`), his energy (`BE6C`) is below 1 000, or a point other
  than of kind 1 is done, or visited (kind other than 2). Granted : `C9C` = 1, reply 8 of the carrier
  (`0x24410`), the landing then follows near it (`0x2acf9`, `B8` = 1 from the start of a mission) ; else
  reply 9. Checked : against the original (`check_ia.py -q -s tools-py/wc/scripts/campaign.txt -n 20 -r
  "45:c,55:2,65:1"`, with and without `NEAR_VISIT=1` : refused and granted, 0 gap) ; 68030 against the model
  (`QUIET=1 NEAR=20 KEYS=... aff68.py c 150`, both cases : 0 gap). The count of the points (byte `BD18`) is
  at `BD19` on the 68030 (`NAV_N` : the word of object -1 of the types) : also fixed in the objectives of the
  debriefing (`briefing.i`, condition 37 / 38).

## The campaign after Enyo (2026-11-01)
- **Table of the series** (CAMP.000 block 1, 13 records of 0x5A bytes ; `0x40301`) : +2 number of missions (2 for
  Enyo, 3 for series 2 to 11, 4 for 12 and 13), +3 threshold of the points (word), +5 cinematic of its end (`3008` ;
  -1 none : Enyo ; 0, 1, 2, 3 ; 0x40 / 0x41 : the two ends of the campaign, series 12 and 13), +6 / +7 next series
  and ship_class if the threshold is reached, +8 / +9 else (Enyo : 2 Scimitar / 3 Hornet ; series 2 : 4 / 5 ; 3 :
  5 / 6 ; ... ; 12, 13 : -1, the end). Missions at +0xA + 0x14 k : +0 medal, +2 its threshold (word), +4 the points of
  the objectives (bytes). The ship_class flown in a mission is the mission's own (the player's record : series 4
  : Raptor then Rapier), `C242` only feeds the conditions of the lines and the change of fighter (`3002`, `2FFA`).
- **Cockpits** : PCSHIP.V00 to V03 (classes 0 Hornet, 1 Rapier, 2 Scimitar, 3 Raptor), block 6 the table of the views
  (3 704, 2 996, 4 190, 2 546 bytes) ; the hands' rectangle (`4798 + 8 c`) : y 152 to 199 (48 lines) for the
  Hornet, 151 to 199 (49) for the Scimitar.
- **`0x35e33`** (between two missions when `2FFA` = 1 : promotion, ejection, new fighter) : flag 0x23 of segment
  0x268 cleared, music 0x24, `0x3ab(0x24, 2, 1)`, BRIEFING.000 block 1 (lines at its +0, texts at +4), BRIEFING.VGA
  block 7 at `[988C]`, **`0x34b2e(4, lines, texts)`**, both freed, music 0x24 stopped. The lines : Colonel
  Halcyon's office (scenes 9, 12, 13, 14, 15, close-ups 20 and 29 ; conditions 16 to 28 : promotion, ejection and the
  Golden Sun, the new squadron by ship_class).
  Scenes (`0x34b2e`, tables at cs:0x1c73 animation / cs:0x1cd9 preparation, cs = 0x33310) : 9 the title (image 0
  of block 7, shown, wait), 12 to 15 the colonel (stars over the whole scene prepared when the scene changes ;
  each step : stars `0x3b07b`, images 3, scene - 8, 8 at (0x50, 0x7F)), both by `0x35232` (subtitle : `0x355e4`,
  A98E filled, `0x109b2` with the format at 1730 : x 0, y 160). A line whose text is empty : only its
  preparation (`0x34d82`). Checked : `check_anim.py -o` (2026-11-01).
- **Series** : 2 McAuliffe, 3 Gateway, 4 Gimle, 5 Brimstone, 6 Chengdu. **Not modelled yet** (met by the model) :
  big ships' orders 0 and 10 (`0x4334e`, type 13 : the launch of series 7 missions 1, 2, 8 (1), 11 (3), 12 (1),
  13 (1, 2) ; at the navigation points of McAuliffe 2, Brimstone 2 and 3, Chengdu 1), an object of type 1
  (`0x434cf` : McAuliffe 3, Gateway 3), the escort of a wingman fleeing (`0x44473` : Chengdu 2).
- **Map** : the orders' table `1192` has 11 entries ("Patrol" ... "Goto Warp", "err", "err", "Rendezvous", "err") ;
  `0x3259c` calls every symbol with (x, y, r, 0, colour, 1) (the circle, shape 2 : its "filled" = 0).
- **`0x30afb` with an empty place** (class -1 : the landing of McAuliffe 1 and 2) : the record "before" the table
  (`496D`), its +2 = [496F] = 0x200 (not 0xD) ; no pointer at +1 : nothing.
- **BRIEFING.000** : blocks 43 and 47 empty (series 10 mission 3, 11 mission 3 : no such missions) ; block 44 (series
  11 mission 0) : the talks of the two pilots (parts 6, 8) are their END line alone, its texts past the block.

## Big ships' orders, their guns, the dormant ships (2026-11-01)
- **`0x4334e`** (decision of a type 13 ; table at cs:0x1777, cs = 0x41d40, order + 1) : -1 `0x43323`, 5 `0x41f68`, 6
  `0x42a64`, 7 `0x42ad1`, 10 `0x41ea8` ; the others (0 to 4, 8, 9) by ship_class : 0xF, 0x10 (carriers) `0x43259`
  ; 0xE, 0x11 to 0x15 `0x432f1` ; else `0x43409` (CA4A = target, absent : the closest enemy within 15 000
  `0x45a56` ; stage 0x10 : maximum speed, target lost : `0x43e60`, still none : stage -1 ; else the guns
  `0x2f0ff` ; another stage : with CA4A, maximum speed, stage 0x10, the guns ; else cruise speed).
  Fighters (`0x4310f`, table at cs:0x1473) : -1 `0x45eaa`, 0 `0x427bb` (its test of team 0 is on the address
  BE94 : never taken), 1 `0x42b7e`, 2 `0x42df7`, 3 `0x42ee7`, 4 `0x425d0`, 5 `0x41f68`, 6 `0x42a64`, 7 `0x42ad1`, 9
  `0x43033`, 10 `0x41ea8`, others `0x41e94`.
- **`0x43259`** : an enemy aiming at it within 3 000 (`0x45cb9`) : maximum speed, it as target, its shots
  (`0x2ea1d`), its angles reached : one time in five yaw and roll `0x44de3(90)`, else away from it (`0x281c7`) ;
  else cruise speed and `0x431cb` (around the point of the wave C178 : beyond radius / 2 - 750, towards it or
  across it `0x282c9` ; `0x4522e(10)`). **`0x432f1`** : the guns ; fired : no target, half speed ; else cruise ;
  `0x431cb`.
- **Guns `0x2f0ff`** : enemies within 5 000 (`0x45dcf` : AE3C bytes, A9A2 distances) ; each weapon (count C472 +
  0x33 i read again each time) one time in three (`0x86b6(2)` = 0) : its starting point t (`0x284c7`), an enemy
  drawn (`0x86b6(n - 1)`), cos(pi - pj, pi - t) x 100 (`0x2ee9e` -> `0x27455` : both normalised, `0x273f4`,
  x 100 on 16 bits, `idiv` 256) : not a laser (0x1B) : > 50 and one time in 15 : `0x2f228` ; laser : the first
  enemy from it with >= 25 : `0x2efa6`. **`0x2efa6`** : object of class 0x30 (`0x2c918`) ; point = target + on each
  axis +- min(1 500, random(max(400, d / 4)) + |speed| x 16) (`0x2ef75`, `0x2ef57`) ; random(100) < 40 with BB8E =
  -1, or < 8 : laser bolt (`0x2eeee` : class 0x1B, life clamp(d / [55A5] - 5 - random(8), 5, 0x1B), speed [55A5]
  towards the point `0x2e8ec`), the shooter's delay 7 + rand() x 10 / 0x8000 ; else flak : `0x2e67f(s, [55A3])`.
- **Order 10 `0x41ea8`** (also order 5 of team 0 in `0x41f68`, whose leader fleeing : `0x44473`) : stage -1 : stage 0,
  its point = the first navigation point of kind 1 (`0x30190(1, -1)`) for team 0 in order 5, else `0x4624e` ; 0
  `0x41d40` (`0x462c6` ; own orders 5 ; the leader 662C beyond 16 000 : `0x286e6` ; type 13 cruise speed, else
  afterburner below the maximum ; towards CA6A ; the order's point within 5 000 : stage 8, state 5, stopped ;
  another within 1 500 : the point visited `0x227cf` unless of kind 1, `0x46164`) ; 8 : along the front of the
  leader of 955E (`0x45353`, `0x28318`) ; others `0x41e94`.
- **Order 7 `0x42ad1`** : stage 7 then the jump in `0x301d6` : the point of kind 0 of wave C178 visited (`0x227cf`,
  unless the point of C462 at its index is of kind 1), `0x22ab4` if chosen ; `0x312a4(i, 2 000, 5 000)` ; `0x30279`
  (flash, a type 0x39 object at its place, manoeuvre -1, BB8E = 6 ; no room : C8AE + i = class) ; setpoint the
  maximum speed (`0x2d20f`) ; order 10 (team 0) or 0.
- **Dormant ship (type 1) `0x434cf`** (`0x2b06b`) : `0x27ead(0, s)`, BFC2 + 1 ; beyond 1 000 with BFC2 > 1 000, or
  BFC2 > 200, 1 000 < distance < 4 000, cos > 80 : TYPE = BB8E. `0x42d29` (escort joining) : the enemy within
  10 000 three times nearer than the leader (or the leader dormant) : `0x4567e`, it as target.
- **Order 9 `0x43033`** (escort of the designated ship D3E6) : without it (`0x451dd`) order 0 ; mode 3 : an enemy
  aiming at it within 3 500 -> combat (`0x46337`) ; within 2 500 of the ship : `0x4573c(3)` ; else maximum speed if an
  enemy aims at the ship within 9 000, cruise speed otherwise, towards it once its angles are reached (`0x281ac`) ;
  mode 6 combat ; others mode 3. Met in series 7 mission 1 only, where the ship to escort (group 13) is absent : order 0.
- **`0x43323`** (big ship without order) : ship_class 0x15 only : yaw 4 (it turns on itself), its guns (`0x2f0ff`) ;
  series 12 mission 3.
- Not yet : fighters' orders 1, 7 (met in no mission of the 40 with the model, 2 seeds, NAV 250).

## The medal ceremony (2026-11-01)
- **`0x33511(k)`** (after the colonel's office, 3006 = the medal k : 0 Bronze Star, 1 Silver Star, 2 Gold Star, 3 Golden
  Sun, 4 Terran Medal of Valor ; the Golden Sun when C247 > 0 : nothing) : pieces 0x25 to 0x28 (`0x3f764`),
  `0x7eeb(0x25, 2, 1)`, BRIEFING.000 block 2 (lines at its +0, texts at +4), `0x542b`, `0x54aa`, BRIEFING.VGA block 8
  at `[1422]` and block 10 at `[988C]`, `[976E]` = k, C244 + k + 1, **`0x34b2e(5, lines, texts)`**, both images freed
  (`0x70c4`), `0x7f11`, `0x7550(0)`, `0x5490`, the pieces released ; the caller then 3006 = -1.
- **Scenes of mode 5** (preparation `0x34c77` : 165B = -1 ; subtitle like the office's, formats 16D8 / 16E3 / 16EE /
  16F9) : **16** `0x33681` the hangar's doors (81 images : [1422] 0x29, 0x2B at 0x5C - si, 0x2C at si + 0xE4, 0x2A
  and its mirror at 0x13F ; si = 0 to 0xA0 by 2), the wait, then the medal's piece `0x7eeb(p, 1, -1)` (table at
  cs:0x4ca : 0x27, 0x27, 0x28, 0x26, 0x28) ; **6** `0x337e4` the speaker's mouth (the line's phonetics, read like
  scene 2 : [1422] image v + 1 at (0x79, 8) over [988C] 0 and [1422] 0) ; **7** `0x33941` the uniform (`0x33af9` :
  [988C] 1, [1422] 0xB, the rank image + 0x21 at (0xFD, 0x26) and mirrored at (0x43, 0x26), the ribbons C249 + k,
  the medals C244 + k at x [140E + 2 k]) and the medal zoomed in (32 images from (x [140E + 2 k], 0x57), scale
  51 200 / n, n from 200) ; **8** `0x33a1d` the applause ([1422] 0x26 + si % 3, si from the dispatcher's 8, until
  the timer ends) then the wait. Close-ups 20 and 29 as elsewhere ([9770] 5 : background [988C] image [165D]).
- **`$A`** in the texts : the medal's name ([1418 + 2 [976E]]).
- **The accessory of a close-up** (the colonel's saluting arm) : [9890] image **min**(165B, 1) (`0x70a0` is mini) :
  the colonel (165B = 0) image 0, the dress uniform's blue sleeve (the model and the 68030 had max : the brown one ;
  165B was never 0 before).

## The cinematics between two systems (2026-11-01)
- **`0x4847b(c, v)`** (after the medal, 3008 = c the cinematic of the series' end, 300A = v : 0 the threshold of the
  points reached ; the series' record +5) : piece 0x21 + v, `0x542b`, `0x54aa`, **`0x47a60`** (MIDGAME.V0c, file
  [3978 + 2 c] = 63 + c : [9E4C] block 0 the backgrounds' images, [9E58] block 1 + v the objects, [9E50] block 3 + v
  the objects' images, [9E54] block 5 + v the lines (+0) and texts (+4) : [9E48], [9E62] ; [9E5C] = [9E58] + 2),
  the screen filled ([A82A]'s descriptor), "Meanwhile..." (TITLE.VGA block 1 at [9D60], `0x3e665` at 3995) faded
  in (`0xf1e8`), 100 ticks, A83C filled, **`0x34b2e(6, lines, texts)`**, `0xc2ee(0x1e)`, faded out (`0xee9b`),
  `0xcc00`, `0x7550(0)`, `0x5490`, the blocks freed (`0x47b11`), `0x7f11`. 3006 / 3008 are reset at each loop of
  `0x40514` : played once, after the series' last mission. 0x40 / 0x41 (series 12, 13 : the ends of the campaign) :
  `0x3d7fc` / `0x3de42` then `0x3e189` (not done : NONMOD 203).
- **Scenes 50 to 59** (preparation `0x34c38` : 165B = -1) : **`0x48243`** (k = scene - 50) : [9E60] = -1, [3988] = 0,
  the subtitle (format 398A) ; the N objects of scene k (block 1 + v : N, then 0x36 bytes per object and scene) :
  +14 their images ([9E4C] for a kind 0, else [9E50]), +4 = +8 their script (the block + word +2) ; then per step
  : [B0] - 1, every object `0x47c2e`, shown ; [9E60] counted down (0 : the end) ; [B0] set again (B2, + 1 if 2E14) ;
  an object done : the end, then the line's wait if [9E60] = -1.
- **`0x47c2e`** (an object's step ; its fields : +0 kind 0 background (images every 320 pixels) / 1 / 2 not drawn,
  +4 / +8 / +C script start / current / last drawing, +10 the target bits, +12 the steps to wait, +18 x, +1A y,
  +1C angle, +1E scale, +20 flags, +22 to +2A the last additions, +2C to +34 the targets) : from +C while +12 waits,
  else from +8 ; opcodes : **R** a b (the place of object b of scene a), **D** the images up to 0xFF (SUPERTM
  `[7A8A]` at x + si ; +C = here ; the end of the step), **E** the same, the scene's end, again next time, **X** 5
  words, **L** / **A** c v (set / add : T the steps to wait, X, Y, R the angle 0 to 359, S the scale 0x40 to 0x1FFF,
  F ; A keeps the addition), **Q** c v (a target : X, Y, S, R, F), **P** the step's end, **W** v ([9E60] = v, [3988]
  = 1), **B** v a label, **J** v (the step's end, to the label : `0x47b52`, whose sizes of the opcodes : A L Q 3, B G
  J R W 2, E P S 1, X 10, D up to 0xFF), **G** v (to the label) ; then +12 counts down, or +12 = T, +8 = here, the
  targets tested (`0x47bfa` : beyond the target in the direction of the last addition, or on it).

## The end of the campaign (2026-11-01)
- **`0x4077a`, the next series -1** (series 12 and 13 : the records' +6 / +8 -1) : the medal (3006) ; by 3008 (+5) :
  0x40 `0x3d7fc` the victory then `0x3e189(1)`, 0x41 `0x3de42` the defeat then `0x3e189(0)`, -1 `0x3e189(0)`, else
  `0x4847b` then `0x3e189(300A = 0)` ; 300C = 0 ; `0x40514` returns 0 : the menu. The office and the funeral : not
  at the end. 3006 / 3008 not reset there.
- **`0x3d7fc`** : piece 0x21, `0x3f51e(0)`, AC = 2, 2E06 = 0, `0x30e9f(0x12)`, TITLE.VGA blocks 3 (the planet) and 2
  (the Tiger's Claw, the fighters) ; `0x3d760` (a ship : the first free object, type 3, the axes of 0x3F reset and
  turned by -4 in yaw, at 30 000 x 256 along its front ; BB02, BEB2 = class, B8F6 = 0x50, its image C754) ; 3BCC =
  1, camera script 6714 ; 250 steps : texts 2B42 / 2B44 / 2B46 at 0, 100, 180 (format 2CA3) ; on a rendered step :
  from 90 the planet's B8F6 + 1 ; while C42A < z (z from -1500, + 15 each step) : 16 pairs of fighters (locals of
  0x16 bytes : x, y, z ; projected x / z, y / z, scale 0x10000 / z, gone below 16 ; then z + 100, y + 4000 ; [7A8A]
  image 1 of block 2), before 170 every 8 images a pair (the first two free : random(3) = 0 to 3 a pattern of
  2B4E, 6 bytes : the 4th reads the words after the table ; x = z (zq dx >> 8), y = z (zq dy >> 8) + y0, the second
  dx - 4 ; zq : the Claw's scale of the previous image), the Tiger's Claw (image 0, scale zq = 0x40000 / z, y +
  y0 / z ; y0 from -70 000, + 200) ; `0x53bb`, `0x5415`. Its counter of pairs and zq start from its stack (never
  set). Then TITLE.VGA block 5 on the screen (image 0, then 1 to 17 and 12 to 17 again, 40 x 8 ticks), faded out ;
  3BCE = AC = 0, 2E06 = 1.
- **`0x3de42`** : piece 0x22, `0x3f51e(C256)`, `0x30e9f(0x13)`, block 2, [62FA] = OBJECTS.VGA block 14 if absent,
  camera 67D4, text 2B48 ; 260 steps : while C42A < z (from -1000) and before 198 the Tiger's Claw ; y0 + 400 ; z + v
  (15, + 10 a step after 170) ; at 150 text 2B4A, 190 an explosion (0x39) at the camera + its front x 0x271000
  (C6D2 x 4), 198 the view filled with 2E17 and B4 = 1, 210 text 2B4C.
- **`0x3e189(f)`** : `0xea79`, piece 0x17, `0x542b`, **`0x33479`** (the dress uniform : [1422] BRIEFING.VGA block 8,
  [988C] = 0, `0x33af9`, the text [1426] "$R $N, aka $C. $S system, dateline $D." in colour 2E17, a key `0x79fe`),
  A83C and the scene filled, `0x3ade0`, TITLE.VGA blocks 17 (fireworks) and 1 ; "The End" (2B66, `0x3e665` y 0x3A)
  faded in ; 320 images : with fireworks a spark born when random(100) < 40 or beyond 280 ; `0x3ae00` ; before 160
  "The End", beyond 190 the music fading (`0xc2ee`) and "For Now..." (2B68).

## The saved games (2026-11-02)
- **SAVEGAME.WLD** (GAMEDAT) : 8 slots of 0x33C bytes (0x19E0 ; another size, missing : `0x37d38` makes it again,
  `0x37cc8` : "game n", +0x11 = 0, the rest the stack's). A slot : +0 the name (0x11 bytes, a 0 inside ; after it the
  stack's bytes), +0x11 used, +0x12 the pilots' records (9912, 0x156), +0x168 the player's record and the campaign
  (C240, 0x44 : C255 the mission, C256 the series, C260 the wingmen alive, C280 the points, C282 the campaign, 0 Vega),
  +0x1AC the navigation points (D256, 0x190) ; the DGROUP's bytes as they are (the PC's order). Read slot by slot
  (`0x381e3` : opened, sought, read ; used : the read OK and +0x11 not 0), written slot by slot (`0x37efd`).
- **The barracks' 16 zones of the slots** (the 8 bunks, zones 2 i and 2 i + 1) : texts (`0x38385`, `0x38344`) : used,
  "Awaken %Fs." (`0x37e40`, in the far heap) and [1E08], empty [1E04] twice ("Save this campaign  ").
  **`0x38943(scene, background, state, zone)`** (the mouse hidden) : slot zone / 2 empty -> saved (`0x380b9`) ; used,
  even zone -> loaded (`0x38856` then `0x38263`), odd -> replaced (`0x388c2` then `0x380b9`) ; then the texts again and
  the scene (`0x38429`), the mouse shown.
- **Boxes** (overlay `0x379c0`) : `0x37b40(font, text)` : a window over 1E5C (24, 40, 296, 60) in 2E16 opened and closed
  at once (no pixel left : for the widths in the font), then x 0x9F - w / 2 to 0xA1 + w / 2 (w : `0xd20d`), y 40 to 60,
  colours 2E17 / 2E18, frame 2E1A, the text centred at y0 + 6 (`0x37ab9` : "%P") ; the barracks' boxes : font 0.
  `0x37c59` closes it (the screen given back). `0x616e` (errors) : the box, `0x6137` (20 ticks, a key), closed.
- **`0x380b9(slot)`** : without a game (300C = 0) `0x38061` ("Load a game first." : the events flushed, `0x79fe`, closed) ;
  the name : the slot's text ([1E04] : empty ; after its first space, cut at its '.') ; **`0x37f6c(0x28, 0x18,
  "Game Name: ", name, 16, 1)`** : the 1E5C window again for the widths, then x1 = x0 + (w(prompt) + n w("M")) x 16 /
  15, y1 = y0 + 0x14 ; the prompt at (x0 + 3, y0 + 6) left aligned, **`0x40e8a(name, 16, 1)`** (upper case) ; Enter :
  the slot built (the name, +0x11 = 1, the three parts) and written ; failed : "Error: Game %s not saved.".
- **`0x38856`** : "Awaken %s? (Y/N)" (the slot not read : "Error: data may be bad." first), `0xa0:2` a key, 'Y' ->
  **`0x38263`** : "Loading Game...", the slot read (failed : "Error: Game %d not loaded.") ; the parts copied back,
  9D90 = 9D92 = C282, the tables of the series (file [1E66 + 2 C282] blocks 0 and 1 at [9A68], [9A88]), `0x367a0`
  (98CA : the records' pointers, C240 = 9A42, 9558 = C274, 9556 = C278), 300C = 1, `0xee36(60)`, closed.
  **`0x388c2`** : without a game `0x38061` ; "Replace %s? (Y/N)" (the slot not read : "FAULTY DATA").
- **Title menu** : `0x37c7e` (a used slot -> "Continue Campaign" ; its C282 > 0 : 9A8A = 1, the Secret Missions
  installed) ; Continue : 3004 = 1, `0x40514` : the barracks (a game to load).
- Checked : `check_save.py` (the bench saves, loads, replaces, escapes, without a game ; the screens at each wait, the
  scene at the end, the slots written, the DGROUP after a load) : the model identical.

## "View your medals" (2026-11-02)
- The barracks' zone 19 (`0x38be4`) : without a game (300C = 0) `0x38061` ("Load a game first.") ; else
  `0x3601a(C256, C255)` (the mission's data : the subtitle's system and date), `0xe86e` (the keys flushed) ; if more
  than [84C0] ticks of [84B4] since the last time ([bp-0xa], 0 at the start ; signed) : the mouse hidden, 98B8 filled
  with 2E16, 9EE0 = 0x7F (the scene cut), 9EA8 = 0x18, 9EAC = 0x97 (the screen's lines 24 to 151), **`0x33479`** (the
  dress uniform with the medals and ribbons, its subtitle, a key `0x79fe` : the same as at the end of the campaign),
  the time kept, 98B8 filled again, 9EA8 = 0, 9EAC = 9EE0 = 0xC7, the scene (`0x38429`), the mouse shown, a step
  (`0x389f0`). On the PC's screen : black at the top, the uniform in lines 24 to 151, the subtitle under it.
- Checked : `check_medals.py` (the model on the original's memory : the scene and the subtitle identical).

## The last keys of the flight (2026-11-02)
- Common part of `0x6347` (`0x67a6`, key [6609] : 1-0x1C table cs:0x1CC4, cs base 0x3BE0 ; above : comparisons) :
  - **- / =, keypad - / +** (0xC, 0xD, 0x4A, 0x4E) : without Ctrl the set point (`0x2fe2e`) ; with Ctrl **`0x630f(d)`** :
    B2 = min(max(B2 + d, 1), 5) (`0x70b2` max, `0x70a0` min ; one frame in B2 : `0x6b06`), `0x61db(0, "%d FRAMES
    SKIPPED.", B2 - 1)`.
  - **L** (0x26, new press, `0x6993`) : 6641 (the manual locking) toggled, sound 0x5de (0, 0x7F, 0x40, 1, 1), the right
    screen in mode 3 (`0x22029(1)`) : `0x221a9(1)`.
  - **Ctrl V** (0x2F, `0x6937` -> **`0x62cf`**) : `0x61db(9999, "WING COMMANDER VER. %s", [A8] : "F3.1")` : 9999 : the box
    of the pause (`0x37b40(1, text)`), `0x6137` (a key), closed.
  - **G** (0x22) `0x24c6d(0, 1)`, **D** (0x20) `0x24c6d(0, 2)`.
- **F12** (campaign, no new press needed, `0x4843d`) : the keyboard's driver (segment 0xB0, +0x11 = 1, +0xE = 1), DOS's
  keys (`0x1cc6` : int 21h 07) until the extended key F9 (0, 0x43), +0x11 = 0 : the game frozen until F9.

## The damage report (D), the next gun (G), the next target (T) (2026-11-02)
- **`0x24c6d(i, mode)`, the same mode again** (table cs:0x37A3) : 1 : G (key 0x22) **`0x24f77`**, else `0x24fad(-1)` ; 2 :
  `8DF2` = 0 (the next system at once) ; 3 : **`0x24022`** ; 4 : `0x25f58` ; 5 : `0x32e7f`. The screens (`0x24a1f`) : the
  left screen in mode 2 : new `0x25100`, else `0x2523f`.
- **`0x25100`** (damage report) : 8DF4 = 0 ; 8DF7 = the systems with `D24C + k` >= 1 (k 0-8 : Ion drive, Power plant,
  Shield gen'r, Computer sys, InterCom unit, Target track, Accel absorbers, Ejector system, Repair systems : names
  [94E + 2 k] ; levels [969 + 2 l] : Ok, Light, Moderate, Heavy, Destroyed) ; `0x2211a(0)`, "DAMAGE REPORT" (0x9EC)
  centred at (9F3A, 9F3C), line y0 + 6 colour 2E1C ; none : "NO INTERNAL\n\nDAMAGE" (0x9FA) at y0 + 0x14 ; else the
  silhouette (image 0 of [A864] at 8DE6 / 8DE8 = x0, y0 + [64CE + 4 BFF4]), 8DF2 = 8DEA = 1, "%d Unit%c Damaged" (0xA0E ;
  's', or ' ' for 1) by `0x2232d(text, 2E1C, -1)`.
- **`0x2523f`** (each image) : the count again ; changed : `0x221a9(0)` (redrawn) ; 0 : nothing ; 8DF2 - 1 > 0 : nothing ;
  8DEA = 1 : 8DF2 = 0x19, the next k after 8DF0 with a level >= 1 (looping) ; "%s\nDamage: %s" (0xA42) in 8DA0 centred
  at (x0 + 1, y0 + 7) ; 8DF6 = [960 + k] (image of its part), 8DEC / 8DEE = 8DE6 / 8DE8 + [92A + 4 k] ; TM 7 (the screen
  under it into [926]), a line from (x0 + 0x24, y0 + 0x16) to it colour 0xA9, the part drawn ; 8DEA = 0 : TM 8 (given
  back), the text again in 2E16 (9F0C), the line in 2E16, 8DF2 = 2 ; 8DEA alternates.
- **`0x24f77`** : 6630 = `0x24f0c(0, 0x24e80(0, 6630))` ; the left screen in mode 1 : `0x221a9(0)`. `0x24e80(s, cur)` : among
  the slots of s whose ship_class +2 = 8 (guns) : the first type ; cur found : the next different type ; else, cur
  found and not the first : 0x80 (all) ; else the first. `0x24f0c(s, t)` : those of type t (0x80 : all) +5 = 0, the
  others 1 ; -> t, or -1 if none.
- **`0x24022`** : the candidates (`0x23f78` : D240, 6649 ; an enemy among them) ; none : C284 = -1 ; else the index of
  C284 in D240 (n if absent), then (k + 1) % n, C284 = D240[k], again while an enemy is there and that one is of the
  player's team (BE94) ; C284 changed : 6638 = -1.

## SM2.EXE (Secret Missions 2 : Crusade)

Standalone executable, separate from WC.EXE (unlike SM1 which is a mode of WC.EXE
selected by `C282 = 1`). SM2.EXE runs the SM2 campaign only — no Vega, no SM1, no
campaign selector (`C282` not referenced in code).

### MZ / VROOMM structure
- 305 024 bytes, MZ header 288 paragraphs (4608 bytes, same as WC)
- 40 VROOMM overlays (same count as WC)
- DGROUP = **0x11E8** relative to the image (vs **0x1231** for WC), 73 paragraphs
  (1168 bytes) less code
- SS from MZ header = **0x1F7A** (vs 0x1F94 for WC)
- Overlay #0 (startup/config) much smaller in SM2 (6→1 entries, -683 bytes) :
  SM2 doesn't need the `z` SM-detection in `WINGCMDR.CFG`

### Copy protection
SM2.EXE still has copy protection (GOG patched WC.EXE but not SM2.EXE). The
code-wheel prompt "Enter 5:" at DGROUP:0x3BD1. Bypass via command-line debug
arguments : `SM2 Origin l` (capital O, lowercase l). GOG relies on the `a904`
code in `CRUSADE.CFG` for the retail bypass (not operational in the bench).

### Bench (Unicorn)
Works with `DGROUP = 0x11E8` and `WC_ARGS="SM2 Origin l"`. SM2 boots, loads
`CRUSADE.CFG`, then proceeds to flight directly (the `l` flag loads mission 1).

### Configuration and save files
| WC.EXE | SM2.EXE | purpose |
|---|---|---|
| `WINGCMDR.CFG` | `CRUSADE.CFG` | config (video, audio, copy-protection bypass) |
| `SAVEGAME.WLD` | `CRUSADE.WLD` | save game state (6624 bytes each) |
| `COMMUNIC.DAT` | `COMMSM2.DAT` | communication texts (12320 bytes each, raw data not Origin containers) |

### File name table (DGROUP:0x48D0+)
SM2 embeds all three campaign variants (.000/.001/.002) in its file name table,
but only uses the .002 files at runtime :

    wingldr.tim  fonts.fnt    scramble.vga pilotanm.vga objects.vga
    briefing.vga recroom.vga  talking.vga  talking1.vga music.mid
    cockpit.vga  title.vga    title1.vga   briefing.000 briefing.001
    briefing.002 wingmen.vga  wingmen1.vga planets.vga  planets1.vga
    commsm2.dat  arrow.vga    module.000   module.001   module.002
    strax.vga    strax.mus    tm.drv       camp.000     camp.001
    camp.002     intro1.dat   crusade.wld  pcship.v00   shiptype.v00
    midgame.v00

(Faces of Doomsday and Jazz : close-ups `0x354b9` : speaker 0xB, 0xC : talking1.vga block 0, 1 ; the bar `0x36950`, `0x36a4b` :
pilot 0xB, 0xC : block 2, 3 ; radio `0x2547e` : speaker 5, 2 : wingmen1.vga block 0, 1.)
(Planet images : `0x3ed61`, image i < 12 : planets.vga block i + 1, else planets1.vga block i - 12.)
SM2 also loads `title1.vga`, `wingmen1.vga`, `planets1.vga` — alternate image
variants not present in WC's Vega flow.

### Menu and bar differences
- **Title menu** : no campaign selector (SM2 is always campaign 2)
- **Bar** : 4 NPC "Talk to %s" entries (vs 2 in WC Vega)
- **Barracks** : adds **"Check poster out"** option (DGROUP:0x1F7A), otherwise same
  (Save campaign, Mission Hangar, Return to Bar, Exit to DOS, View medals)

### Campaign data (identical structure to WC)

| file | Vega (000) | SM1 (001) | SM2 (002) |
|---|---|---|---|
| CAMP | 3 blocks ; 13 series (47 missions) | 3 blocks ; 8 series (28 missions) | 3 blocks ; 9 series (34 missions) |
| MODULE | 6 blocks (1536+78848+65536+86016+2560+640 bytes each) | identical sizes | identical sizes |
| BRIEFING | 56 blocks | 36 blocks | 40 blocks |
| MIDGAME | V00-V03 (4 systems) | V04-V05 (2 systems) | V06-V08 (3 systems) |

Missions per series :
- **Vega** : 0, 5, 5, 4, 6, 4, 7, 7, 2, 3, 2, 1, 1 (series 0 = TrainSim)
- **SM1** : 1, 4, 2, 0, 5, 3, 7, 6
- **SM2** : 3, 7, 0, 2, 5, 1, 4, 6, 6

### Ship files

| range | type | count | used by |
|---|---|---|---|
| PCSHIP.V00-V04 | cockpit shapes | 5 | Vega (4 ship classes + Scimitar) |
| PCSHIP.V05 | cockpit shape | 1 | SM (182 KB — new ship class ?) |
| SHIPTYPE.V00-V03 | ship types | 4 | Vega |
| SHIPTYPE.V09-V14 | ship types | 6 | SM (new enemy/ally types) |
| SHIPTYPE.V29 | ship type | 1 | shared (12 KB — index/table ?) |
| SHIP.V04-V08 | 3D models | 5 | Vega |
| SHIP.V15-V21 | 3D models | 7 | SM |

SM2 bench run loaded : `shiptype.v29`, `shiptype.v00`, `pcship.v00`, `ship.v08`,
`ship.v07` — showing that SM2 reuses Vega ship types alongside its own.

### MIDGAME mapping (cinematics between star systems)
Each series entry in CAMP block 1 (0x5A bytes) encodes the star system at byte
offset 4 (low byte = system index, 0xFF = no transition ; high byte = variant).
7 blocks per file : blocks 0-4 = images/animation, blocks 5-6 = briefing text
(2 variants per system).

| MIDGAME file | system | campaign | series using it |
|---|---|---|---|
| V00 | Enyo | Vega | 1, 2 |
| V01 | McAuliffe | Vega | 3, 4, 5 |
| V02 | Gimle | Vega | 6, 7 |
| V03 | Dakota | Vega | 8, 9, 10 |
| V04 | system 4 | SM1 | SM1 s0 |
| V05 | system 5 | SM1 | SM1 s6, s7 |
| V06 | system 6 | SM2 | SM2 s0 |
| V07 | system 7 | SM2 | SM2 s5 |
| V08 | system 8 | SM2 | SM2 s7, s8 |

### TRANS2.EXE (transfer utility)
71 200 bytes, VROOMM with DGROUP 0x0DEB. Reads `SAVEGAME.WLD` (WC/SM1 pilot data)
and writes `CRUSADE.WLD` (SM2 pilot data) — transfers the pilot's rank, medals and
scores from the Vega/SM1 campaign to SM2. `TRANSFER.EXE` does the same for SM1
(reads `SAVEGAME.WLD` → writes back with SM1 campaign state).

For the Falcon port : transfer utilities are not needed. The Falcon game handles
all three campaigns in a single executable and a single save file.

### Implications for the Falcon port
1. **No separate SM2 executable** : the Falcon WC handles all campaigns via the
   `C282` campaign index (0=Vega, 1=SM1, 2=SM2) and the `p` parameter to
   `new_campaign(p)`.
2. **Title menu** : add campaign selection (currently hardcodes Vega). Show
   "Start Vega Campaign" / "Start Secret Missions" / "Start Crusade" or similar.
3. **Converter** (`convert.i` + `make_mission.py`) : extend to process
   CAMP/MODULE/BRIEFING .001 and .002 alongside .000, plus COMMSM2.DAT.
4. **File references** : the Falcon game must select the right data files based
   on `C282` (communication texts, save game, cinematics, briefing blocks).
5. **Ships** : add PCSHIP.V05 (new cockpit) and SHIPTYPE.V09-V14, SHIP.V15-V21
   to the converter pipeline. PCSHIP.V05 = cockpit 5, the captured Dralthi (class 10,
   `0x3ef53`) ; its ship records at DGROUP `0x4CAC` (WC.EXE : `0x49DC`) differ for classes
   3, 8, 10, 13, 14, 19, 21 (14 : the Hhriss, a fighter, where WC.EXE has "Spikeri") ; its points of
   departure 33-39 new, 56-62 = WC.EXE's 33-39 ; the disguise flag `[0F27]` (docs/decisions.md 2026-12-17, 2026-12-18).
6. **Save games** : one unified save file supporting all three campaigns
   (currently refuses SM saves with an error message).
7. **Bar** : SM2 has 4 NPCs (vs 2 for Vega). SM1 may have a different count too.
