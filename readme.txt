==============================================================================
            Wing Commander 030 - Atari Falcon030 and TT030 port
                          version 1.0.14 (test version)
==============================================================================

Wing Commander 030 is an unofficial, non-commercial port of Wing Commander
(PC DOS, Origin Systems, 1990) to the Atari Falcon030 and TT030. The programs
contain no code of the original game, nor its graphics, texts or missions: you
bring your own copy (the GOG version), and the Atari converts it once, at the
first start.

This is a test version: the game is far from complete. Thank you for
trying it and for reporting what you see (section 6).


------------------------------------------------------------------------------
1. WHAT YOU NEED
------------------------------------------------------------------------------

  - An Atari Falcon030 (16 MHz; an accelerator or a CT60 works too: at 32 MHz or more with fast RAM, the pilot's hands and the radio's faces too) with 14 MB of memory, or
    4 MB without accessories (tested under the Hatari emulator only: please
    report; images and missions are then read from the disk when they are
    needed),
    RGB monitor / TV (PAL 50 Hz) or VGA monitor, a hard disk.
  - Or an Atari TT030 with a colour monitor and a hard disk: program
    WINGTT.PRG. Never tested on a real TT: please report (section 6). TT-RAM
    is recommended. 256 colours from the TT's palette. Sound: the PC's AdLib
    card emulated by the 68030 (the TT has no DSP: it costs about a quarter
    of the processor, the game is slower in a fight), or a Roland MT-32.
  - Your own copy of Wing Commander from GOG: the file WC.EXE (and
    SM2.EXE for the Secret Missions) and the folder GAMEDAT.
      Windows: the folder where GOG installed the game.
      Mac: inside the application, Wing Commander.app/Contents/Resources/game.
      The offline installer of GOG can also be unpacked with innoextract.
  - Optional: a Roland MT-32 (or CM-32L / CM-64) on the MIDI OUT port. Without
    one, the Falcon's DSP plays the music: the PC's AdLib card emulated, or
    the Amiga's ProTracker modules (section 4).


------------------------------------------------------------------------------
2. INSTALLATION
------------------------------------------------------------------------------

  On a TT030: WINGTT.PRG in place of WINGFALC.PRG below. Each program refuses
  the other machine and names the right one.

  1. Copy WINGFALC.PRG and the folder DATA into a folder of the hard disk.
  2. Copy WC.EXE, SM2.EXE and the whole folder GAMEDAT of your GOG copy into
     that same folder:
         WINGFALC.PRG
         DATA\...
         WC.EXE
         SM2.EXE
         GAMEDAT\...
  3. Run WINGFALC.PRG from the desktop.

At the first start the program checks your copy (size and CRC32 of each
file it reads; a file missing or different is named on the screen), then
converts it into the folder WCDATA (8.5 MB written; about 45 seconds under
the Hatari emulator, it can take a few minutes on a real machine). The
next starts read WCDATA directly; WC.EXE, SM2.EXE and GAMEDAT are then no longer
needed (but the saved games go in GAMEDAT\SAVEGAME.WLD: the folder is made
again if you delete it). To convert again, delete the folder WCDATA ; a new version of the
program converts again by itself.


------------------------------------------------------------------------------
3. WHAT WORKS IN THIS VERSION
------------------------------------------------------------------------------

  - The introduction, the demo and the title menu.
  - A new campaign: the TrainSim, the high scores, the bar (Shotglass, the
    pilots, the killboard), the barracks, the briefing, the take-off.
  - Saving and loading a game in the barracks (the bunks), and "Continue
    Campaign" on the title menu. The games are in GAMEDAT\SAVEGAME.WLD, in
    the format of the PC version: a game saved on the PC loads here, and
    back. "View your medals" in the barracks.
  - The whole campaign: the 13 systems and their 40 missions, from Enyo to
    the end, with the cockpit and its screens (weapons, target, navigation,
    radio), the pilot's hands, the radio, the navigation map, the views,
    the camera on the missile (F8), the pause, the autopilot, the landing,
    the debriefing; the death, the ejection, the funeral.
  - The capital ships fight (their guns), ships jump in, ambushes.
  - Between the missions: the colonel's office (promotions, new fighter),
    the medal ceremonies, the cinematics of the other systems; at the end
    of the campaign the victory or the defeat, then the credits.
  - The pace of the original's fights, measured on a PC of 1990: the game
    slows down in a fight like the original did. On a Falcon that is not
    accelerated, the flight runs 15 % slower than that, for a smoother image.
    On an accelerated machine (68040/060, or 32 MHz with fast RAM), a speed
    limiter caps the pace to that of a standard Falcon: on by default, F10
    to toggle.
  - The Secret Missions 1 and 2 (from the same GOG copy): their
    campaigns, from the menu.
  - Music and sound effects: a Roland MT-32, the AdLib card of the PC
    synthesised by the Falcon's DSP, or the Amiga's ProTracker modules
    played by the DSP (4-channel MOD player, mixed at 32 kHz).

