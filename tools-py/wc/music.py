#!/usr/bin/env python3
# Music and sound effects of the original on the Roland MT-32 (772C = 1) : the sequencer of WC.EXE (segment
# 0x9c5, file 0xae50-0xcb00 : Origin's MIDI files of MUSIC.MID, 60 Hz interrupt 0xc129 ; the sound
# effects : 32 slots of envelopes on channels 2-9) and the Roland driver (STRAX.DRV block 0 : MIDI bytes
# to the MPU-401, 330h ; its MPU commands, D0h before each message, are not MIDI). Model of the original,
# function by function (names : file offsets) ; checked against the bench by check_music.py.
# State : DGROUP (Mem.d, little-endian), the same addresses as the original :
#   772C card, 772E sound effects free (a mutex), 7730 position (Origin event FE 3), 7732 branch chosen
#   by the game (FE 4 / 5), 7734 ending allowed, 7736 music on (Ctrl S), 7738 volume, 773A volume
#   target, 773C fade step, 773E fade level, 7740 no stop after the fade, 7742 queue (FE 0 / 2 / 1),
#   7744 next piece (far), 7748 piece (far), 774C 32 slots of 0xE bytes (sound effects), 790C program
#   sent per channel, 7917 volume (CC 7), 7922 pan (CC 10), 792D program of the music, 7938 lists of the
#   channels 2-9 (13 bytes : next ; heads 11 free, 12 in use), 7945 priority, 7952 owner (0 none, 1 the
#   music, 2 a sound effect), 795F time per MIDI tick (1/65536 of a 60 Hz tick), 7963 time (32 bits),
#   7A01 piece over, 7A03 flags (1 changed, 2 playing, 4 the previous piece again), D416 tracks (far
#   pointers), D496 running status, D4B6 delta of each track (32 bits), D536 track over, D576 format,
#   D578 tracks, D57A ticks per quarter note.
# Far pointers : (segment << 16) | offset ; m.fb(p) reads a byte of the data (MIDI block, envelopes) ;
# only the offset moves (the original's 16-bit arithmetic). The MIDI bytes : m.out (list).
import struct

CARD, FREE, POS, BRANCH, ENDING, ON, VOL, VOL_T, FADE, FADE_L, NO_STOP, QUEUE = (
    0x772C, 0x772E, 0x7730, 0x7732, 0x7734, 0x7736, 0x7738, 0x773A, 0x773C, 0x773E, 0x7740, 0x7742)
NEXT, PIECE, SLOTS = 0x7744, 0x7748, 0x774C
PROG_SENT, CH_VOL, CH_PAN, PROG, LINKS, PRIO, OWNER = 0x790C, 0x7917, 0x7922, 0x792D, 0x7938, 0x7945, 0x7952
TICK_T, TIME, OVER, FLAGS = 0x795F, 0x7963, 0x7A01, 0x7A03
TRACK, STATUS, DELTA, T_OVER, FORMAT, NTRACKS, PPQ = 0xD416, 0xD496, 0xD4B6, 0xD536, 0xD576, 0xD578, 0xD57A
SLOT = 0xE
M32 = 0xFFFFFFFF


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def s32(v):
    v &= M32
    return v - 0x100000000 if v & 0x80000000 else v


class Mem:
    """DGROUP of the original (bytearray, little-endian) ; far data read by fb (callback)."""

    def __init__(self, d, fb):
        self.d = bytearray(d)
        self.fb = fb
        self.out = []
        self.calls = []                     # the driver's calls : (name, arguments) ; MIDI bytes (m.out) on the MT-32

    def ub(self, a):
        return self.d[a & 0xFFFF]

    def b(self, a):
        v = self.d[a & 0xFFFF]
        return v - 0x100 if v & 0x80 else v

    def sb(self, a, v):
        self.d[a & 0xFFFF] = v & 0xFF

    def uw(self, a):
        return struct.unpack_from("<H", self.d, a & 0xFFFF)[0]

    def w(self, a):
        return s16(self.uw(a))

    def sw(self, a, v):
        struct.pack_into("<H", self.d, a & 0xFFFF, v & 0xFFFF)

    def ul(self, a):
        return struct.unpack_from("<I", self.d, a & 0xFFFF)[0]

    def l(self, a):
        return s32(self.ul(a))

    def sl(self, a, v):
        struct.pack_into("<I", self.d, a & 0xFFFF, v & M32)


