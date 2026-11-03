#!/usr/bin/env python3
# The AdLib driver of the original (STRAX.DRV block 1, 3 838 bytes ; WINGCMDR.CFG "a" : 772C = 2) : model,
# function by function (names : offsets in the block), checked against the bench by check_adlib.py.
# Entries (the table at 2, as the Roland driver's) : 1 0x27e (info), 2 0x284 start (the timbres), 3 0x2e1
# silence, 4 0xd49 the 60 Hz interrupt (pitch envelopes, vibrato ; chains the previous vector), 5 0x6b5 note,
# 6 0xac6 control, 7 0x9dd bend, 8 0xc16 program, 9 0x2d3 port (388h).
# State : the block itself (Drv.d, little-endian, the original's offsets) :
#   28 timbres (far : offset 28, segment 2A ; a record of 48 bytes = 3 paragraphs, its program at +2F), 2C their
#   count, 2D port, 2F voices (9 ; 6 in the rhythm mode, 0 after the silence), 30 register BD, 31 note per voice,
#   3C key-tracked pitch per voice (words), 52 timbre per voice (segment ; FFFF none), 68 stage per voice (0
#   released, 1 done, 2-5 the pitch envelope's segments), 73 lists of the voices (13 bytes : next ; heads 11 free,
#   12 in use), 80 MIDI channel per voice (FF none), 8B timbre per channel (segments, 32 words), CB pitch
#   envelope per voice, E1 bend per channel, 121 vibrato per voice, 137 its phase, 142 vibrato speed per channel,
#   162 vibrato depth per channel, 1A2 volume per channel (CC 7 + 0x80), 1DC rhythm bits, 1E7 / 1FB carrier /
#   modulator operator of each voice (+ 9 : the rhythm mode's), 20F F-numbers (13 words from B), 229 envelope
#   segment of each stage.
# Timbre (48 bytes) : 0-4 modulator 20 40 60 80 E0, 5-9 carrier, A C0, B rhythm voice (0 melodic), C / D the
#   carrier's / modulator's velocity sensitivity, E bend range, F mod wheel depth, 10 vibrato speed, 11
#   vibrato depth, 12 pitch envelope start, 14-23 its segments (rate, target), 24 detune, 26 the next record too
#   (layer), 27 key tracking (shift ; negative : inverted), 2F program.
# Pitch : (note << 8) + fraction, 60 << 8 = middle C. The OPL's writes : Drv.out, (register, value).
import struct


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def s8(v):
    v &= 0xFF
    return v - 0x100 if v & 0x80 else v


def idiv(a, b):
    """x86 idiv : quotient towards 0, remainder of the dividend's sign."""
    q = abs(a) // abs(b)
    if (a < 0) != (b < 0):
        q = -q
    return q, a - q * b


class Drv:
    """The driver's block (bytearray) ; the timbres read by fb(segment, offset)."""

    def __init__(self, d, fb):
        self.d = bytearray(d)
        self.fb = fb
        self.out = []

    def ub(self, a):
        return self.d[a]

    def sb(self, a, v):
        self.d[a] = v & 0xFF

    def uw(self, a):
        return struct.unpack_from("<H", self.d, a & 0xFFFF)[0]

    def w(self, a):
        return s16(self.uw(a))

    def sw(self, a, v):
        struct.pack_into("<H", self.d, a, v & 0xFFFF)

    def t(self, seg, k):                    # byte k of the timbre at seg
        return self.fb(seg, (self.uw(0x28) + k) & 0xFFFF)

    def tw(self, seg, k):
        return self.t(seg, k) | (self.t(seg, k + 1) << 8)

    def opl(self, reg, val):                # 0x264
        self.out.append((reg & 0xFF, val & 0xFF))


VOICES, BD, NOTE, KEY, TIMBRE, STAGE, LINKS, CHAN = 0x2F, 0x30, 0x31, 0x3C, 0x52, 0x68, 0x73, 0x80
PROG, ENV, BEND, VIB, PHASE, SPEED, DEPTH, VOL = 0x8B, 0xCB, 0xE1, 0x121, 0x137, 0x142, 0x162, 0x1A2
RHYTHM, CARRIER, MODULATOR, FNUM, SEGMENT = 0x1DC, 0x1E7, 0x1FB, 0x20F, 0x229
FREE, USED = 11, 12


