#!/usr/bin/env python3
# Flight state in 68000 order (src/flight.i, ia.i, combat.i) : same layout as the data segment
# of the original (DGROUP), big-endian words and longs. Raw copy of the segment, then
# the words and longs of the state map are swapped (a field missing from the state map stays
# little-endian : wrong for the 68030 ; test_ia68.py checks that the state map covers each word and
# long read or written by the model).
# Arrays per object : 64 entries (objects 0-60, camera 61, 62-63 : the next table starts
# just after), 10 for those of the ships. Plus : animation scripts (words pointed to by the field
# +0x18 of the classes), records of the classes (0x6F bytes), of the pilots of the mission (0x2A) and of the
# waves / navigation points (0x4D) ; the scripts are read in the initial segment of WC.EXE
# (fixed during the game).
import struct
from pathlib import Path

NOBJ = 64                   # arrays per object
NSHIPS = 10                  # arrays of the ships only (objects 0-9)
ROOT = Path(__file__).resolve().parents[2]

# (address, number, size in bytes)
TABLES = (
    (0x3C92, 91, 2),          # cosine
    (0x3D48, 257, 2),         # arc cosine
    (0x4008, 0x5A, 2),        # keys of the tree of the hypotenuses (90 nodes ; 4060 : node 0x2C)
    (0x40BC, 0x5A, 2),        # factors (416E : the last one)
)
VECTORS = (0xA9C2, 0xCAE2, 0xAEB6, 0xB1B6, 0xB4B6, 0xCE9A)     # position, speed, axes, camera
WORDS_OBJ = (0xBD1A, 0xACC4, 0xAD44, 0xC3B0, 0xBFF8, 0xB8E2, 0xBF42, 0xBD9A, 0xD1AC, 0xBB8E,
            0xBB02, 0xB7CA, 0xB862, 0xB976, 0xBEB2, 0xC0BA, 0xC17A, 0xC28E, 0xC6D2, 0xC9BA,
            0xBC0E, 0xBC8E)                                # (place of the last drawing : view)
LONGS_OBJ = (0xB9F6, 0xC754, 0x8A8C)                     # setpoint, C754, handles of the sounds
WORDS_VAIS = (0xCA56, 0xC364, 0xC68A, 0xC6BE, 0xC378, 0xC38C, 0xAE60, 0xC94C, 0xAE4C, 0xB7B6,
             0xBE26, 0xBE3A, 0xBE94, 0xBFC2, 0xC34E, 0xC670, 0xC69E, 0xC960, 0xC974, 0xCDE2,
             0xD3E6, 0x31C4, 0x9E2E, 0x9E18)
OBJECTS = (tuple((a, NOBJ * 3, 4) for a in VECTORS)
          + tuple((a, NSHIPS * 3, 4) for a in (0xADC4, 0xCA6A))      # points, places in formation
          + ((0xA9B6, 3, 4), (0xAEAA, 3, 4))                       # position, right of object -1
          + tuple((a, NOBJ, 2) for a in WORDS_OBJ) + tuple((a, NOBJ, 4) for a in LONGS_OBJ)
          + tuple((a, NSHIPS, 2) for a in WORDS_VAIS)
          + ((0xBE6C, NSHIPS, 4),                                   # energy
             (0xC430, 2 * NSHIPS, 2), (0xC988, 2 * NSHIPS, 2),       # shields, maxima
             (0xC85E, 4 * NSHIPS, 2),                               # armour
             (0xC1FA, 3 * NSHIPS, 2),                               # offsets in formation
             (0xBF32, 8, 2),                                       # modes of the screen (0x22029)
             (0xBE58, NSHIPS, 2))                                   # candidates of the decoys
          + tuple((0xC473 + 0x33 * i + 5 * k + d, 1, 2)            # weapons : type, starting point
                  for i in range(NSHIPS) for k in range(10) for d in (0, 2)))