# --- the Roland driver (STRAX.DRV block 0) : channel c from 1 -------------------------------------------
def note(m, c, n, v):                       # entry 5 (Roland 0x38c, AdLib 0x6b5)
    m.calls.append(("note", (c, n, v)))
    if m.w(CARD) == 1:
        m.out += [0x90 + ((c - 1) & 0xF), n & 0x7F, v & 0x7F]


def control(m, c, n, v):                    # entry 6 (0x3c6, 0xac6)
    m.calls.append(("control", (c, n, v)))
    if m.w(CARD) == 1:
        m.out += [0xB0 + ((c - 1) & 0xF), n & 0x7F, v & 0x7F]


def bend(m, c, lo, hi):                     # entry 7 (0x437, 0x9dd)
    m.calls.append(("bend", (c, lo, hi)))
    if m.w(CARD) == 1:
        m.out += [0xE0 + ((c - 1) & 0xF), lo & 0x7F, hi & 0x7F]


def program(m, c, p):                       # entry 8 (0x471, 0xc16)
    m.calls.append(("program", (c, p)))
    if m.w(CARD) == 1:
        m.out += [0xC0 + ((c - 1) & 0xF), p & 0x7F]


def notes_off(m):                           # entry 3 (Roland 0x400 : CC 7B on channels 2-10, then MPU command B9h ;
    m.calls.append(("silence", ()))         #  AdLib 0x2e1 : the silence)
    if m.w(CARD) == 1:
        for c in range(2, 11):
            m.out += [0xB0 + ((c - 1) & 0xF), 0x7B, 0]


# The AdLib's drums (0xc4ae after the driver's start) : channels 10 to 26, one drum timbre each ; a note of
# channel 10 is played on the channel [7967 + n], note [79B4 + n] (0x3bbba, 0x3bc25).
ADLIB_DRUMS = (0x80, 0x72, 0x83, 0x71, 0x86, 0x87, 0x85, 0x84, 0x81, 0x88, 0x8D, 0x8F, 0x90, 0x91, 0x93, 0x8C, 0x8B)
DRUM_CHAN, DRUM_NOTE = 0x7967, 0x79B4


def adlib_drums(m):
    for k, p in enumerate(ADLIB_DRUMS):
        program(m, 0xA + k, p)


def far_add(p, n):
    return (p & 0xFFFF0000) | ((p + n) & 0xFFFF)


def track_byte(m, t):
    """The byte at the track's pointer, then the pointer + 1."""
    p = m.ul(TRACK + 4 * t)
    m.sl(TRACK + 4 * t, far_add(p, 1))
    return m.fb(p)


def track_move(m, t, n):
    m.sl(TRACK + 4 * t, far_add(m.ul(TRACK + 4 * t), n))


def scaled(m, c):
    """Volume of channel c scaled by the general volume (imul, sar 8)."""
    return s16((m.ub(CH_VOL + c) * m.w(VOL)) & 0xFFFF) >> 8


# --- the channels 2-9 (lists of 7938) ----------------------------------------------------------------
def F_ae57(m, a, b):
    """a inserted before b (the node whose next is b)."""
    for s in range(13):
        if m.ub(LINKS + s) == b:
            m.sb(LINKS + s, a)
            m.sb(LINKS + a, b)
            return


def F_ae88(m, c, prio):
    """Channel c used : at the end of the list in use (12), priority prio ; the slots on c forgotten."""
    if not 2 <= c <= 9:
        return
    for s in range(13):
        if m.ub(LINKS + s) == c:
            m.sb(LINKS + s, m.ub(LINKS + c))
            m.sb(LINKS + c, c)
            F_ae57(m, c, 0xC)
            m.sb(PRIO + c, prio)
            break
    if m.w(FREE):
        m.sw(FREE, 0)
        for s in range(0x20):
            if m.ub(SLOTS + SLOT * s + 1) == c:
                m.sb(SLOTS + SLOT * s + 1, 0)
        m.sw(FREE, 1)