No path of the original's code is left marked "not done" (the
old "Branch not modelled" exit is gone). If the game's files are not those it expects (another Wing
Commander, a damaged copy), it goes back to the desktop with "Data
error" and a number; "Internal error" and a number is a fault of the
port. If it crashes, it goes back to the desktop with "Exception", a
number and two addresses: please note that line.


------------------------------------------------------------------------------
4. CONTROLS
------------------------------------------------------------------------------

At the start, on the screen of the machine, choose the sound: 1 no sound, 2 the
AdLib on the DSP, 3 a Roland MT-32 on the MIDI port, 4 Paula: the Amiga's
ProTracker modules on the DSP (Falcon only; without a key, 2 is chosen after
10 s). With the AdLib or Paula, the DSP plays the sound and no longer helps
the display: the game is slightly slower in a fight. On a TT: 1 no sound,
2 the AdLib emulated by the 68030 (without a key, after 10 s), 3 a Roland
MT-32; the AdLib takes about a quarter of the TT's time.

Those of the PC version (see its manual): keyboard and mouse. The main ones:

  Arrows, numeric keypad    steer
  Space                     fire the guns
  Return                    fire a missile
  + / -                     faster / slower
  Tab                       afterburner
  A                         autopilot
  C, then 1-9               radio
  N                         navigation map
  W, G, T, D                the cockpit's screens: weapons, guns, target,
                            damage report (again: the next one)
  F1-F7, F9                 views
  P                         pause (a key: go on)
  Help                      the PC's F12: the game frozen until F9
  L                         lock the target
  F10                       speed limiter (on accelerated machines: on by
                            default; F10 again: off)
  Ctrl + / Ctrl -           one frame in 1 to 5 drawn
  Ctrl V                    the version
  Ctrl I                    invulnerability, for testing (again: off)
  Ctrl K                    destroy the target (an enemy), for testing
  Esc                       skip a scene; in the TrainSim: end it; in flight:
                            close the radio's menu
  Alt X                     quit to the desktop, at any moment

Joypad on port A (Falcon): directions = arrows, A = fire, B = missile,
C = afterburner, Option = map, Pause = pause, keypad 0-9 = radio,
* / # = slower / faster.

Joystick (Atari, the port next to the mouse): directions = arrows, fire =
fire (Space). The PC game had an analog stick; an Atari stick is on or
off, so it steers like the arrows held down.


------------------------------------------------------------------------------
5. FEATURES OF THE PORT
------------------------------------------------------------------------------

  - The logic of the original reimplemented on the 68030, at its own
    speed.
  - RGB / TV and VGA monitors detected at startup; clean return to the
    desktop.
  - The Roland MT-32 driven like on the PC (MIDI OUT port); the PC's AdLib
    driver, and its OPL2 chip synthesised by the DSP (24 585 Hz); the
    Amiga's ProTracker MOD player on the 68030, mixed by the DSP (32 780 Hz).
  - The TT030: its own program, in TT-RAM if there is some, picture doubled
    in TT low resolution; the AdLib's OPL2 synthesised by the 68030, played
    by the TT's DMA sound (8 bits, 12 517 Hz).


------------------------------------------------------------------------------
6. REPORTING
------------------------------------------------------------------------------

Please give: the machine (Falcon, accelerator, memory, TOS), the monitor,
MT-32 or not, what you did, and what happened (the message on the screen
if the game went back to the desktop; a photo helps).


------------------------------------------------------------------------------
7. CREDITS AND LEGAL
------------------------------------------------------------------------------

Wing Commander (PC DOS, 1990), Origin Systems.

Wing Commander is a trademark of Electronic Arts Inc. This project is not
affiliated with, endorsed or sponsored by Electronic Arts or Origin
Systems; the name is used only to identify the game. All graphics, music,
sounds, texts and game design are those of the original and belong to
their rights holders.

The port (the program and its sources) is free software under the MIT
licence: see LICENSE.TXT. One exception: the synthesis of the AdLib's chip
(on the DSP, and on the TT's 68030) is under the GNU LGPL, version 2.1 or
later: see LGPL.TXT.

Thanks to Nuke.YKT for Nuked OPL3 (https://github.com/nukeykt/Nuked-OPL3,
Copyright (C) 2013-2020 Nuke.YKT, GNU LGPL): the envelope of that synthesis
was written after reading it, and it was the reference to check it against.
The sources of the whole port, to change and rebuild it:
https://github.com/bandersnatch75/wingcommander-030

Return to the desktop (its screen mode given back exactly on exit): the order
and the waits of the Videl save / restore of Miro Kropacek's (mikrosk) ScummVM
Atari backend (backends/graphics/atari/atari-graphics-asm.S, 2023,
https://github.com/mikrosk/scummvm), itself after FreeMiNT; our own code.

Tools used (not included in the program)
  - vasm and vlink (Volker Barthelmann, Frank Wille): 68030 assembler;
  - a56 (Quinn Jensen): DSP56001 assembler;
  - Hatari: Atari emulator; EmuTOS: free TOS;
  - Python, NumPy, Pillow, Capstone; DOSBox (the reference).
