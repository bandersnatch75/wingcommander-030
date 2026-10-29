#!/usr/bin/env python3
# Navigation map (overlay 0x31940 of WC.EXE) : the briefing's (scene 4 : 0x32c84 -> 0x32a62),
# the same as in flight (navmap). Buffer 9ED6 (260 x 156) : frame and stars (COCKPIT.VGA block 2), asteroid
# and mine areas of the waves, navigation points (symbol according to the type, table 1118), the
# player, names placed without overlapping (0x31fae), text panel on the right. Model checked to the
# pixel against the original : check_map.py. docs/analysis.md, "Navigation map".
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import mission  # noqa: E402
import pilots as P  # noqa: E402
import wctext as T  # noqa: E402

BUFFER = 0x9ED6                  # descriptor of the buffer of the map
CTX_NAMES, CTX_PANEL = 0x9692, 0x96A4   # text contexts : names (font 2), panel (font 1)
BOXES, NAMES = 0x95F2, 0x96B6    # occupied rectangles (x0, y0, x1, y1) ; names (x, y, colour, text)
N_BOXES, N_NAMES = 0x1182, 0x1180
SCALE, CX, CY = 0x1116, 0x95C6, 0x95C8
FILE_COCKPIT = 8                 # COCKPIT.VGA (block 2 : frame of the map)


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def div(a, b):                   # idiv (truncation towards 0)
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b >= 0) else -q


def _text(m, fmt, *args):
    """0x31940 (without the first two arguments) : printf into the buffer of the context, then paragraph."""
    c = T.ctx(m)
    m.sw(c + 0xE, m.w(c + 0xC))
    T._write(m, fmt, args, T._output_buffer(m))
    T.paragraph(m, (m.ds << 16) | (m.w(c + 0xC) & 0xFFFF))


def F_31940(m, align, col, fmt, *args):
    c = T.ctx(m)
    m.sb(c + 0xA, col)
    m.sb(c + 0x10, align)
    _text(m, fmt if isinstance(fmt, bytes) else T.string_near(m, fmt), *args)


# --- coordinates of the map ---------------------------------------------------------------------------
def F_319c3(m, x, y):
    """Point (x, y) of the map (centre 95C6 / 95C8, scale 1116) -> buffer : x / e + 0x4B, 0x43 - y / e."""
    e = m.w(SCALE)
    return s16(div(s16(x - m.w(CX)), e) + 0x4B), s16(0x43 - div(s16(y - m.w(CY)), e))


def F_319f2(m, X, Z):
    """Position (x, z : longs) -> (X / 100) >> 8, (Z / 100) >> 8 ; scaled if 1114."""
    x = s16(div(X, 100) >> 8)
    y = s16(div(Z, 100) >> 8)
    if m.w(0x1114):
        x, y = F_319c3(m, x, y)
    return x, y


def _extend(m, x, y):                   # 0x31a4b
    m.sw(0x95EE, min(m.w(0x95EE), x))
    m.sw(0x95EA, max(m.w(0x95EA), x))
    m.sw(0x95F0, min(m.w(0x95F0), y))
    m.sw(0x95EC, max(m.w(0x95EC), y))


def F_31ac5(m):
    """Extent of the points (and of the player), centre and scale of the map (150 x 135 with a margin of 50 %,
    100 if zero) ; positions of the ship points taken on the ship in flight."""
    m.sw(0x1114, 0)
    for a in (0x95EE, 0x95EA):
        m.sw(a, m.w(0xD256))
    for a in (0x95F0, 0x95EC):
        m.sw(a, m.w(0xD258))
    for n in range(m.b(0xBD18)):
        r = 0x19 * n
        if mission.F_22fc2(m, n):
            j = ia.F_45353(m, m.b(0xD25D + r))
            if j != -1:
                m.svec(0xD263 + r, m.vec(ia.pv(j)))
        x, y = F_319f2(m, ia.s32(m.l(0xD263 + r)), ia.s32(m.l(0xD26B + r)))
        m.sw(0xD256 + r, x)
        m.sw(0xD258 + r, y)
        _extend(m, m.w(0xD256 + r), m.w(0xD258 + r))
    _extend(m, *F_319f2(m, ia.s32(m.l(ia.pv(0))), ia.s32(m.l(ia.pv(0) + 8))))
    dx = s16(m.w(0x95EA) - m.w(0x95EE))
    dy = s16(m.w(0x95EC) - m.w(0x95F0))
    m.sw(CX, s16(m.w(0x95EE) + div(dx, 2)))
    m.sw(CY, s16(m.w(0x95F0) + div(dy, 2)))
    e = max(div(s16(dx + div(dx, 2)), 0x96), div(s16(dy + div(dy, 2)), 0x87))
    m.sw(SCALE, e if e != 0 else 0x64)
    m.sw(0x1114, 1)