def F_af21(m, c):
    """Channel c free : notes off, no owner, in the free list (11)."""
    if not 2 <= c <= 9:
        return
    control(m, c, 0x7B, 0)
    m.sb(OWNER + c, 0)
    for s in range(13):
        if m.ub(LINKS + s) == c:
            m.sb(LINKS + s, m.ub(LINKS + c))
            m.sb(LINKS + c, c)
            F_ae57(m, c, 0xB)
            return


def F_af83(m, prio):
    """A channel for a sound effect of priority prio : a free one, else the first in use of priority
    <= prio -> channel (0 : none)."""
    c = 0
    if m.ub(0x7943) != 0xB:
        c = m.ub(0x7943)
    else:
        s = m.ub(0x7944)
        while s != 0xC:
            if m.b(PRIO + s) <= prio:
                c = s
                break
            s = m.ub(LINKS + s)
    F_ae88(m, c, prio)
    return c


# --- sound effects (slots 774C : flags, channel, second channel, note, volume, pan, id, -, time, record) -
def F_afcb(m, k):
    """Slot k : its record (8 bytes : flags, program + 1, note, velocity, time, target note) started."""
    if not m.w(CARD):
        return
    si = SLOTS + SLOT * k
    rec = m.ul(si + 0xA)
    prog = m.fb(rec + 1)
    if prog and m.ub(si + 1):
        n = m.fb(rec + 2)
        vel = m.fb(rec + 3)
        t = m.fb(rec + 4) | (m.fb(rec + 5) << 8)
        vol, pan = m.ub(si + 4), m.ub(si + 5)
        if m.ub(si) & 1:                    # stereo : two channels, the pan split
            pan1, pan2 = 0, 0x7F
            v1 = s16(((0x7F if pan < 0x20 else 0x9F - pan) * vol) & 0xFFFF) >> 7
            v2 = s16(((0x7F if pan > 0x5F else pan + 0x20) * vol) & 0xFFFF) >> 7
        else:
            v1 = v2 = vol
            pan1 = pan2 = pan
        chans = [(m.ub(si + 1), v1, pan1)]
        if m.ub(si) & 1 and m.ub(si + 2):
            chans.append((m.ub(si + 2), v2, pan2))
        for c, v, p in chans:
            if m.ub(OWNER + c) != 2:
                control(m, c, 0x7B, 0)
                m.sb(OWNER + c, 2)
            program(m, c, prog - 1)
            m.sb(PROG_SENT + c, prog - 1)
            control(m, c, 7, v)
            control(m, c, 0xA, p)
            note(m, c, n, vel)
        m.sb(si + 3, n)
        m.sw(si + 8, t)
        return
    F_af21(m, m.ub(si + 1))
    if m.ub(si) & 1:
        F_af21(m, m.ub(si + 2))
    if not m.ub(si) & 2:
        m.sb(si + 1, 0)


def F_b1e6(m):
    """Each tick : the envelopes of the sound effects (record flags : 1 next record, 2 note towards the
    target, 4 held, 8 note again)."""
    if not m.w(CARD) or not m.w(FREE):
        return
    for k in range(0x20):
        si = SLOTS + SLOT * k
        if not m.ul(si + 0xA) or not m.ub(si + 1):
            continue
        rec = m.ul(si + 0xA)
        fl = m.fb(rec)
        if fl & 4:
            continue
        m.sw(si + 8, m.w(si + 8) - 1)
        if m.w(si + 8):
            continue
        again = 0
        note(m, m.ub(si + 1), m.ub(si + 3), 0)
        if m.ub(si) & 1:
            note(m, m.ub(si + 2), m.ub(si + 3), 0)
        if fl & 2:
            target = m.fb(rec + 6)
            if target > m.ub(si + 3):
                m.sb(si + 3, m.ub(si + 3) + 1)
                again = 1
            elif target < m.ub(si + 3):
                m.sb(si + 3, m.ub(si + 3) - 1)
                again = 1
            else:
                m.sb(si + 3, m.fb(rec + 2))
        if fl & 8:
            again = 1
        if again:
            note(m, m.ub(si + 1), m.ub(si + 3), m.fb(rec + 3))
            m.sw(si + 8, m.fb(rec + 4) | (m.fb(rec + 5) << 8))
        elif fl & 1:
            m.sl(si + 0xA, far_add(rec, 8))
            F_afcb(m, k)
        else:
            F_af21(m, m.ub(si + 1))
            if m.ub(si) & 1:
                F_af21(m, m.ub(si + 2))
            if not m.ub(si) & 2:
                m.sb(si + 1, 0)


