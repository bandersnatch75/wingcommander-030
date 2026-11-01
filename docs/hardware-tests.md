# Tests on real hardware

The port is developed and checked under Hatari (Falcon 16 MHz, EmuTOS 1.4). This list
gathers what Hatari cannot guarantee, to check on real machines. It grows along the
work : **each feature that depends on the hardware adds its tests here** (video, sound,
cache, timings, controls, accelerator, TOS 4.04).

Result : `OK`, `KO` (with a description, a photo or a video of the screen), `-` (not done).
Note for each session : machine, memory, TOS, monitor, accelerator card, disk.

(Template of the atari-port-kit : the generic tests of the base are already there ; add those of the game.)

## Test kit

Prepared by `scripts/kit-test.sh` in `kit-test/` (to copy into a single folder of the disk) :

| File | Contents |
|---|---|
| `WINGCOM.PRG` | the game as distributed |
| `BANCMEM.PRG` | tool : measures of the memory and of the display (section M) ; results in `MESURES.TXT` |
| `RASTEST.PRG` | tool : raster effects of the Videl (section R) |
| `*.DAT` | the data (in the same folder) |
| `README.TXT`, `TESTS.TXT`, `VERSION.TXT` | readme, this list, md5 and version |

## A. Launch and system

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| A1 | Launch under TOS 4.04 (real TOS, not EmuTOS) | from the desktop | start without bombs | - |
| A2 | Return to the desktop | Esc at each screen | desktop intact : resolution, colours, mouse, sound off | - |
| A3 | Memory detection | 14 MB, then 4 MB | version chosen as planned | - |
| A4 | Reading the .DAT files on a real disk | IDE / CF / SCSI ; time the loadings | no error ; durations noted (Hatari : almost instant) | - |
| A5 | Launch from a subfolder | kit in `C:\WINGCOM\` | the .DAT files are found | - |
| A6 | With accessories / AUTO (NVDI...) | usual configuration | no conflict (IKBD and VBL hooked) | - |
| A7 | Installation from a GOG copy (release archive : `WINGCOM.PRG`, then `WC.EXE` and `GAMEDAT\` next to it, no `WCDATA`) | run `WINGCOM.PRG` ; time "Checking your copy" and each file ; then a byte changed in a copy of `GAMEDAT\GAME.PAL` (or the file removed), `WCDATA` deleted, run again | check then conversion without error, `WCDATA\` written (4 files), the introduction ; next start without conversion ; the altered file named on the screen, back to the desktop cleanly. Durations noted (Hatari : check ~4 s, whole ~15 s) | **real Falcon 2026-10-31 (kit 11:59) : OK** |

## B. Video, RGB / TV (PAL 50 Hz)

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| B1 | 320x200 screen, 256 colours | game | stable image, black borders outside the window, no tearing | - |
| B2 | Colours | compare with the Hatari captures | same hues | - |
| B3 | Television | if possible | whole image visible (overscan) | - |
| B4 | Frequency at 50 Hz, desktop in NTSC | original TOS 4.04 (CT60 disabled), desktop in NTSC (60 Hz) ; run the game, read the frequency in the monitor's menu ; time a sequence (music) | 50 Hz in the menu ; same duration as in PAL and under Hatari (`set_pal_mode` : VsetMode after VsetScreen ; otherwise `measure_vbl` sets `vbl_60`). On beast-falcon, without the fix : 60 Hz, game and music 20 % too fast | - |

## C. Video, VGA (60 Hz)

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| C1 | 320x240 screen (doubled lines) | game | centred image, clean black bands | - |
| C2 | Speed of the game and of the music | time a sequence in VGA and in RGB | same durations (`clock50`) | - |
| C3 | Smoothness | scrolling | slight judder expected (50 ticks over 60 frames) | - |

## D. Performance

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| D1 | Reference frame rate | variant with a measure bar (if planned) at the busiest places | as under Hatari, or note the gap (bus stealing of the Videl) | - |

## E. Sound

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| E1 | Music and sound effects | each level | like the original ; no crackles | - |
| E2 | Sound after the return to the desktop | Esc | silence ; DSP and matrix given back to the system | - |
| E3 | Roland MT-32 (or CM-32L / CM-64) on the MIDI OUT port (`VOL.PRG`) | power on the MT-32, launch | the screen of the machine, "PREPARING THE ROLAND MT-32", 1 to 76 in ~6 s (40 ms after each message ; the original waited 240 ms) ; the MT-32's display shows "Origin Sound System!" ; then the introduction's music, in time with the conductor, the custom sounds right (sound effects in flight) ; if the timbres sound wrong : a longer wait (SND_WAIT, sound.i) | 2026-10-29, CT60 : introduction perfect (music in time), flight sounds right ; **arrival at the bar : hang** (mouse cursor frozen, Esc without effect); 030 : the same (sound as good as on the CT60) : after the bar music starts, the cursor works 2-3 s (interaction text), then mouse and keyboard dead, the animations go on. Cause (probable) : `ikbd_irq` left with a request of the other ACIA pending (shared GPIP4 line, falling edge only : no interrupt any more). Fixed : loop while either ACIA asks (16 rounds at most), to check again (kit 23:41) ; **2026-10-30 (kit 21:50, bare 030, MT-32) : the bar fixed** : cursor alive for a minute of music, to the barracks and back ; **then the game quit to the desktop shortly after** : at the bar, a few seconds after coming back from the barracks, no click ; no bombs : **the keyclick of a key heard**, then the desktop (a phantom key press : supports the hypothesis below). Again a 2nd time, with the exit message "branch not modelled 0, turns : 95" : the generic message of a -1 (Esc or `.err` of `scene_play`), nm_code 0 = no NONMOD : the two causes not told apart (to do : a message of its own for Esc). 3rd try : back from the barracks **without moving the mouse : no quit** ; the mouse moved then : the same quit and message : **the mouse moving at the bar with the MT-32's music causes it** (hypothesis of the lost byte strengthened). `bar_play` -> -1 (Esc or a branch not done) -> `.quit`. Hypothesis : the MT-32's sequencer (Timer A, `mu_timer`, higher MFP priority than the ACIA, software EOI) holds the keyboard ACIA longer than a byte (1.28 ms) while the mouse moves : overrun, a byte of a mouse packet lost, the packets read out of step, a byte $01 taken as the key Esc. To check : the same without the MT-32 ; fix : let the ACIA in during `mu_timer` (its ISR bit cleared and the IPL lowered at its start), and resynchronise the packets on an overrun (ACIA status bit 5) |
| E3b | Without an MT-32 | Esc on the screen of the machine | the start skipped at once, the game goes on | OK (2026-10-29, no MT-32) ; **2026-10-30 (kit 21:50, MT-32 plugged in) : KO** : Esc on the screen of the machine taken only late, never before the first messages are sent ; the MT-32 then plays all the time, with timbres half loaded. **Owner : Esc must stop the sound player** (no MT-32 music or sound effects for the session), and be taken at once |
| E3c | The mouse with the MT-32's music (`VOL.PRG`, bare 030, MT-32) | at the bar, after the barracks, move the mouse a lot for a minute ; then in flight | no quit to the desktop ; if it quits : the message says "Quit (Esc)" (a phantom Esc) or "Branch not modelled n" | 2026-10-31 : fixed (Timer A lets the keyboard ACIA in, IKBD packets resynchronised after an overrun, SND_LOCK without IPL 7) : to check |
| E4 | MIDI bytes not lost (the ACIA's interrupt) | a whole introduction, keys pressed meanwhile | no hanging note, no wrong instrument ; the keyboard still answers | - |
| E5 | The MIDI port at the exit | Esc in the menu | all notes off ; the desktop's MIDI as before (a MIDI program launched afterwards works) | - |

## F. Controls

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| F1 | Joystick (port 1, IKBD) | directions, diagonals, fire | immediate response | - |
| F2 | Jaguar/STE joypad (port A) | buttons, directions | **not simulated under Hatari** | **KO (2026-10-31, kit 10:38)** : button A (fire) without effect. Cause : the kit's `ikbd.i` without beast-falcon's fix (row 0 : `JPAD_BUTTONS` read after the directions, A never seen on a real Falcon). Fixed 2026-10-31 (buttons read first, kit template too) : to check ; **real Falcon 2026-10-31 (kit 11:59) : OK** |
| F3 | Keyboard | keys of the game, Esc | as in Hatari | - |
| F4 | Mouse in the flight (`VOL.PRG`) | move the mouse : the yellow cursor follows, the white point of the stick (frame at the bottom left) moves away ; left button : fire (yellow points) ; right button held : roll (red bar) ; double click : afterburner | relative mouse active despite the joystick mode (`enable_mouse` : IKBD command `$08` after `$14`) ; **not simulated under Hatari without a window** | - |
| F5 | Keyboard in the flight (`VOL.PRG`) | 1 to 4 in the first 2 seconds (opponent), then arrows, numeric keypad (7 8 9 4 5 6 1 2 3 0 .), Del / Ins, + / -, Tab, Space, Return, Shift held, Esc | stick (frame at the bottom left) as in `VOLA.PRG` ; Return : decoy ; Esc : end message | - |

## G. Accelerator card (CT60 / CT63, 68060)

Points of the base (falcon.i, ikbd.i), already handled :
- `flush_caches` : `cpusha bc` + branch cache (CABC) on 68060, CACR on 68030 ;
  to call after any code modification (patches of an original sound player...).
- `show_screen` : `cpusha dc` before each screen change (ST-RAM in copyback).
- `read_pad` : wait by reads on the bus (no `nop`, too short on 68060).
- Instructions missing from the 68060 to avoid : 64-bit `mulu.l`/`divu.l`, `movep`, `cas2`, `chk2`...
- Hatari : correct execution as a 68060, speed NOT representative.

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| G1 | Launch, CT60 active | game | like A1 | OK (2026-10-29, `VOL.PRG`, kit 23:16) |
| G2 | Sound with the CT60 | E1 | right music | - |
| G3 | Image with the CT60 | game | no garbage (caches) | OK (2026-10-29, `VOL.PRG`, kit 23:16) |
| G4 | Speed of the game | time it like C2 | same duration (logic at 50 Hz) | - |
| G5 | Joypad with the CT60 | F2 | as without the card | - |

## M. Measures of the memory and of the display (`BANCMEM.PRG`)

Run, wait ~10 s, read, a key ; keep `MESURES.TXT`. Hatari reference (bare Falcon) :
ST-RAM ~7300 KB/s, window 288x200 ST->ST 14.4 ms, chunky->planes ~110 ms.

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| M1 | Bare Falcon, RGB | `BANCMEM.PRG` | results + `MESURES.TXT` | - |
| M2 | Falcon + CT60 | the same | copies to the ST-RAM, 8 / 16 bits | - |

## P. Prototype of the flight engine (`docs/prototype.md`)

Personal kit (the PROTO*.PRG contain data of the owner's GOG copy). Each
measure shows its results at the end (ms per frame) then waits for a key : note the figures.

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| P1 | `PROTO8B.PRG` (8 bits + planes) | RGB/TV, let it run (~1 min) | figures noted ; Hatari : full rendering 80.5 ms (average), 83.4 ms (worst step) | - |
| P2 | `PROTO16B.PRG` (direct 16-bit true colour) | the same | Hatari : 21.2 / 25.4 ms ; **the gap with the real machine measures the bus stealing of the Videl in true colour** | - |
| P3 | `PROT816B.PRG` (chunky + 16-bit conversion) | the same | Hatari : 28.6 / 31.6 ms | - |
| P4 | `PROTO16.PRG` (interactive) | watch 20 s, Esc | stable image, without tearing or bands ; smooth ships ; clean return to the desktop | - |
| P5 | P1 to P3 on a VGA monitor | the same | figures noted (VGA 60 Hz : the Videl reads faster) | - |
| P6 | `PROT16RB.PRG` (16 bits, reduced turned ships) | RGB/TV, let it run (~1 min) | figures noted ; Hatari : ships 22.6 ms, full rendering 36.1 ms (average), 38.0 ms at step WORST_R ; to compare with P2 (cost of the rotation on the real machine) | - |
| P7 | `PROT16SB.PRG` (P6 + dirty rectangles ; all the ships turned, enlarged ones included) | the same | Hatari : full rendering 41.0 ms (average), 48.9 ms (worst step) | - |

## V. Flight with the real cockpit (`VOL.PRG`, `VOLB.PRG`, `docs/prototype.md` R3)

Folder `WING\WC\` of the shared kit `~/Projets/kit-test` (`~/Projets/kit-test.sh`, with `LISEZMOI.TXT`) ; personal kit (images.bin : data of the owner's GOG copy, in the PRGs).

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| V1 | `VOLB.PRG` (measure) | RGB/TV, let it run (~15 s), read the MEASURE lines then a key | figures noted ; Hatari : turn 31.5 ms + conversion 7.5 ms = 39.0 ms (budget 40) ; **the gap measures the bus stealing of the Videl in true colour** | 2026-10-24, Falcon, NEC monitor (VGA ?) : **turn 66.91 + conversion 14.16 = 81 ms** (x2.1 / Hatari) ; 5415 1.68 ; 8818 2.06 ; 8939 3.25 ; 8897 1.85 ; 23C9E 1.40 ; 6BAE 6.65 ; 53BB 6.35 ; 23DE7 0.25 ; 7A76 1.18 ; 24BBA 8.61 ; 3E516 2.15 |
| V2 | `VOL.PRG` (interactive) | choose 1 to 4, Get Ready, fly 1 min (arrows, Space, + / -, mouse) | cockpit, view, instruments, texts like the game on the PC ; no image leftovers in the view ; regular rate | 2026-10-24 : **KO, white screen** (VOL, VOLA and VOLB during the measure ; the programs were running : figures of VOLB right). Probable cause : a single screen, address never given again to the Videl after VsetScreen / VsetMode (TOS 4.04 does not keep it ; EmuTOS does). Fixed (`show_screen` at each frame, VGA margins to black), to redo ; **2026-10-29 (kit 23:16, bare 030, RGB) : OK functionally** (no white screen any more ; machine screen, introduction, demo, title menu, bar, barracks, flight, Esc : clean desktop). **Flight too slow** : hard to control (measure : V7 / V12). **Bugs (also under Hatari)** : the player dies almost at the first enemy shot ; the death sequence cannot be skipped (Space without effect) and ends on the desktop ; **CT60 (2026-10-29) : perfectly playable, and no death at the first shots** : the vulnerability depends on the frame rate (logic at a fixed 25 steps/s : something of the damage or of the enemies' fire counted per displayed frame ?) |
| V6 | `VOLB.PRG` (8-bit screen) then `VOLB16.PRG` (true colour, `-DSCREEN16`) | ~15 s each ; note the first MEASURE line of each | Hatari : 8 bits 30.5 + 14.2 = 44.7 ms ; true colour 30.7 + 7.8 = 38.5 ms ; real Falcon in true colour : 81 ms (V1) ; **the gap between both on the real Falcon decides the screen** | 2026-10-24 : VOLB and VOLB16 show the game then crash at the exit (no measure), with the palette through VsetRGB / VgetRGB and a modified exit sequence ; the versions without these calls went back to the desktop. Redone like Beast (which goes back to the desktop on this Falcon) : palette written into the registers of the Videl, saved and given back directly, original exit of falcon.i ; **OK (2026-10-24, kit 18:37) : correct return to the desktop** (like Beast). **8 bits : turn 63.18 + conversion 21.58 = 84.8 ms ; true colour : 66.20 + 15.16 = 81.4 ms**. The 8-bit version only gains 3 ms on the turn (the bus stealing of the Videl weighs little) and loses 6 ms in the conversion : the real 68030 is ~2.1 times slower than Hatari on all the code. **CT60 (68060)** : ~16 ms of turn + ~12 of conversion, in 8 bits as in true colour. -> true colour by default (`-DSCREEN8` : 8 bits ; VOLB16 becomes VOLB, VOLB8 the 8-bit variant) |
| V7 | Skipped frames (`VOLB.PRG` : 2nd MEASURE line, turns without a frame ; `VOL.PRG` : a game) | VOLB ~30 s (300 turns drawn then up to 300 without a frame) ; VOL : 1 min | VOLB : ms of a turn without a frame (Hatari 10.3 ; logic, target, damage, locking). VOL : the game at its speed (time of the TrainSim as on the PC), frames less frequent on 030, smooth on 060 ; no image leftovers | 2026-10-24 (kits 22:33 / 22:59, after the optimisation batches 1-3) : **030 : turn 59.03 + conversion 2.95 = 62.0 ms (before : 81.4) ; without a frame 18.84 ms** ; displays : 24BBA 8.83, 6BAE 6.88, 53BB 6.70, 8939 3.51, 8818 2.15, 8897 1.70, 23C9E 1.23, 7A76 0.93. **CT60 : 16.31 + 1.70 = 18.0 ms ; without a frame 3.57**. Ratio real 030 / Hatari ~x2 everywhere, except 8818 (stars) x5.7 ; 2026-10-25 (kit 00:46, batches 4-6) : **030 : 50.90 + 3.10 = 54.0 ms ; without a frame 17.16** (8818 0.28, 6BAE 4.93, 53BB 6.36, 24BBA 8.06, 8939 3.30) ; **CT60 : 15.05 + 1.73 = 16.8 ; without a frame 3.40** : on 030, one frame every 2 turns at 25 turns/s (~12 frames/s) ; **2026-10-29 (kit 23:16 ; order of the photos inferred : VOLBS slower than VOLB)** : 030 VOLB turn 42.46 + conv 3.66 = 46.1 ms (24/10 : 62.0 ; Hatari : 22.98), without a frame 14.81 (Hatari 7.75) : **real 030 ~1.85x slower than Hatari, even without drawing** (Videl reading the true colour screen in ST-RAM : bus stealing for the code and data too) ; 25 steps/s (40 ms) not held. CT60 VOLB : 13.73 + 2.00 = 15.7 ms, without a frame 3.29 |
| V12 | `VOLBS.PRG` (VOLB with the MT-32's player : director, sound effects, Timer A, MIDI) | same as V7, 030 then CT60 | Hatari : turn 22.98 (VOLB) -> 24.25 ms | 2026-10-29 : 030 turn 45.85 + conv 3.38 (VOLB + 3.4 ms, Hatari + 1.3), without a frame 16.76 ; CT60 14.80 + 1.80 (+1.1 ms), without a frame 3.94 |
| V17 | The rate of the original (`VOL.PRG`, campaign, 030 then CT60) | Enyo 1 : fly to the first fight, then fight ; compare with the original (GOG) | the enemies as fast as in the original, firing as often ; the game slows down in the fight like the original (10-12 steps/s), the frame rate regular | Hatari (VOLRT) : 22 steps/s, 11-14 in the fight ; **real Falcon 2026-10-31 (kit 16:21) : OK** |
| V18 | What was missing against the original (`VOL.PRG`, campaign, MT-32) | briefing of Enyo 1 to the end ; the take-off ; a fight, being hit | the music during the briefing, another one at the end (the audience stands up) ; the take-off : the pilots run in the red corridor ("ALERT", "DECK 12"), the fighter in the hangar, the pilot gets in, the canopy closes (~12 s like the original), its music ; in flight, the view flashes red at each hit, fading ; the cockpit's lights | Hatari : take-off (VOLSC) and red flash (VOLRT) seen ; the music not heard (no MT-32) ; **real Falcon 2026-10-31 : take-off OK, red flash OK, no music in the briefing** : 0x18 missing at its start (0x19 queued behind the barracks' looping piece) ; fixed (VOLBM : 0x18, 0x19, 0x1A in turn) ; **real Falcon 2026-10-31 : the music of the briefing OK** |
| V19 | Freeze in a fight (`VOL.PRG`, campaign, MT-32) | fight long, firing ; if it freezes, the same with `VOLDG.PRG` (exception traps) | no freeze ; with VOLDG, on an exception : back to the desktop, "Exception : see VOLDIAG.TXT" : send VOLDIAG.TXT | **2026-10-31 (kit 11:59, 030, MT-32)** : once "branch not modelled 50, turns 2463" (fixed : the original's uninitialised local, measured, never 1) ; once **frozen screen, the music going on, no message** (probable : an exception, the TOS ends the program, our Timer A goes on). Not reproduced : Hatari (VOLRTM, 12 000 VBL with the music, fight included), aff68 c (3 x 5 000 turns, random inputs : 0 difference) ; the keyboard dead too : the TOS's end of the program. Since kit 12:38 : VOL.PRG itself traps the exceptions (ex_trap) : back to the desktop, "Exception n, PC +x, address a" (VOLEX.PRG : checked) : note that line ; **real Falcon 2026-10-31 (kit 16:21) : OK** |
| V20 | Pause, missile camera (`VOL.PRG`, campaign) | in flight : P, or the joypad's Pause ("GAME PAUSED" in a box at the top of the view), a key or a joypad button : the flight goes on ; F8 then Return : the camera follows the missile, back to the cockpit after it | no quit to the desktop (formerly "branch not modelled 103 / 108") ; the music goes on during the pause | Hatari : box identical to the original (VOLPZ) ; F8 + Return : aff68 0 difference ; **real Falcon 2026-10-31 (kit 16:21) : OK** |
| V21 | The cockpit's screens (`VOL.PRG`, campaign) | fight : fire on a locked target ; T, W, N, A ; get the screens damaged (system 3) | firing on a target turns the right screen to AUTO TARGETTING (like the original) ; T : target, W : weapons, N : navigation ; a damaged screen : noise (static) instead of a quit | Hatari : aff68 0 difference ; **real Falcon 2026-10-31 (kit 16:21) : OK** |
| V22 | The pilot's hands (`VOL.PRG` on a CT60, `VOLB.PRG` / `VOLBEM.PRG` ; since 2026-10-31 the hands and the faces of the radio : 68040 / 68060 only, VOLBEM forces them on the 030) | fly, move the stick (arrows, joypad) ; then V7's measure with VOLB and VOLBNH (without the hands) | the hand on the stick between the knees, following its moves, like the original ; note both MEASURE lines : the cost of the hands on the 030 / CT60 | Hatari : turn 22.71 -> 23.48 ms ; **real Falcon 2026-10-31 (kit 16:21) : the hands OK ; the measure VOLB / VOLBNH not done** |
| V23 | The cost of a fight (`VOLMF.PRG` true colour, `VOLMF8.PRG` 8 bits, `VOLMFG.PRG` true colour + projection by the DSP (`-DDSP_GEOM`) ; Hatari : turn 33.12 + 0.91, without a frame 14.00 against 15.12 for VOLMF : VOLB's measure in the fight of Enyo 1 : autopilot every 150 turns, no other input, from turn 160 and 5 ships, 120 + 120 turns) | run each one (~1 min, automatic), photo of the MEASURE lines | turn with a frame, conversion, turn without a frame, each display ; the last line : turn of the start, ships | Hatari (turn 160, 5 ships) : true colour turn 35.83 + conv 0.87, without a frame 15.54, 24BBA 9.25, 8939 4.08, 53BB 3.58, 8897 2.83 ; 8 bits 35.25 + 10.33, 15.54 ; (Hatari : no bus stealing of the Videl : the gap 8 bits / true colour only on the machine) | Falcon 2026-10-31 (kit 17:10) : no frame drawn in the measure (mesurer did not clear disp_skip : a turn of catching up at the start ; fixed), so the logic of a fight only : true colour 32.0 / 33.6 ms per turn, 8 bits 25.7 / 27.4 (Hatari 13.5) : the 8-bit screen saves ~20 % of the logic (bus stealing). V22 : VOLB turn 57.85 + conv 16.95, no frame 20.50, 24BBA 11.48, 53BB 8.11, 8939 4.31 ; VOLBNH 55.66 + 16.76, 19.91, 24BBA 10.13 : the hands ~2 ms per drawn turn. To redo V23. Falcon 2026-10-31 (kit 17:35) : still not a fight (28 active objects : asteroids and the like, no enemy ; the owner saw none) : true colour 58.05 + 2.76, no frame 33.28, 24BBA 15.38, 53BB 6.53 ; 8 bits 46.18 + 13.80, 27.15, 24BBA 12.31, 53BB 4.46 : a frame ~60 ms both ways (8 bits : -12 ms of logic and displays, +11 of conversion). Falcon 2026-10-31 (kit 18:39), the fight at last (160 5) : VOLMF turn 63.41 + conv 2.37, no frame 29.41, 24BBA 15.45, 8939 7.20, 53BB 5.70, 8897 4.04, 23C9E 2.12, 23DE7 1.16 ; VOLMF8 58.87 + 15.75, 27.79, 24BBA 14.41, 8939 7.41, 53BB 4.20 ; VOLMFG : stuck (cockpit, nothing moves) ; VOLMFGD (kit 19:10) : Exception 4, PC +0109F2 = the first answer of the DSP in dg_object (DGL d7, state) : loading and sending pass, nothing comes back. Next : VOLMFGD (ICR of the host port cleared after Dsp_ExecBoot) and VOLMFGN (not cleared), "address" = ICR CVR ISR IVR ; kit 19:28 : both Exception 4, PC +010A3C, address 0012060F : ICR 00 (the TOS leaves no interrupt : not the cause), ISR 06 (TXDE, TRDY : the DSP has read everything, nothing to send). Next : progress of the DSP in HF2 / HF3 (ISR bits 3-4 : 1 waiting for a command, 2 a turn, 3 an answer queued) ; kit 20:29 : the same message, ISR 06 : HF2 / HF3 at 0, the DSP never reached its loop : the loader still running, eating the stream (desynchronised). Next : the loader's boot padded to 512 words ; kit 20:40 : VOLMFGD address 00120E0F : ISR 0E, HF2 : geom.a56 runs and is back in its loop, still no answer (VOLMFG : stuck, no message). Next : progress 1 started, 2 a turn, 3 queued, 0 a word sent by the interrupt ; "address" = words read (16 bits), ISR, object ; kit 20:52 : address 00001600 : 0 words read, ISR 16 (HF3 : in the turn, nothing queued), object 0 : the DSP stuck in the computation of the first object. Next : DSPT.PRG on the machine (operations against the 68030, stage of a hang) ; kit 21:05 : "no answer, stage 5, op 3, words read 38121, ISR 22" (= $16) : fmul, fdiv, length, the benches and the echo pass, the first projection hangs (0 word of it) ; no DSPT.BIN (written at the end). Next : host command (CVR $92 -> geom.a56 hcmd : PC, SR, LC, r0 of the stuck code) in DSPT and VOLMFGD ; kit 21:18 : DSPT "op 1 0 op 2 0 op 3 0" (fmul, fdiv, length exact on the machine), stage 5 : DSP PC $40 (read1 : the main program waits for a word of the receiving ring), VOLMFGD address 00421600 : PC $42, the same. Next : LC, R0, LA, SP, R3, R7 ; kit 21:30 : PC $40 SR $54 LC $200 R0 $822 LA $1B SP 2 R3 = R7 = $130A : the ring empty, the DSP at ct_o (one level) waiting for the next object : the projection done, its answer suppressed : BQ (X:$838, bench of command 9) never cleared, random on the machine, 0 in Hatari. Fixed : X:0-$FF and X:$800-$8FF cleared at the start of geom.a56 ; kit 21:39 : DSPT "op 1 0 op 2 0 op 3 0, DSPT.BIN written" : the DSP runs to the end on the machine ; DSPT.BIN of the machine (test_geom.py compare) : fmul, fdiv, length 0 gap, **3 000 projections 0 gap** ; the real DSP : computation alone 77.5 us per object (Hatari 38.5), round trip 288 us (163), echo 26.75 us (16.25) ; VOLMFG (kit 21:39) : turn 61.25 + conv 2.62, no frame 27.16 (VOLMF 63.41 + 2.37, 29.41) : -2 ms per turn. Next : VOLMFH (the game now on the 68030 : DSP + instruments one frame in two ; Hatari : turn 29.12 against 33.25, 24BBA 4.75 against 8.25) ; kit 21:57 : VOLMFH turn 54.12 + conv 1.87 (56.0 ms ; start 65.8), no frame 27.37, 24BBA 8.37 ; the game : the mission can be finished, the enemies seen, still slow ; exit by Esc in the debriefing (several presses needed) and relaunch OK with the DSP ; the joypad answers badly (the keyboard well) ; kit 23:36 : VOLMFH turn 53.00 + conv 1.58 (54.6 ms ; the hands off on the 68030), no frame 27.54, 24BBA 8.29, 53BB 5.29 ; VOLMFB (VZ_BLOCKS) 56.12 + 1.58, 53BB 7.62 : slower on the machine too, VZ_BLOCKS stays off ; kit 00:00 : VOLMFI3 (instruments one frame in three) turn 50.79 + conv 1.29 = 52.1 ms, no frame 27.37, 24BBA 6.12 : the original's pace (52) ; kit 2026-11-01 13:30 : VOLMFR (the game now : view's copy by lines, stars, vector length, right screen one instruments' frame in two) turn 48.12 + conv 1.79 = 49.9 ms (VOLMFH 54.6), no frame 27.41, 53BB 3.45 (5.29), 24BBA 7.37 (8.29), 8939 5.50, 8897 2.62, 23C9E 2.20, 23DE7 1.12, 8818 0.50 : faster than the original's 52 ms per step |
| V24 | The campaign after Enyo (`VOLC2.PRG` to `VOLC6.PRG` : the game starting at the first mission of series 2 to 6, briefing, take-off ; the first start converts the copy again : WCDATA ~7 MB) | each one : the briefing (Esc), the take-off, fly the mission (autopilot A, fights) ; on a CT60 : land (C, 2, 1), the debriefing, the bar, the barracks, the next mission ; Esc to quit | McAuliffe (Scimitar cockpit, Paladin), Gateway (Hornet), Gimle (Raptor, then Rapier), Brimstone (Scimitar), Chengdu (Hornet) : cockpit, enemies, radio like the PC ; the capital ships fight (their guns : lasers and flak bursts), ships jump in (a flash), ambushes appear ; no "Branch not modelled" during the missions (since 2026-11-01 : the big ships' orders, their guns, the dormant ships) ; at the end of a series : the medal ceremony, the cinematic of another system (since 2026-11-01), then the next series ; then the end of the campaign (series 12, 13 : V29) | Hatari 2026-11-01 : VOLC2 (briefing, flight, fight at Nav 1, death, funeral), VOLC3 (asteroids, Nav 1 reached) ; aff68 : series 2 to 6, every mission : flight, briefing, landing and debriefing 0 difference ; at the navigation points, up to the branches not modelled listed | - |
| V25 | Enyo lost, the campaign goes on to Gateway (`VOL.PRG`, campaign from the menu) | Enyo 1 and 2 with objectives missed (the Drayman of Enyo 2 lost), landing after each | after Enyo 2's debriefing : the bar, the barracks, Gateway 1 (Hornet) : briefing, take-off, flight ; Enyo won : the colonel's office (since 2026-11-01), then McAuliffe 1 | aff68 (`MISSION=1 LANDING=30 SERIES_END=0` : series 3 next, date and TrainSim of the pilots 0 gap ; `SERIES_END=20` : series 2, stop 204) | - |
| V26 | The colonel's office (`VOLOF.PRG` : at once, like after Enyo 2 won with a promotion ; `VOL.PRG` : win Enyo, land) | watch it ; Space : next line, Esc : the end ; then the bar | the door "CMDR. HALCYON", the office with its stars behind the window, the colonel at his desk, close-ups of the colonel and of Blair, music ; then the bar of McAuliffe | Hatari VOLOF : OK ; aff68 0 gap ; the model identical to the original (check_anim -o) | - |
| V29 | The end of the campaign (`VOLEN.PRG` : the victory at once ; `VOLED.PRG` : the defeat ; `VOL.PRG` : finish series 12 or 13) | watch ; at the uniform : a key (or 10 s) | the victory : the planet, the Tiger's Claw coming in, pairs of fighters, the texts, then the hero with his flag ; the defeat : the Claw fleeing, an explosion, a white flash ; then the dress uniform with its subtitle, "The End" (fireworks after the victory), "For Now...", then the introduction again (fades : "The End" in, the end of the victory out) | aff68 0 gap | - |
| V28 | The cinematic of the end of a series (`VOLCN.PRG` : at once, McAuliffe's ; `VOL.PRG` : finish a series) | watch it ; Space : next line, Esc : the end ; then the bar | "Meanwhile..." fading in, then the scene of the other system (McAuliffe's research station : the Kilrathi marines, the scientists), its lines under it, music ; then the bar | aff68 0 gap ; the model identical to the original (check_anim -c, the 8 cinematics) | - |
| V27 | The medal ceremony (`VOLMD.PRG` : at once, the Silver Star ; `VOL.PRG` : win a series with enough points) | watch it ; Space : next line, Esc : the end ; then the bar | the hangar's doors opening, the colonel reading the citation (his mouth moving), the uniform with its ribbons and the medal zooming in onto it, the colonel saluting (blue dress sleeve), Blair's reply, the applause ; music, then the medal's piece | aff68 0 gap ; the model identical to the original (check_anim -m) | - |
| V13 | Esc in the death and the funeral (`VOL.PRG`, campaign mission ; like the original : Esc, not Space) | die ; during the cinematic, then during the eulogies, then during the ceremony ("Atten-SHUN!", volleys) : Esc | the death shortened (view from outside skipped) ; the funeral ends at once : fade, then the introduction again (like the original), the title menu ; Space : next line of a eulogy only ; a new campaign from the menu plays normally | Hatari (2026-10-30, Esc written into `keys` by the debugger at VBL 850, 1400, 1700, 2100 of `VOLMO.PRG` ; death forced (AE = 4) in a `-DSTART_MISSION` build : funeral, Esc, introduction, title menu) : OK ; **real Falcon OK** (2026-10-30, kit 21:50, bare 030, MT-32) |
| V14 | After a landing, the campaign goes on (`VOL.PRG`) | Enyo 1 : fly to Nav 1 (autopilot A), back near the Tiger's Claw (no enemy within 20 000) : T until it is the target, C, 2 (Tiger's Claw), 1 (request landing) : "cleared" (refused before any point is visited), then fly into its bay ; debriefing, then the bar ; the door, the barracks, "Mission Hangar" | the bar again (pilots of Enyo 2), the barracks ; Enyo 2 : briefing, launch, escort of the Drayman (Nav 1, Nav 2 where it jumps out : a white flash) ; a message "Branch not modelled n" possible (paths not met yet) : note n | Hatari (2026-10-30, AE = 1 written by the debugger in a `-DSTART_MISSION` build : landing, debriefing, the bar) : OK ; to do on the real Falcon ; 2026-10-30 (kit 21:50) : **not doable on the bare 030** (flight too slow to land) : to do with the CT60 ; **not doable with this kit** : the radio request for landing (message 12, `radio.i`) not done yet (NONMOD 223), so no landing in a normal flight ; `VOLAN.PRG` (`-DLANDING=200`, forced landing) to put in the kit ; **2026-10-31 : the request done** (0x26470, 0x266f9 ; checked against the original and the model) : to redo, with the CT60 ; **real Falcon 2026-10-31 (kit 16:21) : OK** |
| V15 | Radio text in flight (`VOL.PRG`) | a mission with radio messages (wingman, enemies) | each message written once, erased whole when it ends | **KO (2026-10-30, kit 21:50, bare 030)** : the radio text drawn over itself and erased only partly ; under Hatari (2026-10-31, `VOLAC` with one frame in 1, 2, 3 or 5 : `-DIMAGE_EVERY`) : clean, not reproduced ; **to note : a photo, where on the screen (the view's top line, a screen of the cockpit), with which message** |
| V16 | Joypad on port A in flight (`VOL.PRG`) | a Jaguar / STE pad : directions, A, B, C, Option, keypad | directions = arrows (the ship turns), A fires the guns, B a missile, C the afterburner, Option the map (N), keypad 1-9 the radio's options, * slower, # faster ; Pause : nothing | 2026-10-31 : done (keys held, `ent_pad`) ; Hatari without a pad : no stuck command |
| V8 | `VOLBG.PRG` (projection by the DSP, `docs/dsp_geometry.md`), `VOLBV.PRG` (score of the TrainSim in the view, like the original ; VOLB : above, by default) | like V7, ~30 s each ; note the two MEASURE lines | Hatari, turn without a frame : VOLB 8.15, VOLBG ~6.95 ms ; memprof (estimated real 030) : VOLB (score above) ~40.2 ms per drawn turn, VOLBV ~44.3 ; **the gap VOLB / VOLBG on the machine tells whether the host port of the DSP (slow I/O accesses) eats the gain** | - |
| V9 | `DSPT.PRG` (bench of the DSP) | run, nothing on the screen (~1 to 2 min), back to the desktop by itself ; send back `DSPT.BIN` | `scripts/geom_test.sh` on the Mac (`test_geom.py compare` on the file sent back) : 0 gap, time of fmul / fdiv / length / projection per round trip, word of the host port (Hatari : ~1.75 us ; echo 5.5 us) | - |
| V10 | `RELVOLG.PRG` (two flights in a row by Pexec, `VOLRG.PRG` : VOLAG without waiting) | ~1 min, then a key | two flights, two "End of the flight", "TWO RUNS DONE", return to the desktop ; the DSP loaded by `Dsp_ExecBoot` and put at rest (command 8) at the exit : no hang at the 2nd (test E7 of Tempest) | Hatari : OK |
| V11 | `VOLG.PRG` (game with the DSP), then `VOL.PRG` | fly 1 min, Esc ; run VOL.PRG again from the desktop | game identical to VOL ; VOL works afterwards | - |
| V5 | `BORDT.PRG` (colour of the border in true colour) | 15 s : note the colour of the border at each phase | red, green, blue, or white : the register giving the border | 2026-10-24 : **red, white, blue** : the border comes from `$ff9800` (register 0 of the Videl), not from `$ff8240`. VOLA kept a white border while writing it at each frame : the TOS copies its palette there (white colour 0) after Setscreen ; VOLA (a826d89 : `$ff9800` and `$ff8240` to black after each frame) : **black border, OK**. Next version : both, plus VsetRGB (colour 0 of the TOS to black, given back at the exit) |
| V4 | `VOLD.PRG` (diagnosis of the display, `-DDIAG`) | run, watch the first 3 seconds, wait for the end (~30 s, turn 400), a key ; send `VOLDIAG.TXT` | three bands red, green, blue for 3 s, then the animated cockpit ; `VOLDIAG.TXT` : addresses of the screen, of the Videl and Physbase equal, mode, sums of the DAC, of the palette, of the screen in index and of the true colour screen at frames 1, 2, 50, 200, end (nm_code, turns) ; an EXCEPTION line in case of error (PC-start : `-L` listing) | 2026-10-24 : bands visible, then cockpit, flight and combat shown ; VOLDIAG.TXT : at the start the Videl showed $DE0B00 (the TOS's screen) despite VsetScreen (our screen : $307E00) ; after show_screen, ours ; sums of frame 1 equal to those of Hatari. VOL / VOLA / VOLB : our screen given to the Videl from the start, like VOLD, to redo |
| V3 | V1 and V2 on a VGA monitor | the same | figures noted ; identical display | - |

## R. Raster effects of the Videl (`RASTEST.PRG`)

Keys 1 to 6 : test ; C : compensation of the fine scrolling ; Esc : exit. Photo or video.

| No. | Test | Expected if it works | Result |
|---|---|---|---|
| R1 | Palette per band (1) | 8 colour bands on the left | - |
| R2 | Palette per line (2) | continuous gradient on the left | - |
| R3 | 16 colours per line (3) | shifted grey bands | - |
| R4 | Address per band (4) | bands at different speeds | - |
| R5 | Address + fine scrolling (5, C) | to the pixel, straight lines with or without C ? | - |
| R6 | Fine scrolling of the whole screen (6, C) | the same | - |

## T. TT030

| No. | Test | How | Expected | Result |
|---|---|---|---|---|
| T1 | Launch, TOS 3.06 | game | start | - |
| T2 | Image | game | centred window, doubled lines | - |
| T3 | Colours | compare with the Falcon | 12-bit palette of the TT | - |
| T4 | Return to the desktop | Esc | original resolution | - |
| T5 | Sound (8-bit DMA, 68030 mixing) | if planned | right tempo, no crackles | - |