def carrier(m, v):                          # 0x315
    return m.ub(CARRIER + v + (9 if m.ub(VOICES) < 9 else 0))


def modulator(m, v):                        # 0x331
    return m.ub(MODULATOR + v + (9 if m.ub(VOICES) < 9 else 0))


def load(m, v, seg):                        # 0x34d : timbre seg into voice v
    op = modulator(m, v)
    for k, r in enumerate((0x20, 0x40, 0x60, 0x80, 0xE0)):
        m.opl(op + r, m.t(seg, k))
    if m.ub(VOICES) == 9 or m.t(seg, 0xB) < 7:
        op = carrier(m, v)
        for k, r in enumerate((0x20, 0x40, 0x60, 0x80, 0xE0)):
            m.opl(op + r, m.t(seg, 5 + k))
        m.opl(0xC0 + v, m.t(seg, 0xA))


def unlink(m, v):                           # 0x45e : v out of its list
    for i in range(13):
        if m.ub(LINKS + i) == v:
            m.sb(LINKS + i, m.ub(LINKS + v))
            m.sb(LINKS + v, v)


def link(m, v, head):                       # 0x48e : v at the end of the list of head
    for i in range(13):
        if m.ub(LINKS + i) == head:
            m.sb(LINKS + i, v)
            m.sb(LINKS + v, head)
            return


def voice(m, seg, vel, n, c):               # 0x4bf : the voice of a note (on : allocated, off : found) ; -1 none
    v = -1
    if m.ub(VOICES) < 9 and m.t(seg, 0xB):
        v = m.t(seg, 0xB)
        m.sb(BD, m.ub(BD) & ~m.ub(RHYTHM + v))
        m.opl(0xBD, m.ub(BD))
        return v                            # (0x5d0 : v >= 9, its channel / timbre as below)
    if vel:
        if m.ub(LINKS + FREE) != FREE:
            v = m.ub(LINKS + FREE)
            m.sb(LINKS + FREE, m.ub(LINKS + v))
            link(m, v, USED)
        elif m.uw(PROG + 2 * c) == seg:     # (none free : the oldest taken, not for a layer)
            v = m.ub(LINKS + USED)
            m.sb(LINKS + USED, m.ub(LINKS + v))
            link(m, v, USED)
            m.opl(0xA0 + v, 0)
            m.opl(0xB0 + v, 0)
        if v >= 0:
            m.sb(STAGE + v, 2)
            m.sb(NOTE + v, n)
    else:
        v = 0
        while m.ub(VOICES) > v:
            if (m.ub(STAGE + v) > 1 and m.ub(NOTE + v) == n and m.ub(CHAN + v) == c
                    and m.uw(TIMBRE + 2 * v) == seg):
                m.sb(STAGE + v, 0)
                unlink(m, v)
                link(m, v, FREE)
                break
            v += 1
        if m.ub(VOICES) <= v:
            v = -1
    return v


def voice_end(m, v, seg, c):                # 0x5d0
    if v >= 0 and (m.ub(CHAN + v) != c or m.uw(TIMBRE + 2 * v) != seg):
        load(m, v, seg)
        m.sb(CHAN + v, c)
        m.sw(TIMBRE + 2 * v, seg)
    return v


def pitch(m, x):                            # 0x60d : pitch -> block and F-number (B0 << 8 | A0)
    x = s16(x)
    hi = x >> 8
    o, r = idiv(hi + 6, 12)
    o = min(7, max(0, o - 2))
    f = m.uw(FNUM + 2 * r)
    if x & 0xFF:
        _, r2 = idiv(hi - 18, 12)
        p = s16((m.uw(FNUM + 2 + 2 * r2) - f) * (x & 0xFF))
        f += p >> 8
    return ((o << 10) + f) & 0xFFFF


def note(m, c, n, vel):                     # entry 5 (0x6b5) : channel c from 1 ; vel 0 : off
    c -= 1
    seg = m.uw(PROG + 2 * c)
    while seg != 0xFFFF:
        v = voice_end(m, voice(m, seg, vel, n, c), seg, c)
        ch = 0x11 - v if v > 8 else v
        if v >= 0:
            note_voice(m, seg, v, ch, vel, n, c)
        seg = (seg + 3) & 0xFFFF if m.t(seg, 0x26) else 0xFFFF