def F_b343(m, rec, flags, vol, pan, ident, prio):
    """A sound effect (0xb343) : record rec (far), flags (1 stereo : two channels, 2 slot kept), volume,
    pan, id, priority -> the slot (far pointer DGROUP:774C + 0xE k) or 0. The slot of the same id
    stopped (its notes off) ; else a free slot ; the channels (0xaf83)."""
    c1 = c2 = 0
    free = -1
    if not m.w(CARD):
        return 0
    k = 0
    while k < 0x20:
        si = SLOTS + SLOT * k
        if m.ub(si + 1) and m.uw(si + 6) == ident & 0xFFFF:
            c1, c2 = m.ub(si + 1), m.ub(si + 2)
            note(m, c1, m.ub(si + 3), 0)
            if m.ub(si) & 1:
                note(m, c2, m.ub(si + 3), 0)
            m.sb(si + 1, 0)
            break
        if not m.ub(si + 1):
            free = k
        k += 1
    if not c1 and free >= 0:
        k = free
        c1 = F_af83(m, prio)
        if c1 and flags & 1:
            c2 = F_af83(m, prio)
    if not c1 or (not c2 and flags & 1):
        return 0
    si = SLOTS + SLOT * k
    m.sb(si, flags)
    m.sb(si + 1, c1)
    m.sb(si + 2, c2)
    m.sb(si + 4, vol)
    m.sb(si + 5, pan)
    m.sw(si + 6, ident)
    m.sl(si + 0xA, rec)
    F_afcb(m, k)
    return si


def F_b4ce(m, slot, ctl, val, ident):
    """Controller ctl of a sound effect (slot : DGROUP offset ; 7 volume, 0xA pan, else sent)."""
    if not m.w(CARD) or not slot:
        return
    if ident and m.uw(slot + 6) != ident & 0xFFFF:
        return
    if not m.ub(slot + 1):
        return
    if ctl == 7:
        m.sb(slot + 4, val)
    if ctl == 0xA:
        m.sb(slot + 5, val)
    c1, c2 = m.ub(slot + 1), m.ub(slot + 2)
    if m.ub(slot) & 1 and ctl == 0xA:
        pan, vol = m.ub(slot + 5), m.ub(slot + 4)
        v1 = s16(((0x7F if pan < 0x20 else 0x9F - pan) * vol) & 0xFFFF) >> 7
        v2 = s16(((0x7F if pan > 0x5F else pan + 0x20) * vol) & 0xFFFF) >> 7
        if m.ub(OWNER + c1) == 2:
            control(m, c1, 7, v1)
        if m.ub(OWNER + c2) == 2:
            control(m, c2, 7, v2)
        return
    if m.ub(OWNER + c1) == 2:
        control(m, c1, ctl, val)
    if m.ub(slot) & 1 and m.ub(OWNER + c2) == 2:
        control(m, c2, ctl, val)


def F_b644(m, c):
    """Channel c given back to the music (if a sound effect has it) : its program, volume, pan."""
    if not m.w(CARD) or m.ub(OWNER + c) != 2:
        return
    F_af21(m, c)
    control(m, c, 0x7B, 0)
    program(m, c, m.ub(PROG + c))
    m.sb(PROG_SENT + c, m.ub(PROG + c))
    control(m, c, 7, scaled(m, c))
    control(m, c, 0xA, m.ub(CH_PAN + c))
    m.sb(OWNER + c, 1)


def F_b6b2(m, slot, ident):
    """A sound effect stopped (slot : DGROUP offset)."""
    if not m.w(CARD) or not m.w(FREE):
        return
    m.sw(FREE, 0)
    if slot and (not ident or m.uw(slot + 6) == ident & 0xFFFF) and m.ub(slot + 1):
        F_b644(m, m.ub(slot + 1))
        if m.ub(slot) & 1:
            F_b644(m, m.ub(slot + 2))
        m.sb(slot + 1, 0)
    m.sw(FREE, 1)