# --- occupied places, names ---------------------------------------------------------------------------
def _box(m, k):
    a = BOXES + 8 * k
    return m.w(a), m.w(a + 2), m.w(a + 4), m.w(a + 6)


def F_31e2c(m, x, y, w, h):
    return 1 if x > 0 and y > 0 and s16(x + w) < 0x96 and s16(y + h) < 0x87 else 0


def F_31e5a(m, x, y, w, h):
    """Free place : inside the map, no point of any occupied rectangle."""
    si = F_31e2c(m, x, y, w, h)
    if si != 1:
        return si
    k = 0
    while k < m.w(N_BOXES) and si:
        x0, y0, x1, y1 = _box(m, k)
        xx = x
        while s16(x + w) > xx and si:
            yy = y
            while s16(y + h) > yy and si:
                si = 0 if (x0 <= xx <= x1 and y0 <= yy <= y1) else 1
                yy += 1
            xx += 1
        k += 1
    return si


def F_31eec(m, x, y, w, h):
    a = BOXES + 8 * m.w(N_BOXES)
    m.sw(a, x)
    m.sw(a + 2, y)
    m.sw(a + 4, s16(x + w))
    m.sw(a + 6, s16(y + h))
    m.sw(N_BOXES, m.w(N_BOXES) + 1)


def F_31f4a(m, x, y, w, force):
    if F_31e5a(m, x, y, w, 6) or (force and F_31e2c(m, x, y, w, 6)):
        a = NAMES + 8 * m.w(N_NAMES)
        m.sw(a, x)
        m.sw(a + 2, y)
        return 1
    return 0


def F_31fae(m, x, y, col, s):
    """Name s near (x, y) : to the right, below, to the left, below (aligned), above, further and further
    away (12 tries ; at the last one, place even if occupied) ; occupied rectangle added."""
    di = s16(len(T.string_near(m, s)) * 4 + 2)
    a = NAMES + 8 * m.w(N_NAMES)
    m.sw(a + 4, col)
    m.sw(a + 6, s)
    si = -1
    while True:
        si += 1
        f = 1 if si == 0xC else 0
        if F_31f4a(m, s16(x + si + 4), y, di, 0) \
                or F_31f4a(m, s16(x - div(di, 2)), s16(y + si + 5), di, f) \
                or F_31f4a(m, s16(x - di - 3 - si), y, di, f) \
                or F_31f4a(m, x, s16(y + si + 5), di, f) \
                or F_31f4a(m, s16(x - div(di, 2)), s16(y - 9 - si), di, f) \
                or si == 0xC:
            break
    F_31eec(m, m.w(a), m.w(a + 2), di, 6)
    m.sw(N_NAMES, m.w(N_NAMES) + 1)


def F_320ef(m, x, y, col, s, n, ship):
    """Name of point n, unless a previous point carries the same ship."""
    if ship != -1:
        for k in range(n):
            if m.b(0xD25D + 0x19 * k) == ship:
                return
    F_31fae(m, x, y, col, s)


def F_321ca(m):
    """Names drawn (current context : 0x10990 "%X%Y%F%s")."""
    for k in range(m.w(N_NAMES)):
        a = NAMES + 8 * k
        T.F_10990(m, T.string_near(m, 0x11A8), m.w(a), m.w(a + 2), m.w(a + 4), m.w(a + 6))


# --- symbols ------------------------------------------------------------------------------------------
def _occupy(m, x, y, r, aye):
    if aye and r < 5:
        F_31eec(m, s16(x - r), s16(y - r), 2 * r + 1, 2 * r + 1)