GLOBALS = (
    (0x3BD0, 2, 2),           # random (high word, low word)
    (0x3F4A, 5, 2),           # root : total left, counter
    (0x4170, 2, 2),           # radius x 256 (0x8ee0)
    (0x9152, 1, 4),           # handle of the sound of the afterburner
    (0xBB82, 3, 4),           # acceleration step of the player
    (0xBAF6, 3, 4), (0x913E, 3, 4), (0xC6B2, 3, 4),               # towards the target, direction, impact
    (0x8D98, 1, 4), (0x9D98, 2, 4), (0x5901, 1, 4),
    (0xD1C, 31, 2),           # classes of the debris (4 series of 7), of the fragments (D54)
    (0xFE4, 5 * 0x18, 2),     # predefined formations (5 x 0x30 bytes)
    (0x3200, 5, 2),           # lists of manoeuvres of the pilots (pointers)
    (0x9560, 9, 2), (0xA868, 18, 2), (0xC260, 8, 2),
    (0x87F2, 2, 2), (0x7728, 3, 2),                                # rand() of C, 3rd generator
    (0x6302, 3 * 0x40, 2),    # starting points of the weapons (3 words)
    # flight loop (loop.i) : commands, views, minimal rendering
    (0xD1, 6, 2), (0xDD, 6, 2),                    # thresholds of the notches of the stick with the mouse (x, y)
    (0xC9, 4, 2), (0xE9, 1, 4), (0xEF, 2, 2),      # joystick (axes, buttons), stick with the mouse
    (0xB0, 4, 2), (0xC6, 1, 2),                    # countdown of the rendering, cursor centred
    (0xC74, 9, 4),                                 # vectors of the camera (views)
    (0x84C0, 1, 4), (0x84DA, 1, 2), (0x84EE, 2, 2), (0x84FB, 1, 2),
    (0x89B6, 3, 2), (0x89BC, 3, 2), (0x89C4, 1, 2), # states of the commands of the step
    (0x9F5A, 62 * 3, 4), (0xA242, 62 * 3, 4),     # vectors of the objects in the view
    (0xA816, 4, 2),                                # rectangle of the view
    (0xB8F6, 64, 2), (0xC8C2, 64, 2),
    (0xC3AA, 2, 2), (0xD19A, 3, 2),                # notches of the stick (and those of the previous step)
    # space dust and scenery (0x2a9a6, 0x2a893)
    (0xB856, 3, 4), (0xBE1A, 3, 4), (0x914C, 2, 2), (0xC362, 1, 2), (0xC9F, 3, 4),
    # preparation of a mission (mission.i) : image handles, cockpit, navigation points
    (0x2CDA, 34, 2), (0x2D22, 13, 2), (0x2DD0, 22, 2),   # lists of images (field, file, block)
    (0x27BF, 7, 2),                                       # (the attract demo's, attract.py)
    (0x64CE, 10, 2),   (0xBFE0, 10, 2), (0x1E6E, 2, 2), (0x8A54, 1, 2), (0x9D90, 1, 2),
    (0x470C, 20, 2), (0x4734, 20, 2),             # attachment points of the cockpits (8 bytes)
    (0x9D88, 1, 4), (0x9D60, 1, 4), (0x9F46, 1, 4), (0x75B, 1, 4), (0x9EF8, 1, 4),
    (0xA864, 1, 4), (0x9D66, 4, 4), (0x9D7E, 1, 4), (0x5D57, 1, 4),
    (0x3BE0, 6, 2), (0x3BEC, 1, 2), (0x8DE6, 2, 2), (0x9EB2, 1, 2), (0x9F3A, 4, 2), (0x9F4E, 4, 2),
    (0xE464, 0x118, 2),                            # table of the views of the cockpit (PCSHIP.V04, block 6 ;
                                                   #  PCSHIP.V00 to V03 : VIEWS_SIZE)
    (0x955C, 1, 2),                                # record of the mission
) + tuple((0x9156 + 0x40 * k + o, 1, 2) for k in range(16) for o in (0, 2)   # navigation points
) + (                                              #  (type, index ; then the text, bytes)
    (0x2E08, 4, 2),                                # scenery objects of the series (0x3eeda)
    (0xC686, 1, 4), (0x9D58, 1, 4),                # distance to the navigation point ; tube (0x3c0bb)
    (0xC0, 1, 2), (0x7680, 1, 2),                  # wave of the campaign (0x30627) ; paged memory
    (0x6645, 1, 2),                                # the wingman has broken the formation (0x42250)
    (0x775, 1, 4), (0x25BA, 4, 2),                 # distance shown ; launch tube
) + tuple((0xD94 + 0x94 * k, 0x25, 4) for k in (1, 2, 3)     # cache of the images of the classes
) + (
    (0x8D2B, 2, 2), (0x8D3A, 2, 2), (0x9D94, 1, 2), (0x9E16, 1, 2), (0x9E12, 1, 2), (0x9E42, 1, 2),
    (0x9E2C, 1, 2), (0xC27E, 1, 2), (0x662C, 1, 2), (0x8CF4, 1, 2), (0x6641, 1, 2), (0x6647, 1, 2),
    (0x2E10, 2, 2), (0x65A, 1, 2), (0x656, 1, 2), (0x658, 1, 2), (0x39A4, 1, 2), (0x39A2, 1, 2), (0x3BEF, 4, 2), (0x3BFF, 4, 2), (0x2E06, 1, 2), (0x9D76, 1, 4), (0x31C2, 1, 2),
    (0xBFF6, 1, 2), (0x8501, 1, 2), (0x1114, 1, 2), (0xC9D, 1, 2), (0xC2, 1, 2), (0x6643, 1, 2),
    (0xCA46, 2, 2), (0x3004, 1, 2), (0x300C, 1, 2), (0xC178, 1, 2), (0x6626, 1, 2), (0x662E, 1, 2),
    (0x704, 1, 2),                                 # (autopilot : places in the line, 0x210be)
    (0x9EA0, 1, 2), (0x9150, 1, 2),               # camera on the missile (view 6 : steps, delay)
    (0xFD80, 3, 2), (0xFD86, 1, 4), (0xFD8C, 2, 2), (0xFDA0, 8, 2),   # the box of the pause (cockpit.i disp_62af)
    (0x84B8, 1, 4), (0x84C4, 1, 2),               # timer of 0xee5e (the pause : arm(1))
    (0xA96E, 8, 2), (0xA97E, 8, 2), (0x9F14, 8, 2), (0x7A8, 8, 2),   # the hands' descriptors (instruments hands_*)
    # display of the flight (pilots.i, text.i, cockpit.i, instruments.i, departure.i ; world.py)
    (0xBE, 1, 2), (0xB04, 1, 2), (0x70A, 2, 4), (0x75F, 2, 4), (0x767, 1, 2), (0x77B, 1, 2),
    (0x77D, 1, 2), (0x794, 9, 2),                 # symbol of the locking, rectangles of the marks
    (0x7B8, 40, 2),                                # fixed lights (5 cockpits x 4 x (x, y))
    (0x926, 1, 4), (0xA50, 16, 2), (0xAE1, 4, 2),  # parts of the silhouette, names (types 9-12)
    (0x94E, 9, 2),                                 # names of the player's systems (repairs : 0x2de87)
    (0x2DB2, 13, 2), (0x2E00, 3, 2),               # images of the cockpit ; colour of the lights
    (0x3C0F, 65, 2), (0x42E8, 65, 2),              # sort of the objects (marks, current object ; list)
    (0x436A, 35, 2), (0x43B0, 35, 2),              # lights (x, y : 5 cockpits x 7)
    (0x46BC, 40, 2), (0x475C, 30, 2), (0x4798, 20, 2),   # fields, radar, additional screen
    (0x6482, 0x26, 2),                             # attachment points of the weapons (rest of 6302)
    (0x6634, 4, 2), (0x663F, 1, 2), (0x7A4C, 1, 2),
    (0x80CC, 1, 2), (0x80DE, 1, 2), (0x80E2, 7, 2), (0x80F3, 2, 2),   # texts, paragraph
    (0x830C, 200, 2), (0xFE70, 200, 2),            # tables of the lines : screen, view (200 : full screen)
    # ejection (ejection.i) : images of the pilot, scripted camera, pod, image of the pod
    (0x2530, 5, 2), (0x253A, 5, 2), (0x2544, 11, 2), (0x255A, 1, 2), (0x9E9E, 1, 2), (0x3BCC, 1, 2),
    (0x6628, 1, 2), (0x9D7A, 1, 4),
    # landing (landing.i) : place of the scenes, fighter (25C2 ; 260A and 261C overlap : a
    # single range), script of the camera, sprites (0x16 bytes : x, y, dx, dy ; +B script ; +D image ;
    # +11 angle, +13 scale ; the bytes remain)
    (0x9AAE, 1, 2), (0x9AE6, 2, 2), (0x25C2, 24, 2), (0x260A, 32, 2), (0x264A, 14, 2),
    # debriefing : descriptor and context of the subtitles (A98E, A82A : like 9EA2, 9EE6), places of the
    # fighter, of its canopy, of the mechanic, images, tables per state (2330, 2338, 237B), damage
    # (20B0 : 5 bytes per damage, 32 per ship_class x 4 : image, then dx, dy in words)
    (0xA98E, 8, 2), (0xA82A, 3, 2), (0xA830, 1, 4), (0xA836, 2, 2),
    (0x9ADE, 1, 2), (0x9AB8, 2, 2), (0x9ACC, 2, 2), (0x9AE4, 1, 2), (0x9B10, 1, 2), (0x9AEA, 3, 2),
    (0x9AD8, 1, 4), (0x9ABC, 1, 4), (0x9AC4, 1, 4), (0x9B12, 1, 4), (0x9AC0, 1, 4), (0x9AD4, 1, 4),
    (0x2330, 4, 2), (0x2338, 4, 2), (0x237B, 4, 2),
    # funeral (funeral.py) : lines of the volleys (2383 + 4 i, i < 7), eulogies according to the series
    # (239D + 2 series, on the same grid), "THE END" (23B9) ; stars : speeds (24D2), images
    # (24F2), direction (2512), moving (9C86), fixed (9D06), counts, descriptor ; ceremony : bay,
    # coffin, honour guard, scales, lines, images 7 and 6 ; music (7732, 652) ; speaker (9886)
    (0x2383, 28, 2), (0x24D2, 33, 2), (0x9C86, 16 * 4, 2), (0x9D06, 10 * 3, 2), (0x9D42, 2, 2),
    (0x9D56, 1, 2), (0x9A8C, 2, 2), (0x9AA8, 2, 2), (0x9AB0, 4, 2), (0x9AF0, 7 * 2, 2), (0x9B0C, 2, 2),
    (0x9B16, 2, 2), (0x7732, 1, 2), (0x652, 1, 2), (0x9886, 1, 2),
    (0x65E, 1, 2), (0x660, 1, 2), (0x7A01, 1, 2),         # (the sound's director : the fly-by ; the piece over)
    # title menu (title_menu.py): buttons (2797: 3 entries of 5 words, end -1), 27D1, mouse (84A4, 84A6),
    # Secret Missions installed (9A8A)
    (0x2797, 16, 2), (0x27D1, 1, 2), (0x84A4, 2, 2), (0x9A8A, 1, 2),
    # new campaign (trainsim.py): high score scores (longs at odd addresses), 9DCC; text area 300E and
    # its rectangle 301E, strip / table / screen descriptors, work descriptors (FD40, FD50 : after the cockpit's locals and LOCALS_RADIO); sparks of
    # the fireworks (frame, x, y, colour, sound handle), their images 9B1A
    (0x9DCC, 1, 4), (0x300E, 8, 2), (0x301E, 4, 2), (0x9DE2, 8, 2), (0x9DF2, 8, 2), (0x9E02, 8, 2),
    (0xFD40, 8, 2), (0xFD50, 8, 2), (0x9B1A, 1, 4), (0x3039, 6, 2),   # (names of pilots 9-14: 3027 + 2 id)
    (0xC282, 1, 2), (0x9D92, 1, 2), (0x1BB6, 1, 2), (0x1BB8, 2, 2), (0x1BBC, 9, 2),   # (killboard : date, order)
    (0x8EC8, 7, 2), (0x8E4A, 1, 2), (0xAD8, 2, 2), (0xAE1, 4, 2), (0xAE9, 13, 2),   # radio (radio.py)
    # the bar (bar.py): scripts' table, places, zones, texts (near words of far pointers), default
    # text, status line (98F6-98FE), descriptors (status 98B8, window 9D46)
    (0x1B28, 13, 2), (0x1B42, 8, 2), (0x1B52, 31, 2), (0x1B98, 3, 2), (0x1B9E, 12, 2), (0x17BA, 2, 2),
    (0x1D12, 105, 2), (0x1DE4, 16, 2), (0x1E04, 4, 2), (0x1E0C, 40, 2),         # barracks
    (0x98F6, 5, 2), (0x98B8, 8, 2), (0x9D46, 8, 2),
    # records of the pilots (9912 + 0x26 k : 8 wingmen then the player, C240) : rank, missions, victories
) + tuple((0x9912 + 0x26 * k + 0x1E, 3, 2) for k in range(9)) + (
    # debriefing of the commander : wingman of the series, tracking shot of the room, ejections, 976E, image
    (0xD90, 1, 2), (0x164F, 5, 2), (0xC27A, 1, 2), (0x976E, 1, 2), (0x989C, 1, 4),
    # campaign : pointer of the table of the series, accumulated points, flags of the end of the mission
    (0x9A88, 1, 2), (0xC280, 1, 2), (0x2FFA, 3, 2), (0x3000, 2, 2), (0x3006, 3, 2),
    # table of the series (CAMP.000 block 1 at DFCE : 13 series of 0x5A bytes ; +3 threshold, missions at
    # +0xA + 0x14 k : +0 medal, +2 threshold ; the rest : bytes)
) + tuple(e for s in range(13) for e in ((0xDFCE + 0x5A * s + 3, 1, 2),) + tuple(
    (0xDFCE + 0x5A * s + 0xA + 0x14 * k, 2, 2) for k in range(4))) + (
) + tuple(e for k in range(128) for e in ((0x20B1 + 5 * k, 1, 2), (0x20B3 + 5 * k, 1, 2))
) + (
) + tuple(e for i in range(5) for e in ((0x2042 + 0x16 * i, 4, 2), (0x204D + 0x16 * i, 1, 2),
                                       (0x204F + 0x16 * i, 1, 4), (0x2053 + 0x16 * i, 2, 2))
) + (
    (0x84F7, 1, 4), (0x84FD, 1, 4),                # cursor : image, buffer
    (0x8CB2, 4, 2), (0x8CBA, 2, 2), (0x8CBE, 1, 4), (0x8CC8, 22, 2), (0x8D78, 10, 2),   # radar
    (0x8D3E, 2, 2), (0x8D48, 32, 2), (0x8D96, 1, 2), (0x8D9C, 1, 2),  # cursor, text fields
    (0x98CA, 8, 2), (0x9D86, 1, 2),
    (0x9EA2, 8, 2), (0x9EB4, 4, 4),                # screen ; fonts
    (0x9EFE, 2, 2), (0x9F36, 2, 2), (0x9F42, 2, 2), (0x9F4A, 2, 2), (0x9F56, 2, 2),
    (0xA812, 2, 2), (0xA81E, 2, 2), (0xA83C, 8, 2), (0xA854, 8, 2),   # descriptors
    (0xA84C, 1, 4), (0xA88C, 1, 4), (0xA99E, 1, 4),
    # messages : of the screens of the cockpit (records 8D20, 8D2F : 0x219d1), radio (0x26230), in the view
    (0x8D20, 5, 2), (0x8D2F, 5, 2), (0xB06, 2, 2), (0x8CB0, 1, 2), (0x84B4, 1, 4), (0x84B0, 1, 4), (0x35F, 1, 2), (0x779, 1, 2),
    (0x780, 10, 2),                                # top of the view (5 cockpits x (x, y))
    (0x8E90, 14, 4), (0x8ED6, 14 * 11, 4),         # faces, radio texts (14 speakers x 11)
    (0x808, 3, 4),                                 # images of the faces' screen (808, 80C, 810)
    (0xC240, 1, 2), (0x17BE, 5, 2),                # record of the player ; ranks
    (0x2E34, 16, 2), (0x9556, 2, 2), (0xC274, 2, 2), (0x12E6, 2, 2),   # briefing : colours, time, date
    # scenes of the briefing (briefing.py) : buffer, images, state, audience (records 136E), close-ups
    (0x9ED6, 8, 2), (0x988C, 1, 4), (0x975A, 1, 4), (0x9872, 1, 4), (0x987E, 1, 4), (0x9888, 1, 4),
    (0x9890, 1, 4), (0x9AE0, 1, 4), (0x98A0, 4, 2), (0x1659, 2, 2), (0x165D, 3, 2), (0x9770, 1, 2),
    (0x1422, 1, 4), (0x976E, 1, 2),                # (the medal ceremony : BRIEFING.VGA block 8, the medal,
    (0x140E, 5, 2), (0x1418, 5, 2),                #  the medals' places and names)
    (0x9E48, 6, 4), (0x9E60, 1, 2), (0x9E62, 1, 4), (0x3988, 1, 2),   # (the cinematics : blocks, lines, end)
    (0x2B42, 6, 2), (0x2B4E, 12, 2), (0x2B66, 2, 2), (0x1426, 1, 2),  # (the end of the campaign : texts, fighters,
    (0x62FA, 1, 4),                                                    #  "The End", the uniform's text ; defeat)
    (0x14E8, 8 * 12, 2), (0x12EA, 4 * 12, 2),
    # animations : gestures (975E), tracking shot (step 15B2, 15CA, 15E2), mouths of the letters a-z (167A)
    (0x975E, 1, 4), (0x15B2, 3 * 12, 2), (0x167A + 2 * 0x61, 26, 2),
    # navigation map (navmap.py) : scale, centre, names per point and extent, occupied rectangles,
    # names, counters, frame, symbols of the types, orders
    (0x1114, 2, 2), (0x95C6, 2, 2), (0x95CA, 20, 2), (0x95F2, 4 * 20, 2), (0x96B6, 4 * 23, 2),
    (0x1180, 2, 2), (0x117C, 1, 4), (0x1118, 5 * 8, 2), (0x1192, 11, 2),
    (0xA9A2, 10, 2),                               # distances of the enemies of the guns (0x45dcf)
    # damage report (0x25100 : the screen's places of the 9 systems, their names, the levels' names ; its state)
    (0xC98, 1, 4),                                 # (view 8 : the camera's distance)
    (0x8D8C, 1, 2),                                # (the crack of the cockpit : 0x247fe)
    (0x92A, 18, 2), (0x94E, 9, 2), (0x969, 5, 2), (0x8DE8, 1, 2), (0x8DEA, 1, 2), (0x8DEC, 2, 2), (0x8DF2, 2, 2),
    # introduction (intro.py) : the musicians' letters (pointers) and places, the blocks, the music's
    # position, 2E14
    (0x39C9, 10, 2), (0x39DD, 4 * 10, 2), (0x9E66, 14, 4), (0x7730, 1, 2), (0x2E14, 1, 2),
    # attract demo (attract.py) : the camera's script (664C), then the ships' scripts (6672 to 687B)
    (0x664C, (0x687C - 0x664C) // 2, 2), (0x2666, 1, 2), (0x277F, 12, 2),   # (and its texts)
) + tuple((0x136E + 16 * p + k, 1, 2) for p in range(8) for k in (0, 2, 4, 6, 8, 0xD)
) + tuple((0x9912 + 0x26 * k + 0x1E, 1, 2) for k in range(9)   # ranks of the pilots (98CA) and of the player
) + tuple((0x9DB3 + 5 * k, 1, 4) for k in range(6)      # (scores of the high score table)
) + tuple(e for k in range(30) for e in ((0x9B1E + 12 * k, 4, 2), (0x9B26 + 12 * k, 1, 4))   # (sparks)
) + tuple(e for c in (0x9EC4, 0x9EE6, 0x9F02, 0x9F24, 0xA890, 0xFC00, 0x9692, 0x96A4, 0x9DA0, 0x9DD0, 0x9900)  # text contexts (FC00 :
          for e in ((c, 3, 2), (c + 6, 1, 4), (c + 0xC, 2, 2))      #  locals of 0x235b0, cockpit.LOCALS)
) + ((0xFC12, 8, 2),                                                 # (and its frame)
) + tuple((0x443C + 0x80 * c + 0x10 * g, 6, 2) for c in range(5) for g in range(8)   # gauges
) + tuple((a, 1, 2) for a in (
    0xAC, 0xAE, 0xB8, 0xBA, 0xBC, 0xC4, 0x654, 0x65A, 0x7A6, 0xC9D, 0x3077, 0x3079, 0x307B,
    0x3BCE, 0x6601, 0x6603, 0x6605, 0x6607, 0x660B, 0x6624, 0x6626, 0x662C, 0x662E, 0x6630,
    0x6632, 0x8A82, 0x9D94, 0x9D96, 0x9E12, 0x9E14, 0x9E16, 0x9E2C, 0x9E42, 0x9E46, 0x9EFC,
    0xB854, 0xACC2, 0xCE96, 0xCE98, 0xCA3A, 0xCA4A, 0xD24A, 0xBFF6, 0xC0B8, 0xC178, 0xC27C,
    0xC27E, 0xC752, 0xBD18, 0xC3AE, 0xD92, 0x3BE0, 0x76D6, 0x80BA, 0x80F8, 0xC242, 0x662A,
    0x8D9E, 0x8CC2, 0x8CC4, 0x8DE6, 0x8DE8, 0x769, 0x76B, 0x6643))
# (BD18, C3AE : object -1 of the types and of the radii ; 8D9E... : start of a weapon of the player in the cockpit)
CLASSES, NCLASSES, TCLASS = 0x49DC, 0x3A, 0x6F             # (0x3B, 0x3C : special)
CLASS_WORDS = (0, 2, 4, 6, 8, 0xA, 0x10, 0x12, 0x14, 0x16, 0x18, 0x1A, 0x20, 0x22, 0x24, 0x26, 0x5B, 0x5D,
               0x5F, 0x61, 0x63, 0x65) + tuple(0x29 + 5 * k + d for k in range(10) for d in (0, 2))
CLASS_LONGS = (0xC, 0x1C, 0x67, 0x6B)
PILOTS, NPILOTES, TPILOTE = 0x6E80, 0x2E, 0x2A             # (0x20-0x2D : the attract demo's)
PILOT_WORDS = (0, 2, 6, 0x15, 0x17, 0x19, 0x1C, 0x20)
PILOT_LONGS = (9, 0xD, 0x11)                                      # offset (vector)
WAVES, NWAVES, TWAVE = 0x682F, 21, 0x4D                         # (689B : points, + 0x1F)
WAVE_WORDS = (0x2B,) + tuple(range(0x35, 0x4D, 2))                # arrival ; escorts, pilot records
WAVE_LONGS = (0x1F, 0x23, 0x27)                                   # navigation point
ZONES, NZONES, TZONE = 0xCDF6, 7, 0x14                             # asteroid fields (asteroids.py)
ZONE_WORDS, ZONE_LONGS = (0, 0xE, 0x10, 0x12), (2, 6, 0xA)          # type, radii, number ; centre


def scripts(d):
    """Words of the animation scripts (field +0x18 of the classes : pointer ; 0x9xxx jump to
    index xxx, 0xAxxx end)."""
    words = set()
    for k in range(NCLASSES):
        p = struct.unpack_from("<H", d, CLASSES + TCLASS * k + 0x18)[0]
        if not p:
            continue
        i, seen_set = 0, set()
        while i not in seen_set and len(seen_set) < 512:
            seen_set.add(i)
            a = (p + 2 * i) & 0xFFFF
            words.add(a)
            word = struct.unpack_from("<H", d, a)[0]
            if word & 0xF000 == 0xA000:
                break
            i = word & 0xFFF if word & 0xF000 == 0x9000 else i + 1
    return sorted(words)


# templates copied by bytes over mapped fields (0x37869: player record C240 <- 17C8, pilot records
# 9912 <- 180C): mapped as their destination (source, destination, length)
MIRRORS = ((0x17C8, 0xC240, 0x44), (0x180C, 0x9912, 0x156))


def build(d):
    """Map (address, number, size) without overlapping, from the initial segment d : the
    first fields win (variables, arrays, scripts, then records)."""
    taken, smap = set(), []

    def add(a, n, t):
        for k in range(n):
            x = a + t * k
            if any(x + j in taken for j in range(t)):
                continue
            taken.update(x + j for j in range(t))
            smap.append((x, 1, t))
    for a, n, t in TABLES + OBJECTS + GLOBALS:
        add(a, n, t)
    for src, dst, n in MIRRORS:          # (templates copied by bytes: laid out as their copy)
        for a, k, t in [e for e in smap if dst <= e[0] < dst + n]:
            add(a - dst + src, k, t)
    for a in scripts(d):
        add(a, 1, 2)
    for base, nb, size, words, longs in (
            (CLASSES, NCLASSES, TCLASS, CLASS_WORDS, CLASS_LONGS),
            (PILOTS, NPILOTES, TPILOTE, PILOT_WORDS, PILOT_LONGS),
            (WAVES, NWAVES, TWAVE, WAVE_WORDS, WAVE_LONGS),
            (ZONES, NZONES, TZONE, ZONE_WORDS, ZONE_LONGS),
            (0xC13A, 4, 0xD, (), (1, 5, 9)),                   # places of images (pointers)
            (0xD256, 16, 0x19, (0, 2, 5, 9, 0xB), (0xD, 0x11, 0x15))):   # navigation points
        for k in range(nb):
            for c in words:
                add(base + size * k + c, 1, 2)
            for c in longs:
                add(base + size * k + c, 1, 4)
    return tuple(smap)


_MAP = None


def state_map():
    """Map of the segment of WC.EXE (orig/gog : the player's copy)."""
    global _MAP
    if _MAP is None:
        import flight
        exe = (ROOT / "orig/gog/WC.EXE").read_bytes()
        _MAP = build(flight.Tables.from_exe(exe).d)
    return _MAP


# tables of the views of the cockpits of the campaign (PCSHIP.V00 to V03, block 6 : words ; their sizes in
# bytes by ship_class), at E464 when the cockpit loaded (BFF4, byte) is one of them ; that of the TrainSim
# (ship_class 4) : the state map
VIEWS_AT = 0xE464
VIEWS_SIZE = {0: 3704, 1: 2996, 2: 4190, 3: 2546}


def map_runs():
    """The map as runs [address, count, size] (sorted, the neighbours of the same size merged) : the
    converter's table (make_convtab.py), the block $FFFF 2 of images.bin (init_map, departure.i)."""
    r = []
    for a, n, t in sorted(state_map()):
        if r and r[-1][2] == t and r[-1][0] + r[-1][1] * t == a:
            r[-1][1] += n
        else:
            r.append([a, n, t])
    return r


def convert(d, smap=None, views=False):
    """68000 image (64 KB) from a little-endian DGROUP (and conversely : swapping twice
    the same fields gives back the starting image). views : table of the views of the cockpit converted even
    when freed (0x3f459 : the 68030 leaves it in place, in its order)."""
    output = bytearray(d[:0x10000])
    if smap is None and d[0xBFF4] in VIEWS_SIZE and (views or d[0x2E10] + d[0x2E11] == 1):   # (a cockpit
        # of the campaign loaded ; 2E10 = 1 : a word, in one order or in the other)
        a = VIEWS_AT
        for k in range(0x118, VIEWS_SIZE[d[0xBFF4]] // 2):
            v = struct.unpack_from("<H", d, a + 2 * k)[0]
            struct.pack_into(">H", output, a + 2 * k, v)
    for a, n, t in (state_map() if smap is None else smap):
        f = {2: "H", 4: "I"}[t]
        for k in range(n):
            v = struct.unpack_from("<" + f, d, a + t * k)[0]
            struct.pack_into(">" + f, output, a + t * k, v)
    return bytes(output)


invert = convert


def tables(d):
    return convert(d, TABLES)