def F_b724(m, slot, ident):
    """A sound effect stopped (0 : all, of this id if ident)."""
    if not m.w(CARD):
        return
    if not slot:
        for k in range(0x20):
            F_b6b2(m, SLOTS + SLOT * k, ident)
    else:
        F_b6b2(m, slot, ident)


def F_b76f(m):
    """All the sound effects stopped, channels 2-9 given back to the music."""
    if not m.w(CARD) or not m.w(FREE):
        return
    m.sw(FREE, 0)
    for k in range(0x20):
        m.sb(SLOTS + SLOT * k + 1, 0)
    for c in range(2, 0xA):
        F_b644(m, c)
    m.sw(FREE, 1)


# --- the sequencer ------------------------------------------------------------------------------------
def F_b7ba(m, t):
    """Variable length number of track t -> 32 bits."""
    v = 0
    while True:
        b = track_byte(m, t)
        if not b & 0x80:
            return ((v << 7) + b) & M32
        v = ((v << 7) + (b & 0x7F)) & M32


def ldiv(a, b):
    """Borland LDIV (signed, towards 0)."""
    a, b = s32(a), s32(b)
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q


def F_b8c1(m, t, kind, n):
    """Meta event kind of n bytes : 0x51 tempo (us per quarter note) -> 795F = us per MIDI tick x
    0x1317 / 0x4DB (1/65536 of a 60 Hz tick) ; skipped."""
    if kind == 0x51:
        v = 0
        p = m.ul(TRACK + 4 * t)
        for i in range(n):
            v = ((v << 8) + m.fb(far_add(p, i))) & M32
        r = ldiv(v, m.w(PPQ)) & M32
        r = (r * 0x1317) & M32
        r = r // 0x4DB
        m.sl(TICK_T, r)
    track_move(m, t, n)


def F_b986(m):
    """The track whose next event is the closest -> track ; its delta added to the time (x 795F), taken
    from all the tracks."""
    t, best = -1, 0x7FFFFFFF
    for s in range(m.w(NTRACKS)):
        if not m.w(T_OVER + 2 * s) and m.l(DELTA + 4 * s) < best:
            t, best = s, m.l(DELTA + 4 * s)
    if best:
        m.sl(TIME, m.l(TIME) + best * m.l(TICK_T))
    for s in range(m.w(NTRACKS)):
        m.sl(DELTA + 4 * s, m.l(DELTA + 4 * s) - best)
    return t


def take(m, c):
    """Channel c to the music (a sound effect lost it, or no owner) : notes off, program, volume, pan."""
    control(m, c, 0x7B, 0)
    if m.ub(PROG_SENT + c) != m.ub(PROG + c):
        if c != 0xA:
            program(m, c, m.ub(PROG + c))
        m.sb(PROG_SENT + c, m.ub(PROG + c))
    control(m, c, 7, scaled(m, c))
    control(m, c, 0xA, m.ub(CH_PAN + c))
    m.sb(OWNER + c, 1)


def jump_back(m, t, c):
    """Origin event FE : the pointer back by the word that follows (notes of channel c off)."""
    m.sw(FLAGS, m.w(FLAGS) | 1)
    control(m, c, 0x7B, 0)
    p = m.ul(TRACK + 4 * t)
    m.sl(TRACK + 4 * t, far_add(p, -(m.fb(p) | (m.fb(far_add(p, 1)) << 8))))