def F_32219(m, x, y, r, full, col, aye):
    """Circle (ellipse r x r 7 / 8 : entry 19 ; filled : entry 20, outside the model)."""
    if full:
        raise ia.NonModelise("ellipse pleine (TM 0x441f)")
    P.tm_ellipse(m, m.w(CTX_NAMES) & 0xFFFF, x, y, r, div(r * 7, 8), col)
    _occupy(m, x, y, r, aye)


def F_322c9(m, x, y, r, col, aye):
    """Square : 4 points (r = 0) or outline (x +- r, y +- r)."""
    d = m.w(CTX_NAMES) & 0xFFFF
    if r == 0:
        for xx, yy in ((x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)):
            P.tm_point(m, d, xx, yy, col)
    else:
        P.tm_frame(m, d, s16(x - r), s16(y - r), s16(x + r), s16(y + r), col)
    _occupy(m, x, y, r, aye)


def F_323e5(m, x, y, r, col, aye):
    """Triangle (point upwards)."""
    d = m.w(CTX_NAMES) & 0xFFFF
    P.tm_line(m, d, x, s16(y - r), s16(x + r), s16(y + r), col)
    P.tm_line(m, d, s16(x + r), s16(y + r), s16(x - r), s16(y + r), col)
    P.tm_line(m, d, s16(x - r), s16(y + r), x, s16(y - r), col)
    _occupy(m, x, y, r, aye)


def F_3242f(m, x, y, r, col, aye):
    """Cross (two diagonals)."""
    d = m.w(CTX_NAMES) & 0xFFFF
    P.tm_line(m, d, s16(x - r), s16(y - r), s16(x + r), s16(y + r), col)
    P.tm_line(m, d, s16(x - r), s16(y + r), s16(x + r), s16(y - r), col)
    _occupy(m, x, y, r, aye)


SYMBOLS = {1: F_322c9, 2: F_32219, 3: F_323e5, 4: F_3242f}


def F_324af(m, x0, y0, x1, y1):
    """Clipping of the buffer (0x2357e)."""
    for k, v in enumerate((x0, y0, x1, y1)):
        m.sw(BUFFER + 4 + 2 * k, v)


def F_324cc(m, a, b, r, c1, c2, s):
    """Area (asteroids, mines) of a wave : point a + b, circle of radius r / (100 x scale), name."""
    v = [ia.s32(p + q) for p, q in zip(a, b)]
    r = s16(div(r, m.w(SCALE) * 100))         # (0x31999 : 32-bit product)
    x, y = F_319f2(m, v[0], v[2])
    F_32219(m, x, y, r, 0, c1, 1)
    F_31fae(m, x, y, c2, s)


def F_3253b(m, col, aye):
    """Player : a point offset from the origin of the clipping, then the square of 4 points."""
    x, y = F_319f2(m, ia.s32(m.l(ia.pv(0))), ia.s32(m.l(ia.pv(0) + 8)))
    d = m.w(CTX_NAMES) & 0xFFFF
    x, y = s16(x + m.w(d + 4)), s16(y + m.w(d + 6))
    P.tm_point(m, d, x, y, col)
    F_322c9(m, x, y, 0, col, aye)