def note_voice(m, seg, v, ch, vel, n, c):   # 0x707-0x9a8
    det = m.tw(seg, 0x24)
    if vel:
        m.sw(VIB + 2 * v, 0)
        m.sb(PHASE + v, 0)
        m.sw(ENV + 2 * v, m.tw(seg, 0x12))
    k = ((n - 0x3C) << 8) & 0xFFFF
    cl = m.t(seg, 0x27)
    if cl & 0x80:
        k = -k & 0xFFFF
        cl = ~cl & 0xFF
    k = (s16(k) >> cl) & 0xFFFF
    k = (k & 0xFF) | ((((k >> 8) + 0x3C) & 0xFF) << 8)
    m.sw(KEY + 2 * v, k)
    f = pitch(m, k + m.uw(BEND + 2 * c) + m.uw(ENV + 2 * v) + m.uw(VIB + 2 * v) + det)
    rhythm = m.t(seg, 0xB)
    if not vel:
        if m.ub(VOICES) < v and v > 6:
            m.sb(BD, m.ub(BD) & ~m.ub(RHYTHM + v))
        else:
            m.opl(0xA0 + ch, f)
            m.opl(0xB0 + ch, f >> 8)
    else:
        if m.t(seg, 0xC) or m.w(VOL + 2 * c) < 0x100:
            tl = m.t(seg, 6)
            x = ((0x3F - vel) >> (7 - m.t(seg, 0xC))) + (tl & 0x3F)
            x = 0x3F - (s16(m.w(VOL + 2 * c) * (0x3F - x)) >> 8)
            x = min(0x3F, max(0, x))
            m.opl(carrier(m, v) + 0x40, (tl & 0xC0) + x)
        tl = m.t(seg, 1)
        if m.t(seg, 0xD):
            x = ((0x3F - vel) >> (7 - m.t(seg, 0xD))) + (tl & 0x3F)
            x = min(0x3F, max(0, x))
            m.opl(modulator(m, v) + 0x40, (tl & 0xC0) + x)
        if not rhythm or v == 6:
            if not rhythm:
                f += 0x2000
            m.opl(0xA0 + ch, f)
            m.opl(0xB0 + ch, f >> 8)
        if rhythm:
            m.sb(BD, m.ub(BD) | m.ub(RHYTHM + v))
    if rhythm:
        m.opl(0xBD, m.ub(BD))


def bend(m, c, lo, hi):                     # entry 7 (0x9dd)
    c -= 1
    r = m.t(m.uw(PROG + 2 * c), 0xE)
    p = ((hi << 7) + lo + 0xE000) & 0xFFFF
    p = s16(p) * r
    m.sw(BEND + 2 * c, p >> 8)
    for v in range(m.ub(VOICES)):
        if m.ub(STAGE + v) > 1 and m.ub(CHAN + v) == c:
            seg = m.uw(TIMBRE + 2 * v)
            det = m.tw(seg, 0x24) if seg != 0xFFFF else 0
            f = pitch(m, m.uw(KEY + 2 * v) + m.uw(BEND + 2 * c) + m.uw(ENV + 2 * v) + m.uw(VIB + 2 * v)
                      + det) + 0x2000
            m.opl(0xA0 + v, f)
            m.opl(0xB0 + v, f >> 8)


def control(m, c, n, val):                  # entry 6 (0xac6)
    if c == 10:                             # (channel 10 : also 11 to 26)
        for k in range(11, 0x1B):
            control(m, k, n, val)
    c0 = c
    c -= 1
    if n == 1:                              # modulation : the vibrato's depth
        seg = m.uw(PROG + 2 * c)
        m.sw(DEPTH + 2 * c, (s16(m.t(seg, 0xF) * val) >> 7) + m.t(seg, 0x11))
    elif n == 7:
        m.sw(VOL + 2 * c, val + 0x80)
    elif n == 0x79:                         # controllers reset
        control(m, c0, 1, 0)
        control(m, c0, 7, 0x7F)
        bend(m, c0, 0, 0x40)
    elif n == 0x7B:                         # notes off ; none left beyond the melodic voices : rhythm mode off
        other = 0
        for v in range(11):
            if m.ub(STAGE + v) > 1:
                if m.ub(CHAN + v) == c:
                    note(m, c + 1, m.ub(NOTE + v), 0)
                elif m.ub(VOICES) <= v:
                    other = 1
        if not other and m.ub(VOICES) < 9:
            m.opl(0xBD, 0)
            m.sb(VOICES, 9)
            m.sb(LINKS + 6, 7)
            m.sb(LINKS + 7, 8)
            m.sb(LINKS + 8, m.ub(LINKS + FREE))
            m.sb(LINKS + FREE, 6)