def F_ba2a(m):
    """The events due (time < 1 tick) -> 1 at the piece's end."""
    done = 0
    while not done:
        t = F_b986(m)
        if m.l(TIME) >= 0x10000:
            return 0
        b = track_byte(m, t)
        if 0x80 <= b < 0xF0:
            m.sb(STATUS + t, b)
            b = track_byte(m, t)
        st = m.ub(STATUS + t)
        if b < 0xF0:
            c = (st & 0xF) + 1
            if not m.ub(OWNER + c) or m.b(PRIO + c) < 0:
                take(m, c)
            if m.ub(OWNER + c) == 1:
                F_ae88(m, c, 0)
            ev = st & 0xF0
            mine = m.w(ON) and m.ub(OWNER + c) == 1
            if ev in (0x80, 0x90):
                v = track_byte(m, t)
                if mine and c == 0xA and m.w(CARD) == 2:
                    note(m, m.ub(DRUM_CHAN + b), m.ub(DRUM_NOTE + b), v if ev == 0x90 else 0)
                elif mine:
                    note(m, c, b, v if ev == 0x90 else 0)
            elif ev == 0xA0:
                track_byte(m, t)
            elif ev == 0xB0:
                v = track_byte(m, t)
                if mine:
                    control(m, c, b, s16((v * m.w(VOL)) & 0xFFFF) >> 8 if b == 7 else v)
                if b == 7:
                    m.sb(CH_VOL + c, v)
                if b == 0xA:
                    m.sb(CH_PAN + c, v)
            elif ev == 0xC0:
                if mine:
                    program(m, c, b)
                    m.sb(PROG_SENT + c, b)
                m.sb(PROG + c, b)
            elif ev == 0xE0:
                v = track_byte(m, t)
                if mine:
                    bend(m, c, b, v)
        elif b in (0xF0, 0xF7):
            track_move(m, t, F_b7ba(m, t))
        elif b == 0xFE:
            c = (st & 0xF) + 1
            kind = track_byte(m, t)
            n = track_byte(m, t)
            p = m.ul(TRACK + 4 * t)
            if kind == 0:                     # loop (no piece queued)
                if m.w(QUEUE):
                    track_move(m, t, n)
                else:
                    jump_back(m, t, c)
            elif kind == 1:                   # end (a piece queued)
                if m.w(QUEUE):
                    m.sw(FLAGS, m.w(FLAGS) | 1)
                    for k in range(2, 0xB):
                        if m.w(ON) and m.ub(OWNER + k) == 1:
                            control(m, k, 0x7B, 0)
                    return 1
            elif kind == 2:                   # jump (a piece queued)
                if m.w(QUEUE):
                    jump_back(m, t, c)
                else:
                    track_move(m, t, n)
            elif kind == 3:                   # position
                m.sw(POS, m.fb(p))
                track_move(m, t, n)
            elif kind in (4, 5):              # branch : jump if 7732 differs (4) / equals (5)
                if (m.fb(far_add(p, 2)) != m.uw(BRANCH)) == (kind == 4):
                    jump_back(m, t, c)
                else:
                    track_move(m, t, n)
            else:
                track_move(m, t, n)
        elif b == 0xFF:
            kind = track_byte(m, t)
            n = F_b7ba(m, t) & 0xFFFF
            F_b8c1(m, t, kind, n)
            if kind == 0x2F:
                m.sw(T_OVER + 2 * t, 1)
                if all(m.w(T_OVER + 2 * s) for s in range(m.w(NTRACKS))):
                    done = 1
        if not done:
            d = F_b7ba(m, t)
            m.sl(DELTA + 4 * t, m.l(DELTA + 4 * t) + s32(d))
    return done


def F_c0b5(m):
    """The piece stopped."""
    m.sw(OVER, 1)
    m.sl(PIECE, 0)
    m.sw(FLAGS, m.w(FLAGS) | 1)
    for c in range(1, 0x11):
        if m.ub(OWNER + c) == 1:
            control(m, c, 0x7B, 0)


def F_c0f2(m, v):
    """Volume v (256 : full) to the music's channels."""
    m.sw(VOL, v)
    for c in range(2, 0xB):
        if m.ub(OWNER + c) == 1:
            control(m, c, 7, scaled(m, c))