def F_3259c(m, player):
    """Map : frame and stars (image 0 of [117C] at (1, 1)), names (font 2), areas of the waves,
    navigation points (symbol of the type ; point of a ship lost or destroyed, already seen (2), to
    skip : not), the player (if asked), the names."""
    import cockpit
    F_324af(m, 1, 1, 0x99, 0x8A)
    P.tm_image(m, BUFFER, 1, 1, m.l(0x117C), 0)
    F_324af(m, 2, 2, 0x98, 0x89)
    m.sw(CTX_NAMES, BUFFER)
    m.sw(CTX_NAMES + 0xC, 0xA8A6)
    cockpit.F_74e5(m, CTX_NAMES, 2, m.b(0x2E1C) & 0xFF, 0xFF)
    m.sb(CTX_NAMES + 0x10, 0)
    T.F_d820(m, CTX_NAMES)
    m.sw(N_NAMES, 0)
    m.sw(N_BOXES, 0)
    F_31ac5(m)
    f = 0x687C
    while m.b(f + 0x1E) != 0:
        for k in range(10):
            pp = m.w(f + 0x39 + 2 * k)
            if pp == -1:
                continue
            p = 0x6E80 + 0x2A * pp
            t = m.w(p)
            if t not in (0x16, 0x17):
                continue
            name, c = (0x11B1, 0x2E24) if t == 0x16 else (0x11BB, 0x2E1A)
            F_324cc(m, m.vec(f + 0x1F), m.vec(p + 9), m.w(p + 0x1C), m.b(c) & 0xFF, m.b(c) & 0xFF, name)
        f += 0x4D
    for n in range(m.b(0xBD18)):
        r = 0x19 * n
        if mission.F_22fc2(m, n):
            if m.b(0x6EA6 + 0x2A * m.b(0xD25D + r)) != 0:
                continue
            if _flags(m, n, 2):
                continue
        x, y = F_319c3(m, m.w(0xD256 + r), m.w(0xD258 + r))
        if mission.F_228ee(m, n):
            continue
        si = 0x1118 + 0xA * m.w(0xD25B + r)
        if not _flags(m, n, 1):
            P.tm_point(m, BUFFER, x, y, m.b(m.w(si + 4) & 0xFFFF) & 0xFF)
        shape = m.w(si)
        if shape in SYMBOLS:
            SYMBOLS[shape](m, x, y, m.w(si + 2), m.b(m.w(si + 6) & 0xFFFF) & 0xFF, 1)
        col = m.b(0x2E19) & 0xFF if m.b(0x660D) == n else m.b(m.w(si + 8) & 0xFFFF) & 0xFF
        m.sw(0x95CA + 2 * n, m.w(N_NAMES))
        import instruments
        F_320ef(m, x, y, col, instruments.F_22848(m, n), n, m.b(0xD25D + r))
    if player:
        F_3253b(m, m.b(0x2E17) & 0xFF, 1)
        x, y = F_319f2(m, ia.s32(m.l(ia.pv(0))), ia.s32(m.l(ia.pv(0) + 8)))
        F_31fae(m, x, y, m.b(0x2E20) & 0xFF, (m.w(0xC240) + 0xE) & 0xFFFF)
    F_321ca(m)
    F_324af(m, 0, 0, 0x103, 0x9B)


def _flags(m, n, bit):
    return 1 if m.b(0xD25E + 0x19 * n) & bit == bit else 0


def F_32a29(m, n):
    """Note of point n (text D261 ; leading '?' : without it)."""
    p = m.w(0xD261 + 0x19 * n) & 0xFFFF
    return p + 1 if m.d[p] == 0x3F else p


def F_32a62(m, title, player):
    """Full map in the buffer : background 2E16, panel on the right (clipping 0x9B-0x103 ; font 1 : title,
    sector, system, wing, order, notes of the chosen point), map (0x3259c)."""
    import cockpit
    P.tm_fill(m, BUFFER, m.b(0x2E16) & 0xFF)
    F_324af(m, 0x9B, 2, 0x103, 0x9B)
    m.sw(CTX_PANEL, BUFFER)
    m.sw(CTX_PANEL + 0xC, 0xA8A6)
    cockpit.F_74e5(m, CTX_PANEL, 1, m.b(0x2E1C) & 0xFF, m.b(0x2E16) & 0xFF)
    m.sb(CTX_PANEL + 0x10, 0)
    m.sw(CTX_PANEL + 2, 0)
    m.sw(CTX_PANEL + 4, 0)
    T.F_d820(m, CTX_PANEL)
    c = m.b(0x2E22) & 0xFF
    F_31940(m, 0, c, 0x1250)
    F_31940(m, 2, c, 0x1252, title)
    F_31940(m, 0, c, 0x1257, 0x1184)
    F_31940(m, 0, c, 0x1263, 0x9574)
    F_31940(m, 2, c, 0x1270, 0x959C)
    F_31940(m, 2, c, 0x1278, m.w(0x1192 + 2 * m.w(0x6E86 + 0x2A * m.w(0x9560))))
    F_31940(m, 2, c, 0x1280)
    F_31940(m, 0, c, 0x1288, F_32a29(m, m.b(0x660D)))
    if player:
        raise ia.NonModelise("navigation map in flight (0x329d3)")
    F_3259c(m, player)