def find(m, p):                             # 0x68e : the timbre of program p (else the first)
    seg = m.uw(0x2A)
    for k in range(m.ub(0x2C)):
        if m.fb(seg + 3 * k, (m.uw(0x28) + 0x2F) & 0xFFFF) == p:
            return (seg + 3 * k) & 0xFFFF
    return seg


def program(m, c, p):                       # entry 8 (0xc16)
    seg = find(m, p)
    c -= 1
    for v in range(11):
        if m.ub(CHAN + v) == c:
            note(m, c + 1, m.ub(NOTE + v), 0)
            m.sb(CHAN + v, 0xFF)
            m.sw(TIMBRE + 2 * v, 0xFFFF)
    m.sw(PROG + 2 * c, seg)
    m.sb(SPEED + c, m.t(seg, 0x10))
    m.sw(DEPTH + 2 * c, m.t(seg, 0x11))
    if m.t(seg, 0xB) and m.ub(VOICES) == 9:  # a rhythm timbre : voices 6-8 to the drums
        for r, val in ((0xA6, 0), (0xB6, 0), (0xA7, 0), (0xB7, 0xA), (0xA8, 0x54), (0xB8, 9)):
            m.opl(r, val)
        m.sb(VOICES, 6)
        for v in range(6, 9):
            for i in range(13):
                if m.ub(LINKS + i) == v:
                    m.sb(LINKS + i, m.ub(LINKS + v))
                    break
            m.sb(LINKS + v, 0xFF)
        m.sb(BD, 0x20)
        m.opl(0xBD, 0x20)


def start(m, seg, off):                     # entry 2 (0x284) : the timbres at seg:off (count, then records)
    m.sb(VOICES, 9)
    m.opl(1, 0x20)
    m.opl(0xBD, 0)
    m.opl(8, 0)
    n = m.fb(seg, off)
    m.sb(0x2C, n)
    m.sw(0x2A, seg)
    m.sw(0x28, off + 1)
    for c in range(32):                     # (ax as the routine leaves it : the count)
        m.sw(PROG + 2 * c, n)


def silence(m):                             # entry 3 (0x2e1)
    m.sb(VOICES, 0)
    m.opl(0xBD, 0)
    for v in range(9):
        m.opl(0xA0 + v, 0)
        m.opl(0xB0 + v, 0)


def tick(m):                                # entry 4 (0xd49) : the 60 Hz interrupt
    for v in range(m.ub(VOICES)):
        changed = 0
        c = m.ub(CHAN + v)
        e = m.ub(SEGMENT + m.ub(STAGE + v))
        seg = m.uw(TIMBRE + 2 * v)
        if seg != 0xFFFF:
            det = m.tw(seg, 0x24)
        else:
            seg, det = m.uw(0x2A), 0
        if e:
            rate = m.tw(seg, 2 * e - 0x10)
            target = m.tw(seg, 2 * e + 2 - 0x10)
            cur = m.uw(ENV + 2 * v)
            gap = (target - cur if s16(target) > s16(cur) else cur - target) & 0xFFFF
            if gap < rate:
                m.sw(ENV + 2 * v, target)
                m.sb(STAGE + v, m.ub(STAGE + v) + 1)
            elif s16(cur) < s16(target):
                m.sw(ENV + 2 * v, cur + rate)
            else:
                m.sw(ENV + 2 * v, cur - rate)
            changed = 1
        if c < 0x20 and m.ub(SPEED + c):
            m.sb(PHASE + v, m.ub(PHASE + v) + m.ub(SPEED + c))
            ph = s8(m.ub(PHASE + v))
            if ph > 0x3F or ph < -0x40:
                ph = s8(0x80 - ph)
            m.sw(VIB + 2 * v, s16(m.w(DEPTH + 2 * c) * ph) >> 4)
            changed = 1
        if changed or det:
            f = pitch(m, m.uw(KEY + 2 * v) + m.uw(BEND + 2 * c) + m.uw(ENV + 2 * v) + m.uw(VIB + 2 * v) + det)
            if m.ub(STAGE + v) > 1:
                f += 0x2000
            m.opl(0xA0 + v, f)
            m.opl(0xB0 + v, f >> 8)