def F_c129(m):
    """The 60 Hz interrupt : the fade, the events due, the next piece ; the envelopes."""
    if not m.w(CARD):
        return
    if m.w(FADE) and not m.w(OVER):
        m.sw(FADE_L, m.w(FADE_L) + m.w(FADE))
        if m.w(FADE_L) < 0:
            m.sw(FADE, 0)
        else:
            F_c0f2(m, s16(((m.w(FADE_L) >> 8) * m.w(VOL_T)) & 0xFFFF) >> 7)
        if not m.w(FADE):
            if not m.w(NO_STOP):
                F_c0b5(m)
            F_c0f2(m, m.w(VOL_T))
    if not m.w(OVER):
        assert not m.w(0x7680), "EMS"
        m.sw(OVER, F_ba2a(m))
        if m.w(OVER):
            m.sw(FLAGS, m.w(FLAGS) | 1)
            m.sl(PIECE, 0)
        m.sl(TIME, m.l(TIME) - 0x10000)
    elif m.ul(NEXT):
        cur = m.ul(PIECE)
        F_c8aa(m, m.ul(NEXT))
        if m.w(FLAGS) & 4:
            m.sl(NEXT, cur)
            m.sw(FLAGS, m.w(FLAGS) & ~4)
    F_b1e6(m)


def F_c24a(m, only):
    """Tracks to their start (only : the single track played, -1 all) ; controllers reset."""
    for c in range(2, 0xB):
        control(m, c, 0x79, 0)
    for s in range(m.w(NTRACKS)):
        m.sl(DELTA + 4 * s, 0)
        m.sw(T_OVER + 2 * s, 0 if only in (-1, s) else 1)
        track_move(m, s, 8)
        m.sl(DELTA + 4 * s, m.l(DELTA + 4 * s) + s32(F_b7ba(m, s)))
    for a in (POS, QUEUE, OVER):
        m.sw(a, 0)
    m.sw(ENDING, 1)
    m.sw(FLAGS, (m.w(FLAGS) & ~1) | 2)
    m.sl(NEXT, 0)


def fade_step(n):
    return -((0x8000 // (n & 0xFFFF)) & 0xFFFF)


def F_c2ee(m, n):
    """The piece stopped (0x149e) : at once, or faded out in n ticks."""
    m.sw(FLAGS, m.w(FLAGS) & ~2)
    if not m.w(CARD):
        return
    if not m.w(FADE):
        m.sw(FADE_L, 0x7FFF)
    m.sl(NEXT, 0)
    if n:
        m.sw(FADE, fade_step(n))
        m.sw(NO_STOP, 0)
    else:
        m.sw(FADE, 0)
        F_c0b5(m)
        F_c0f2(m, m.w(VOL_T))


def F_c6a4(m, p):
    """Piece p (far : an Origin MIDI file, MThd then MTrk) started -> 1 (0 : not a MIDI file)."""
    m.sw(OVER, 1)
    m.sl(PIECE, p)
    assert not m.w(0x7680), "EMS"

    def tag(o, s):
        return all(m.fb(far_add(p, o + i)) == ord(s[i]) for i in range(4))

    def length(o):                      # (0xb880 : 16 bits, sign-extended)
        return s16((m.fb(far_add(p, o + 6)) << 8) | m.fb(far_add(p, o + 7)))

    def word(o):
        return (m.fb(far_add(p, o)) << 8) | m.fb(far_add(p, o + 1))

    ok = 1
    si = 0
    while not tag(si, "MThd"):
        if tag(si, "MTrk"):
            ok = 0
            break
        si = (si + length(si) + 8) & 0xFFFF
    if length(si) != 6:
        ok = 0
    if ok:
        m.sw(FORMAT, word(si + 8))
        m.sw(NTRACKS, word(si + 0xA))
        m.sw(PPQ, word(si + 0xC))
        if not 0 <= m.w(FORMAT) <= 2 or not 0 <= m.w(NTRACKS) <= 0x20:
            ok = 0
    if ok:
        for k in range(m.w(NTRACKS)):
            while not tag(si + 0xE, "MTrk"):
                si = (si + length(si + 0xE) + 8) & 0xFFFF
            m.sl(TRACK + 4 * k, far_add(p, si + 0xE))
            si = (si + length(si + 0xE) + 8) & 0xFFFF
        F_c24a(m, -1)
    return ok


def F_c8aa(m, p):
    """Piece p at once (0x1a5a) -> 1 if started."""
    if not m.w(CARD):
        return 0
    F_c2ee(m, 0)
    m.sw(FADE, 0)
    return F_c6a4(m, p)


def F_c8d6(m, p, n, flags):
    """Piece p after a fade of n ticks of the current one (0x1a86 ; 0 : at once)."""
    m.sw(FLAGS, flags)
    if not m.w(CARD):
        return
    if not m.w(FADE):
        m.sw(FADE_L, 0x7FFF)
    if n:
        m.sw(FADE, fade_step(n))
        m.sl(NEXT, p)
        m.sw(NO_STOP, 0)
        m.sw(ENDING, 0)
    else:
        m.sw(FADE, 0)
        m.sl(NEXT, 0)
        F_c6a4(m, p)


def F_c942(m, p, flags):
    """Piece p at the end of the current one (0x1af2 ; flags 4 : the current one again after it)."""
    m.sl(NEXT, p)
    m.sw(QUEUE, 1)
    m.sw(ENDING, 0)
    m.sw(FLAGS, flags)


def F_c985(m, v):
    """General volume v (256 : full)."""
    if not m.w(CARD):
        return
    m.sw(VOL_T, v)
    if not m.w(FADE):
        m.sw(VOL, v)
    for c in range(2, 0xB):
        if m.ub(OWNER + c) == 1:
            control(m, c, 7, s16((m.ub(CH_VOL + c) * v) & 0xFFFF) >> 8)


def F_c9cf(m, on):
    """Music on / off (Ctrl S : 7736)."""
    if not m.w(CARD) or (1 if on else 0) == m.w(ON):
        return
    m.sw(ON, on)
    for c in range(2, 0xB):
        if m.ub(OWNER + c) != 1:
            continue
        if on:
            if c != 0xA:
                program(m, c, m.ub(PROG + c))
            m.sb(PROG_SENT + c, m.ub(PROG + c))
            control(m, c, 7, scaled(m, c))
            control(m, c, 0xA, m.ub(CH_PAN + c))
        else:
            control(m, c, 0x7B, 0)


def F_c622(m):
    """The sound stopped (end of the game) : slots, channels 2-9, notes off ; the driver's entry 3."""
    if not m.w(CARD):
        return
    m.sw(FREE, 0)
    m.sw(OVER, 1)
    m.sl(PIECE, 0)
    m.sl(NEXT, 0)
    m.sw(FLAGS, 0)
    for k in range(0x20):
        m.sb(SLOTS + SLOT * k + 1, 0)
    for c in range(2, 0xA):
        F_b644(m, c)
    for c in range(1, 0x11):
        control(m, c, 0x7B, 0)
    notes_off(m)


# --- the driver's start (STRAX.DRV block 0, entry 2 : 0x2c5) : the MT-32's memory ----------------------
def sysex(addr, data):
    """A Roland DT1 message (0x161 : one message, the data <= 256 bytes) : address (3 bytes), data,
    checksum."""
    a = [addr[0] & 0x7F, addr[1] & 0x7F, addr[2] & 0x7F]
    return [0xF0, 0x41, 0x10, 0x16, 0x12] + a + list(data) + [-(sum(a) + sum(data)) & 0x7F, 0xF7]


def start_messages(drv, tim):
    """The messages sent at the start : the driver's byte 1 to 7F007F (sic), its text to the display
    (200000), then each timbre of WINGLDR.TIM (block 0 : a count, then 247 bytes : the timbre 246, its
    program + 1) to the timbre memory (08 2i 00) and a patch (05 : the driver's template, timbre i)
    -> list of (bytes, wait after it in PIT units of 1 193 182 Hz : 0x17318 after the message, 0x2E630
    at the end of 0x161, 240 ms)."""
    w = 0x17318 + 0x2E630
    r = [(sysex((0x7F, 0x00, 0x7F), drv[1:2]), w), (sysex((0x20, 0, 0), drv[0x29:0x3D]), w)]
    k = 1
    for i in range(tim[0]):
        rec = tim[k:k + 0xF7]
        n = i & 0x3F
        p = ((rec[0xF6] - 1) & 0x7F) << 4
        r.append((sysex((8, n << 1, 0), rec[:0xF6]), w))
        patch = bytearray(drv[0x3D:0x45])
        patch[1] = n
        r.append((sysex((5, p >> 8, (p & 0xFF) >> 1), patch), w))
        k += 0xF7
    return r
