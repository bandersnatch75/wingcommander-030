#!/usr/bin/env python3
# Instruments of the cockpit (0x24bba, called at each turn of the flight loop, 0x6ee3) : choice of the
# target, random damage, gauges (fuel, energy of the guns, shields, armour), lights,
# radar, speeds, left and right screens (modes), cursor of the messages. Model of
# the original function by function, on the memory of the PC (pc.MemPC) ; checked by check_pc.py.
# docs/analysis.md, "Cockpit".
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import pilots as P  # noqa: E402
import wctext as T  # noqa: E402
from cockpit import (SCREEN, TEAM, X_SCR, F_215d3, F_221c4, byte, s8, s16, sound,  # noqa: E402
                     F_23dcc, F_21b55, F_21bac)

TYPE, PROF, CLASS = 0xBD1A, 0xB862, 0xBFF8
STATE = 0xCA56                       # 9 : destroyed
FLAG_BITS = 0x8D8E                   # blinkers / lights (bytes), 8CA8 : last state drawn
BUFFER = 0x9772                     # work string (numbers)


def div(a, b):
    """idiv : quotient truncated towards 0."""
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b >= 0) else -q


def rem(a, b):
    return a - div(a, b) * b


def cls(m):
    return 0x49DC + 0x6F * m.w(CLASS)


def itoa(m, v, dest=BUFFER):
    """0x32b1 (base 10, signed) : string at dest ; returns dest."""
    s = b"%d" % s16(v)
    m.d[dest:dest + len(s) + 1] = s + b"\0"
    return dest


def strcpy(m, dest, src):
    s = T.string_near(m, src) + b"\0"
    m.d[dest:dest + len(s)] = s


# --- choice of the target (0x240b1) -------------------------------------------------------------------
def F_23f78(m):
    """Candidates : objects 1 to 9 of type >= 0xC, not destroyed, seen, closer than 0x2EE0 (D240, BE58,
    count 6649) ; sorted by distance (0x2d245) ; returns 1 if one is an enemy."""
    enemy = 0
    m.sb(0x6649, 0)
    for i in range(1, 10):
        if m.w(TYPE + 2 * i) < 0xC or m.w(STATE + 2 * i) == 9 or m.w(X_SCR + 2 * i) == -0x7FFF:
            continue
        d = m.w(PROF + 2 * i) & 0xFFFF
        if d >= 0x2EE0:
            continue
        n = s8(m.b(0x6649))
        m.sb(0xD240 + n, i)
        m.sw(0xBE58 + 2 * n, d)
        m.sb(0x6649, n + 1)
        if m.w(TEAM + 2 * i) != m.w(TEAM):
            enemy = 1
    if s8(m.b(0x6649)) > 1:
        ia.F_2d245(m)
    return enemy


def F_24022(m):
    """T again (the right screen in the targetting) : the candidates (0x23f78), the one after the target
    (C284) in their list (looping ; the first if the target is not there) ; with an enemy among them, the
    friends (team of the player, BE94) skipped ; none : no target ; a new target : 6638 = -1."""
    old = s8(m.b(0xC284))
    enemy = F_23f78(m)
    n = s8(m.b(0x6649))
    if n == 0:
        m.sb(0xC284, 0xFF)
    else:
        k = 0
        while k < n and m.b(0xD240 + k) != m.b(0xC284):
            k += 1
        while True:
            k = (k + 1) % n
            t = m.b(0xD240 + k)
            m.sb(0xC284, t)
            if not enemy or m.w(TEAM + 2 * s8(t)) != m.w(TEAM):
                break
    if s8(m.b(0xC284)) != old:
        m.sw(0x6638, -1)


def F_2229e(m):
    sound(m, 0x60E, m.ds, 0, 0x7F, 0x64, 1, 1)


def F_240b1(m):
    """Target of the player (C284) : dropped if destroyed ; manual locking (6641) lost at random
    (damage 5, one frame in 8) ; else the closest of the enemies (sorted candidates)."""
    si = s8(m.b(0xC284))
    choose = 1
    if si != -1 and m.w(STATE + 2 * si) == 9:
        m.sb(0xC284, 0xFF)
        si = -1
    before = si
    if m.w(0x6641) != 0 and rem(m.w(0xC752), 8) == 0 and ia.F_222c0(m, 5):
        m.sw(0x6641, 0)
        F_2229e(m)
    if si != -1:
        if m.w(0x6641) == 0 and m.w(X_SCR + 2 * si) == -0x7FFF:
            pass
        elif m.w(0x6641) != 0:
            return
        elif m.w(TEAM + 2 * si) != m.w(TEAM):
            return
    if si == -1:
        m.sw(0x6641, 0)
    enemy = F_23f78(m)
    n = s8(m.b(0x6649))
    if n == 0:
        if m.w(0x6641) != 0:
            m.sb(0xC284, before)
        else:
            m.sb(0xC284, 0xFF)
    else:
        if (enemy == 0 and before != -1 and m.w(TEAM + 2 * before) == m.w(TEAM)
                and (m.w(0x6641) != 0 or m.w(X_SCR + 2 * si) != -0x7FFF)):
            m.sb(0xC284, before)
            choose = 0
        if choose:
            di = 0
            while di < n and m.w(TEAM + 2 * s8(m.b(0xD240 + di))) == m.w(TEAM):
                di += 1
            m.sb(0xC284, m.b(0xD240 + rem(di, n)))
    if s8(m.b(0xC284)) != before:
        if before != -1:
            if byte(m, 0xC284) == 0xFF or m.w(TEAM + 2 * before) != m.w(TEAM + 2 * si):
                m.sw(0x6641, 0)
        m.sw(0x6638, -1)


# --- random damage (0x2deda) --------------------------------------------------------------------------
def F_2de87(m, i, lim):
    """Repair of system i of the player : its damage (byte D24C + i) above lim : one level less, message of
    the left screen (format [0xD7D] with the system's name [0x94E + 2 i] : "<name> FIXD", colour [2E1A], 8
    blinks) ; returns 1, else 0."""
    if s8(m.b(0xD24C + i)) <= lim:
        return 0
    m.sb(0xD24C + i, m.b(0xD24C + i) - 1)
    import cockpit
    fmt = T.string_near(m, 0xD7D)        # (WC.EXE's : "%s FIXD" ; each %s the name, the other % as they
    text = fmt.replace(b"%s", T.string_near(m, m.w(0x94E + 2 * i)))[:79]   #  are, 79 characters at most)
    cockpit.F_2232d(m, text, m.b(0x2E1A), 8)
    return 1


def F_2deda(m, si):
    """si : register of the caller (0x6e29 : [8501] before the loop) ; byte [si - 0x2DB4] < 4 :
    one chance in 250 of a damage (system 2, or 0 with damage, or the fuel D22C)."""
    if s8(m.b((si - 0x2DB4) & 0xFFFF)) >= 4:
        return
    if ia.random(m, 0x1F4) >= 2:
        return
    r = ia.random(m, 2)
    if r == 0:
        F_2de87(m, 2, 1)
    elif r == 1:
        if F_2de87(m, 0, 2):
            ia.F_26ba5(m, 0, -1, 3)
    elif r == 2:
        if m.w(cls(m) + 0x10) - 3 < s8(m.b(0xD22C)):
            m.sb(0xD22C, m.b(0xD22C) - 1)


# --- gauges and lights --------------------------------------------------------------------------------
def F_21ce6(m, i, per):
    """Blinker i : period per in turns (C0B8) ; >= 20 : off ; 0 : toggles at each call."""
    per = s16(per)
    if per >= 0x14:
        m.sb(FLAG_BITS + i, 0)
    elif per == 0 or rem(m.w(0xC0B8), per) == 0:
        m.sb(FLAG_BITS + i, m.b(FLAG_BITS + i) ^ 1)


def F_21636(m, g, v):
    """Gauge g (table 443C + 0x80 ship_class + 0x10 g : kind, x0, y0, x1, y1, maximum, empty and
    full images) at v per cent : two images (block [9EF8]) at the same point, clipped by the descriptor
    A854 (A858..A85E) : empty part then full part ; kinds 0 / 1 vertical, 2 / 3 horizontal,
    1 and 3 reversed."""
    t = (s8(m.b(0xBFF4)) << 7) + (g << 4)
    w = lambda k: m.w(t + 0x443C + k)
    maxi = w(0xA)
    si = div(s16(v) * maxi, 100)
    x0 = w(2)
    m.sw(0xA858, x0)
    if x0 == -0x63:
        return
    m.sw(0xA85C, w(6))
    m.sw(0xA85A, w(4))
    m.sw(0xA85E, w(8))
    y0, x1o, y1o = w(4), w(6), w(8)
    im1, im2 = s8(m.b(t + 0x444A)), s8(m.b(t + 0x4448))
    kind = w(0)
    img = m.l(0x9EF8)
    if kind < 2:
        if kind == 1:
            si = s16(maxi - si)
            im1, im2 = im2, im1
        m.sw(0xA85E, m.w(0xA85E) - si)
        if m.w(0xA85E) >= m.w(0xA85A):
            P.tm_image(m, 0xA854, x0, y0, img, im2)
        m.sw(0xA85A, m.w(0xA85E) + 1)
        m.sw(0xA85E, y1o)
        if m.w(0xA85E) >= m.w(0xA85A):
            P.tm_image(m, 0xA854, x0, y0, img, im1)
    else:
        if kind == 3:
            si = s16(maxi - si)
            im1, im2 = im2, im1
        m.sw(0xA85C, m.w(0xA85C) - si)
        if m.w(0xA85C) >= m.w(0xA858):
            P.tm_image(m, 0xA854, x0, y0, img, im2)
        m.sw(0xA858, m.w(0xA85C) + 1)
        m.sw(0xA85C, x1o)
        if m.w(0xA85C) >= m.w(0xA858):
            P.tm_image(m, 0xA854, x0, y0, img, im1)


def ldiv(a, b):
    return div(ia.s32(a), ia.s32(b))


def F_21e3e(m):
    """Fuel (gauge 0, blinker 6) and energy of the guns (gauge 1) ; alarms : campaign."""
    c = cls(m)
    v = ldiv(ia.s32(m.l(0xBE6C) * 100), m.l(c + 0xC)) & 0xFFFF
    F_21ce6(m, 6, v)
    F_21636(m, 0, v)
    F_21636(m, 1, m.w(0xBE3A))
    alarm(m)


def alarm(m):
    """Alarm of the shields (campaign, end of 0x21e3e) : light 3, sound (8D98)."""
    if m.w(0x3077) == 0:
        if F_6f38(m) >= 3 and ia.m16(m.w(0xC430) + m.w(0xC432)) < 10:
            F_21ce6(m, 3, 2)
            if m.l(0x8D98) == 0 or rem(m.w(0xC0B8), 10) == 0:
                m.sl(0x8D98, sound(m, 0x616, m.ds, 0, 0x7F, 0x40, 1, 1))
        elif m.l(0x8D98) != 0:           # (sound stopped : 0x8494)
            m.display(0x8494, m.l(0x8D98) & 0xFFFF, (m.l(0x8D98) >> 16) & 0xFFFF, 1)
            m.sl(0x8D98, 0)
            m.sb(0x8D91, 0)


def F_6f38(m):
    """Damage level of the player (0 to 3) : engine (C17A x 5), structure (D22C x 30 / [+0x10] of
    the ship_class), armours (4 x (max - left) / max, x 2)."""
    c = cls(m)
    di = ia.m16(m.w(0xC17A) * 5 + div(ia.m16(s8(m.b(0xD22C)) * 30), m.w(c + 0x10)))
    dx = 0
    for k in range(4):
        mx = m.w(c + 0x5F + 2 * k)
        dx = ia.m16(dx + div(ia.m16(ia.m16(mx - m.w(0xC85E + 2 * k)) << 2), mx))
    di = ia.m16(di + ia.m16(dx << 1))
    return 0 if di < 5 else 1 if di < 0x28 else 2 if di < 0x46 else 3


def F_21f2b(m):
    """Shields and armour : gauges 2 to 7, blinkers 0 and 1, numbers (fields 4 and 5)."""
    c = cls(m)
    for g, a, k in ((2, 0xC85E, 0x5F), (3, 0xC860, 0x61), (4, 0xC862, 0x65), (5, 0xC864, 0x63)):
        F_21636(m, g, div(m.w(a) * 100, m.w(c + k)))
    for f, g, a, k, field in ((0, 6, 0xC430, 0x5B, 4), (1, 7, 0xC432, 0x5D, 5)):
        v = div(m.w(a) * 100, m.w(c + k))
        F_21ce6(m, f, v)
        F_21636(m, g, v)
        F_21889(m, field, itoa(m, m.w(a)))


def F_21bfa(m, i, r):                    # a ship of team 1 closer than r to i ?
    for s in range(10):
        if m.w(TYPE + 2 * s) >= 0xC and m.w(TEAM + 2 * s) == 1 \
                and ia.F_2840a(m, ia.pv(i), ia.pv(s), r):
            return 1
    return 0


def F_21c4e(m, f):
    """Autopilot allowed (light AUTO, 8D92) : not near the navigation point (8 000),
    no enemy closer than 16 000, no C362 ; f : refusal message (text 0x814, 0x821, 0x82C)."""
    if m.b(0xBD18) == 0:
        return 0
    si = 0
    if ia.F_27de1(m, 0, 0xD263 + 0x19 * m.b(0x660D)) < 0x1F40:
        si = 0x814
    elif F_21bfa(m, 0, 0x3E80):
        si = 0x821
    elif m.w(0xC362) != 0:
        si = 0x82C
    if f and si:                         # (refusal message at the bottom of the right screen)
        import cockpit
        cockpit.F_21b81(m, si, m.ds, m.b(0x2E19) & 0xFF, 3)
    return 0 if si else 1


def F_21d42(m):
    """Lights 0 to 6 : image (block [9EF8]) redrawn when the flag changes (8D8E / 8CA8) ;
    every 4 frames, 8D92 = navigation point reached (0x21c4e)."""
    if rem(m.w(0xC752), 4) == 0:
        m.sb(0x8D92, F_21c4e(m, 0))
    c = s8(m.b(0xBFF4))
    for i in range(7):
        if m.b(0x8CA8 + i) == m.b(FLAG_BITS + i):
            continue
        x = m.w(0x436A + 14 * c + 2 * i)
        y = m.w(0x43B0 + 14 * c + 2 * i)
        idx = s8(m.b((0x4419 if byte(m, FLAG_BITS + i) == 1 else 0x43F6) + 7 * c + i))
        P.tm_image(m, SCREEN, x, y, m.l(0x9EF8), idx)
        m.sb(0x8CA8 + i, m.b(FLAG_BITS + i))


def F_24217(m):
    """Light 2 (enemy missile locked on the player) and voice."""
    if ia.F_45589(m, 0):
        F_21ce6(m, 2, 1)
        music(m, 3, 1, -1)
    else:
        m.sb(0x8D90, 0)


def music(m, n, mode, arg):
    """0x7eeb : musical theme n (0x7d96, music driver : its state, DGROUP 7700-79FF, and the
    pieces loaded ; boundary : the Falcon has its music). Returns 1."""
    m.musics = getattr(m, "musics", []) + [(n, mode, arg)]
    return 1


# --- texts of the fields ------------------------------------------------------------------------------
def F_215e6(m, desc, x0, y0, x1, y1, col):
    """Filled rectangle (TM 11 on a copy of the descriptor), if it is not empty."""
    if x0 <= x1 and y0 <= y1:
        P.tm_fill(m, desc, col, clip=(x0, y0, x1, y1))


def F_21889(m, field, string):
    """Text field (table 8D48 + 8 field : context, x, y, end of the previous text ; x = -0x63 :
    absent) : text, then background (2E16) up to the end of the previous one."""
    t = 0x8D48 + 8 * field
    if m.w(t + 2) == -0x63:
        return
    c = m.w(t) & 0xFFFF
    T.F_d820(m, c)
    T.F_d83e(m, m.w(t + 4), m.w(t + 2))
    T.F_10990(m, T.string_near(m, string))
    y = m.w(t + 4)
    F_215e6(m, SCREEN, m.w(c + 2), y, m.w(t + 6), y + m.fw(T.font(m)) - 1, byte(m, 0x2E16))
    m.sw(t + 6, m.w(c + 2))


def F_21838(m, field, c):
    t = 0x8D48 + 8 * field
    m.sw(t, c)
    m.sw(t + 2, m.w(c + 2))
    m.sw(t + 4, m.w(c + 4))
    m.sw(t + 6, 0)


def F_221fa(m):
    """Speeds : setpoint (B9F6 >> 8) x 10 (field 2) and real |CAE2| x 10 (field 3)."""
    T.F_d820(m, 0x9EC4)
    v = s16((ia.s32(m.l(0xB9F6)) >> 8) * 10)
    F_21889(m, 2, itoa(m, v))
    L = ia.s32(m.t.length(m.vec(0xCAE2)))
    F_21889(m, 3, itoa(m, ia.fmul(L, 0xA00) >> 8))


# --- radar (0x231de) ------------------------------------------------------------------------------
PX, PY, SUB = 0x8CC8, 0x8CDE, 0x8D78   # points of the radar (x, y ; colour underneath), objects 1 to 10


def F_23013(m):
    """Points of the radar cleared (saved colour given back), mark of the navigation point given back."""
    c = m.w(0x77B)
    if c != -1:
        P.tm_point(m, SCREEN, m.w(PX + 2 * c), m.w(PY + 2 * c), m.w(SUB + 2 * c))
        m.sw(PX + 2 * c, 0)
    if m.w(0x8CDC) != 0:
        P.tm_restore(m, SCREEN, m.l(0x8CBE), m.w(0x8CDC),
                       m.w(0x8CF2), m.l(0xA84C), 2)
        m.sw(0x8CDC, 0)
    for i in range(9, 0, -1):
        if m.w(PX + 2 * i) != 0:
            P.tm_point(m, SCREEN, m.w(PX + 2 * i), m.w(PY + 2 * i), m.w(SUB + 2 * i))
            m.sw(PX + 2 * i, 0)
    m.sw(0x77B, -1)


def F_2314b(m, i):
    """Colour of the point of object i (or None) : fighter 2E1A enemy / 2E18 friend / 2E1C ; big
    ship 2E1D / 2E17 (ship_class 8) / 2E1F ; type 11 (missile) 2E19 if [C284 + i] = 0."""
    t = m.w(TYPE + 2 * i)
    e = m.w(TEAM + 2 * i)
    if t < 0xB:
        return None
    if t == 0xC:
        return byte(m, 0x2E1A if e == 1 else (0x2E18 if e == 0 else 0x2E1C))
    if t == 0xD:
        return byte(m, 0x2E1D if e == 1 else (0x2E17 if m.w(CLASS + 2 * i) == 8 else 0x2E1F))
    if m.b(0xC284 + i) == 0:
        return byte(m, 0x2E19)
    return None


def F_22ed7(m, i, az, el):
    """Radar point : x = az / 4 (|az| < 45) or az / 6, y = -el / 3, + centre ; bounded (table
    475C + 12 cockpit)."""
    t = 0x475C + 12 * s8(m.b(0xBFF4))
    x = div(az, 4) if abs(az) < 0x2D else div(az, 6)
    x = s16(x + m.w(t))
    y = s16(div(s16(-el), 3) + m.w(t + 2))
    x = max(min(x, m.w(t + 8)), m.w(t + 4))
    y = max(min(y, m.w(t + 0xA)), m.w(t + 6))
    m.sw(0x8CBA, x)
    m.sw(0x8CBC, y)
    m.sw(PX + 2 * i, x)
    m.sw(PY + 2 * i, y)


def F_231de(m):
    """Radar : objects 1 to 9 closer than 0xEA6000 (24.8), point in the colour of the object (the target
    77B blinks) ; mode 5 of screen 1 : mark of the navigation point (image 2 of [A84C])."""
    F_23013(m)
    c = s8(m.b(0xC284))
    m.sw(0x77B, c)
    if c != -1 and m.w(TYPE + 2 * c) < 0xC:
        m.sw(0x77B, -1)
    for i in range(1, 10):
        col = F_2314b(m, i)
        if col is None:
            continue
        L, az, el = ia._spherical(m, m.vec(0xCE9A + 12 * i))
        if L == 0:                       # (zero vector : the original's angles uninitialised ; here 0)
            az = el = 0
        if ia.s32(L) >= 0xEA6000:
            continue
        F_22ed7(m, i, az, el)
        m.sw(SUB + 2 * i, P.tm_read_point(m, SCREEN, m.w(0x8CBA), m.w(0x8CBC)))
        if i != m.w(0x77B):
            P.tm_point(m, SCREEN, m.w(0x8CBA), m.w(0x8CBC), col)
    if ia.F_22029(m, 1) == 5:            # chosen navigation point : image 2 of [A84C]
        import mission
        L, az, el = mission.F_230d2(m, 1)
        if L == 0:                       # (zero vector : the original's angles uninitialised ; here 0)
            az = el = 0
        F_22ed7(m, 0xA, az, el)
        P.tm_save(m, SCREEN, m.l(0x8CBE), m.w(0x8CBA), m.w(0x8CBC), m.l(0xA84C), 2)
        P.tm_image(m, SCREEN, m.w(0x8CBA), m.w(0x8CBC), m.l(0xA84C), 2)
    c = m.w(0x77B)
    if c != -1:
        col = F_2314b(m, c)
        if col is not None:
            on = rem(m.w(0xC0B8), 2) != 0
            if "INSTR_HALF" in _defs():  # (the 68030 : the radar one turn in two, its own phase : rb_phase)
                m.rb_phase = 0xFF if getattr(m, "rb_phase", 0) == 0 else 0
                on = m.rb_phase != 0
            col = col if on else byte(m, 0x2E16)
            P.tm_point(m, SCREEN, m.w(PX + 2 * c), m.w(PY + 2 * c), col)


# --- left and right screens (0x24a1f) -----------------------------------------------------------------
def F_23f12(m, i, n, col, msg, flag):
    """Screen i damaged : msg != -1 : its sound (record 0x516 + 8 msg, pan i), the noise (su_noise : n times, colour
    col), flag : the screen cleared again (0x2211a)."""
    if msg != -1:
        import cockpit
        cockpit.sound(m, 0x516 + 8 * msg, getattr(m, "ds", 0), 0, 0x7F, i, 0, 1)
    P.su_noise(m, 0x9F4A if i == 1 else 0x9F36, n, col)
    if flag:
        F_2211a(m, i)


def F_249ca(m, i):                       # screen i in mode 0 (damaged) : the noise, its sound (0x17)
    F_23f12(m, i, 1, byte(m, 0x2E1B), 0x17, 0)


def F_222fa(m, i, msg):
    """Screen i damaged, a mode asked (0x24c6d) : the noise and message msg (cockpit view only), then mode 0."""
    import radio
    if m.w(0x6624) == 0:
        F_23f12(m, i, 1, byte(m, 0x2E1B), msg, 0)
    radio.set_base(m, i, 0)


def F_2211a(m, i):
    """Screen i cleared (colour 2E16 ; mode 0 : the noise, 0x23f12) ; mode kept at CA46 + 2 i."""
    if ia.F_22029(m, i) == 0:
        F_23f12(m, i, 1, byte(m, 0x2E1B), 0x17, 0)
    else:
        P.tm_fill(m, 0x9F4A if i == 1 else 0x9F36, byte(m, 0x2E16))
    m.sw(0xCA46 + 2 * i, ia.F_22029(m, i))


def F_22178(m, i):
    change = 1 if ia.F_22029(m, i) != m.w(0xCA46 + 2 * i) else 0
    if change:
        F_2211a(m, i)
    return change


def F_25480(m):
    """Right screen, mode 3 : title (AUTO TARGETTING / LOCKED TARGET), name and distance of the
    target (field 1), its image (ship_class +0x6B : 4 parts, full if the protection is above
    half) and its shields (images of [A99E])."""
    T.F_7597(m, 0x9F24, m.w(0x9F4E), m.w(0x9F50), 0xA70, 2)
    if m.w(0x6641) != 0:
        T.F_10990(m, T.string_near(m, 0xA71), byte(m, 0x2E1A), 0xA78, byte(m, 0x2E22))
    else:
        T.F_10990(m, T.string_near(m, 0xA89), byte(m, 0x2E22), 0xA8E)
    c = s8(m.b(0xC284))
    if c != -1 and (m.w(TYPE + 2 * c) < 0xC or m.w(STATE + 2 * c) == 9):
        m.sb(0xC284, 0xFF)
        c = -1
    m.sb(0x663C, c)
    T.F_10990(m, T.string_near(m, 0xAA0))
    if c == -1:
        T.F_10990(m, T.string_near(m, 0xAA9))
        return
    di = 0x49DC + 0x6F * m.w(CLASS + 2 * c)
    v = s8(m.b(0xD1A2 + c))
    if 0 <= v <= 7:
        T.F_10990(m, T.string_near(m, 0xAAF), m.w(0x98CA + 2 * v) + 0xE)
    elif 9 <= v <= 12:
        T.F_10990(m, T.string_near(m, 0xAB3), m.w(0xACF + 2 * v))
    else:
        T.F_10990(m, T.string_near(m, 0xAB7), m.w(di))
    T.F_10990(m, T.string_near(m, 0xABB))
    F_21838(m, 1, 0x9F24)
    if m.w(X_SCR + 2 * c) == -0x7FFF:
        m.sb(0x663C, 0xFF)
        return
    x, y = s16(m.w(0x9F4E) + 0x25), s16(m.w(0x9F50) + 0x26)
    k = s16((3 - min(div(m.w(0xC432 + 4 * c) * 6, m.w(di + 0x5D)), 3)) * 2)
    if k < 6:
        P.tm_image(m, 0x9F4A, x, y, m.l(0xA99E), k)
    for si in range(4):
        clip = (s16(m.w(0xA50 + 8 * si) + x), s16(m.w(0xA52 + 8 * si) + y),
                s16(m.w(0xA54 + 8 * si) + x), s16(m.w(0xA56 + 8 * si) + y))
        full = 0 if m.w(0xC85E + 8 * c + 2 * si) > (m.w(di + 0x5F + 2 * si) >> 1) else 1
        P.tm_image(m, 0x9F4A, x, y, m.l(di + 0x6B), full, clip=clip)
    P.tm_image(m, 0x9F4A, x, y, m.l(di + 0x6B), 2)
    k = s16((3 - min(div(m.w(0xC430 + 4 * c) * 6, m.w(di + 0x5B)), 3)) * 2)
    if k < 6:
        P.tm_image(m, 0x9F4A, x, y, m.l(0xA99E), k + 1)


def F_2575d(m):
    """Right screen, mode 3, at each turn : redrawn (0x25480) if the target has changed or one frame
    in 8 ; distance (field 1 : TOO FAR beyond 30000, ----- m outside the view) ; end of the
    blinking of the locking ; the target destroyed : C284 = -1, redrawn at the next image."""
    si = s8(m.b(0xC284))
    if m.w(STATE + 2 * si) == 9:            # target destroyed : no more target, the screen redrawn
        m.sb(0xC284, 0xFF)                    #  (0x221a9 (1)), mode kept
        m.sw(0xCA46 + 2, 0)
        return
    if si != -1 and m.w(TYPE + 2 * si) < 0xC:
        m.sb(0xC284, 0xFF)
        si = -1
    if s8(m.b(0x663C)) != si or rem(m.w(0xC752), 8) == 0:
        F_2211a(m, 1)
        F_25480(m)
    if si == -1:
        return
    if m.w(X_SCR + 2 * si) != -0x7FFF:
        d = m.w(PROF + 2 * si) & 0xFFFF
        if d > 0x7530:
            strcpy(m, BUFFER, 0xAC5)
        else:
            itoa(m, d)
            n = len(T.string_near(m, BUFFER))
            strcpy(m, BUFFER + n, 0xACD)
    else:
        strcpy(m, BUFFER, 0xAD0)
    F_21889(m, 1, BUFFER)
    if m.w(0x6638) == 0:
        if m.w(0x663F) == 1:
            m.sw(0x663F, 0)
    elif m.w(0x6636) != 0:
        F_215e6(m, 0x9F4A, m.w(0x9F4E), s16(m.w(0x9F54) - 6), m.w(0x9F52), m.w(0x9F54),
                byte(m, 0x2E16))
        m.sw(0x6636, 0)


def F_24a1f_left(m):
    """Left screen of 0x24a1f (screens_left)."""
    T.F_d820(m, 0x9F02)
    new = F_22178(m, 0)
    mode = ia.F_22029(m, 0)
    if mode == 1:
        if new:
            F_225d3(m)
    elif mode == 2:                          # D : the damage report
        if new:
            F_25100(m)
        else:
            F_2523f(m)
    elif mode == 0:                          # damaged : the noise
        F_249ca(m, 0)
    # (mode 8 : the original's "INFO DISPLAY", 0x439b0 : set by its debugging keys, B6 : never on the Falcon)
    if ia.F_22029(m, 0) == 0:
        m.sl(0x8D2B, 0)
    else:
        F_21b55(m, 0x8D20)


def F_24a1f(m):
    """Screens of the cockpit (0 : left, context 9F02 ; 1 : right, 9F24) according to their mode (0x22029) :
    at a change of mode, cleared and drawn ; else update."""
    F_24a1f_left(m)
    T.F_d820(m, 0x9F24)
    new = F_22178(m, 1)
    mode = ia.F_22029(m, 1)
    if mode == 3:
        if new:
            F_25480(m)
        else:
            F_2575d(m)
    elif mode == 5:
        if new:
            F_2288d(m)
        else:
            F_22e95(m)
    elif mode == 4:                          # the radio (radio.py)
        import radio
        if new:
            radio.F_25e36(m)
        else:
            radio.F_25dc4(m)
    elif mode == 0:                          # damaged : the noise
        F_249ca(m, 1)
    elif mode == 6:                          # the face of the radio message
        import cockpit
        cockpit.F_2486d(m)
    m1 = ia.F_22029(m, 1)
    if m1 in (0, 6):
        m.sl(0x8D3A, 0)
    else:
        F_21b55(m, 0x8D2F)
    if m.w(0x3077) and m.l(0xA88C) != 0:
        F_2435d(m)


# --- navigation screen (mode 5 of the right screen) ---------------------------------------------------
def F_22848(m, n):
    """Name of navigation point n : NONE (beyond the table), UNKNOWN (text starting with '?'
    and point not seen yet), else [D25F] (near pointer)."""
    if m.b(0xBD18) <= n:
        return 0x87D
    if byte(m, m.w(0xD261 + 0x19 * n)) == 0x3F and not _nav_flags(m, n, 4):
        return 0x882
    return m.w(0xD25F + 0x19 * n) & 0xFFFF


def F_227e5(m):
    """Distance to the point (field 0) : "n km" (C686 > 0) or CALCULATING ; 775 = C686."""
    c = ia.s32(m.l(0xC686))
    if c > 0:
        t = b"%d km" % c
        m.d[BUFFER:BUFFER + len(t) + 1] = t + b"\0"
        F_21889(m, 0, BUFFER)
    else:
        F_21889(m, 0, 0x86D)
    m.sl(0x775, m.l(0xC686))


def F_2288d(m):
    """Right screen, mode 5 : COMP NAVIGATION, destination, distance (field 0), (N)ew Objective."""
    T.F_7597(m, 0x9F24, m.w(0x9F4E), m.w(0x9F50), 0x88A, 2)
    T.F_10990(m, T.string_near(m, 0x89A), F_22848(m, m.b(0x660D)))
    T.F_10990(m, T.string_near(m, 0x8AD))
    F_21838(m, 0, 0x9F24)
    T.F_10990(m, T.string_near(m, 0x8B8))
    F_227e5(m)


def F_22e38(m, n):
    """Point n is a lost ship : types 2, 3 (record +0x26 not zero), 4 (+0x26 = 3)."""
    r = 0x19 * n
    e = m.b(0x6EA6 + 0x2A * m.b(0xD25D + r))
    t = m.w(0xD25B + r)
    if t in (2, 3):
        return 1 if e != 0 else 0
    return 1 if t == 4 and e == 3 else 0


def F_22e95(m):
    """Update of the navigation screen : chosen point followed (0x22d87), distance redrawn
    when it changes."""
    if F_22e38(m, m.b(0x660D)):
        F_22a5f(m)
        m.sw(0xCA46 + 2, 0)                     # (0x221a9 (1))
    else:
        F_22d87(m, m.b(0x660D))
    if m.l(0x775) != m.l(0xC686):
        F_227e5(m)


# --- cursor of the messages and miscellaneous ---------------------------------------------------------
def F_247fe(m, si):
    """A crack of the cockpit (a hit of more than 1 ; si : 0-3 at random) : once each (8CB2 + 2 si), in the
    cockpit's view of the campaign (6624 = 0, 3077 = 0) : 8D8C = si ; without its animation (763 : with EMS)
    : the cracks drawn at once (0x245c7) ; else, none animating : its place (7B8 / 7BA + 0x10 cockpit + 4 si :
    8D3E, 8D40), the animation from its start (767 = 0x7FFF)."""
    if m.w(0x6624) != 0 or m.w(0x3077) != 0 or m.w(0x8CB2 + 2 * si) != 0:
        return
    m.sw(0x8CB2 + 2 * si, 1)
    m.sw(0x8D8C, si)
    if m.l(0x763) == 0:
        F_245c7(m)
        return
    if F_215d3(m):
        return
    t = (s8(m.b(0xBFF4)) << 4) + 4 * si
    m.sw(0x8D3E, m.w(0x7B8 + t))
    m.sw(0x8D40, m.w(0x7BA + t))
    m.sw(0x767, 0x7FFF)


def F_24660(m):
    """Frame 3 of the crack's animation : the crack (image 8D8C of block 4 of the cockpit's file) drawn at
    8D3E / 8D40 on the screen, and in the hands' buffer 9F14 (with them : A88C ; minus A982 / A984) ; the block
    freed."""
    if m.l(0x75B) == 0:
        m.sl(0x75B, m.boundary(0x72DB, s8(m.b(0x9D64)), 4, 0))
    P.tm_image(m, SCREEN, m.w(0x8D3E), m.w(0x8D40), m.l(0x75B), m.w(0x8D8C))
    if m.l(0xA88C) != 0:
        P.tm_image(m, 0x9F14, s16(m.w(0x8D3E) - m.w(0xA982)), s16(m.w(0x8D40) - m.w(0xA984)),
                   m.l(0x75B), m.w(0x8D8C))
    m.boundary(0x70C4, 0x75B, 0)


def F_2472c(m):
    """The crack's animation (75F, 763..767 ; 0x247fe) : 8 images ; its sound at the first ; at the third the
    crack drawn (0x24660) ; over : the animation's block freed (the next cracks : at once, 0x245c7)."""
    if m.w(0x767) == 0x7FFF:
        m.sw(0x767, 0)
    if not F_215d3(m):
        if m.l(0x763) != 0:
            m.boundary(0x70C4, 0x763, 0)
        return
    if m.w(0x767) == 0:
        sound(m, 0x5EE, m.ds, 0, 0x7F, div(s16(m.w(0x8D3E) * 2), 5), 3, 1)
    m.sw(0x767, m.w(0x767) + 1)
    if m.w(0x767) == 3:
        F_24660(m)
    if F_215d3(m) and m.l(0x763) != 0 and m.l(0x75F) != 0:
        P.tm_save(m, SCREEN, m.l(0x75F), m.w(0x8D3E), m.w(0x8D40),
                    m.l(0x763), m.w(0x767))
        P.tm_image(m, SCREEN, m.w(0x8D3E), m.w(0x8D40), m.l(0x763), m.w(0x767))
        m.sb(0x712, 0xFF)


def F_2498d(m, k, msg):
    """Radio message msg of ship k, shown (0x26230) if the right screen is not in mode 4,
    outside TrainSim and launch, cockpit view, no message in progress."""
    if ia.F_22029(m, 1) != 4 and m.w(0x3077) == 0 and m.w(0xAC) == 0 and m.w(0x6624) == 0 \
            and not F_221c4(m):
        import cockpit
        cockpit.F_26230(m, k, msg)


def F_2449b(m):
    """Communications (campaign) : waiting radio messages (D236 + k) said ; rarely (1 in
    5 000), an enemy in combat (modes 4, 6 ; named pilot, or 1 time in 5) prepares one (2, 3)."""
    if m.w(0xAC) != 0 or m.w(0x3077) != 0:
        return
    k = 1
    while not F_221c4(m) and k <= 9:
        if m.w(TYPE + 2 * k) >= 0xC and m.b(0xD236 + k) != -1:
            F_2498d(m, k, m.b(0xD236 + k))
            m.sb(0xD236 + k, -1)
        k += 1
    if ia.random(m, 0x1388) <= 0x1386:
        return
    k = 1
    while m.w(0xB04) == -1 and k <= 9:
        if m.w(TYPE + 2 * k) >= 0xC and m.w(TEAM + 2 * k) == 1 and m.w(0xCDE2 + 2 * k) in (6, 4) \
                and (m.b(0xD1A2 + k) != -1 or ia.random(m, 100) < 0x14):
            m.sb(0xD236 + k, ia.random(m, 2) + 2)
            return
        k += 1


def F_224e6(m):
    """Weapon leaving on the weapons screen (76D : image in [A864], -1 : nothing) : background freed (TM 8,
    buffer 769), the image goes up (or down : type 0x21) by 76E pixels (growing), background saved and
    image drawn if screen 0 is in mode 1 ; end when it leaves the area (9F3C - 10, 9F40)."""
    if byte(m, 0x76D) == 0xFF:
        return
    see = 1 if m.w(0x6624) == 0 and ia.F_22029(m, 0) == 1 else 0
    if m.b(0x76F) != 0:
        P.tm_restore(m, 0x9F36, m.l(0x769), m.w(0x8CC2),
                       m.w(0x8CC4), m.l(0xA864), s8(m.b(0x76D)))
    if not (s16(m.w(0x9F3C) - 10) < m.w(0x8CC4) < m.w(0x9F40)):
        m.sb(0x76D, 0xFF)
        return
    d = s8(m.b(0x76E))
    m.sw(0x8CC4, m.w(0x8CC4) + (d if m.w(0x8D9E) == 0x21 else -d))
    m.sb(0x76E, m.b(0x76E) + 1)
    if see:
        P.tm_save(m, 0x9F36, m.l(0x769), m.w(0x8CC2), m.w(0x8CC4),
                    m.l(0xA864), s8(m.b(0x76D)))
        P.tm_image(m, 0x9F36, m.w(0x8CC2), m.w(0x8CC4), m.l(0xA864), s8(m.b(0x76D)))
    m.sb(0x76F, see)


def F_249ea(m):
    """Campaign : the ship of the first record of type 8 (8CF4 : the carrier) lost, and no more
    enemy closer than 30 000 to the player : end of the flight (AE = 3)."""
    if m.w(0x3077) != 0:
        return
    if m.b(0x6EA6 + 0x2A * m.w(0x8CF4)) == 3 and not ia.F_45afa(m, 0, 0x7530):
        m.sw(0xAE, 3)


# --- the pilot's hands (docs/analysis.md "The pilot's hands") --------------------------------------------
# The original : with EMS only (7680 : 0x3fee5 loads PILOTANM.VGA block 3 at A88C, list 2D40) ; the Falcon : always
# (hands_load, at the cockpit). Buffers A96E (the drawing) and 9F14 (the cockpit under the hands) : on the PC
# 0xcc2f / 0xdc35 on its heap ; here segments HAND_SEGS, lines of 320 (table 830C), the same in the 68030.
HAND_SEGS = (0xB000, 0xB400)


def hands_load(m):                       # (the EMS list 2D5E : the hands, the cracks' animation)
    if m.l(0xA88C) == 0:
        m.sl(0xA88C, m.boundary(0x72DB, 2, 3, 0))
    if m.l(0x763) == 0:
        m.sl(0x763, m.boundary(0x72DB, 8, 5, 0))


def F_3f20f(m):
    """Cockpit with the hands : A97E = the screen's descriptor clipped to the rectangle of the class
    (4798 + 8 c -> A982) ; buffers A96E and 9F14 of its size, filled with 2E16."""
    m.d[0xA97E:0xA98E] = m.d[0x9EA2:0x9EB2]
    c = s8(m.b(0xBFF4))
    for k in range(4):
        m.sw(0xA982 + 2 * k, m.w(0x4798 + 8 * c + 2 * k))
    w = s16(m.w(0x479C + 8 * c) - m.w(0x4798 + 8 * c))
    h = s16(m.w(0x479E + 8 * c) - m.w(0x479A + 8 * c))
    for desc, seg in zip((0xA96E, 0x9F14), HAND_SEGS):
        for k, v in enumerate((seg, 0x830C, 0, 0, w, h, 0, seg)):
            m.sw(desc + 2 * k, v)
        P.tm_fill(m, desc, byte(m, 0x2E16))


def F_24250(m):
    """8D46 = the hands' image from the stick : yaw (C3AC / 2) > 0 : min(8 + y, 12), < 0 : min(4 - y, 8) ; else
    pitch (C3AA / 2) > 0 : min(12 + p, 16), < 0 : min(-p, 4) ; else 0."""
    y, p = int(s16(m.w(0xC3AC)) / 2), int(s16(m.w(0xC3AA)) / 2)
    if y > 0:
        v = min(y + 8, 12)
    elif y < 0:
        v = min(4 - y, 8)
    elif p > 0:
        v = min(p + 0xC, 0x10)
    elif p < 0:
        v = min(-p, 4)
    else:
        v = 0
    m.sb(0x8D46, v)


def F_242b7(m):
    """The hands drawn : the cockpit under them (9F14) into A96E, image 8D46 of [A88C] at the hands' place
    (47C0 + 4 c, relative to A982), image 0x11 offset by (717 + 4 x 8D46), A96E to the screen (A97E) ; 712 = 8D46."""
    c = s8(m.b(0xBFF4))
    x = s16(m.w(0x47C0 + 4 * c) - m.w(0xA982))
    y = s16(m.w(0x47C2 + 4 * c) - m.w(0xA984))
    P.tm_copy(m, 0x9F14, 0xA96E)
    i = s8(m.b(0x8D46))
    P.tm_image(m, 0xA96E, x, y, m.l(0xA88C), i)
    P.tm_image(m, 0xA96E, s16(x + m.w(0x717 + 4 * i)), s16(y + m.w(0x719 + 4 * i)), m.l(0xA88C), 0x11)
    P.tm_copy(m, 0xA96E, 0xA97E)
    m.sb(0x712, m.b(0x8D46))


def F_243cc(m):
    """Each step : the hands redrawn if their image changes."""
    if m.l(0xA88C) != 0:
        F_24250(m)
        if m.b(0x8D46) != m.b(0x712):
            F_242b7(m)


def F_243eb(m):
    """Start of the stage : the cockpit under the hands kept (A97E -> 9F14), the hands drawn."""
    if m.l(0xA88C) != 0:
        m.sb(0x712, 0xFF)
        P.tm_copy(m, 0xA97E, 0x9F14)
        F_243cc(m)


def F_2435d(m):
    """TrainSim : the right screen's part inside the hands' rectangle copied into the kept cockpit (9F14) ;
    the rectangle (7A8 : A97E with x 9F4E to A986, y A984 to 9F54) made once."""
    t = bytearray(m.d[0x9F14:0x9F24])
    if m.w(0x7AC) == 0:
        m.d[0x7A8:0x7B8] = m.d[0xA97E:0xA98E]
        m.sw(0x7AC, m.w(0x9F4E))
        m.sw(0x7B0, m.w(0xA986))
        m.sw(0x7AE, m.w(0xA984))
        m.sw(0x7B2, m.w(0x9F54))
    struct.pack_into("<h", t, 4, s16(m.w(0x7AC) - m.w(0xA982)))
    struct.pack_into("<h", t, 10, s16(m.w(0x7B2) - m.w(0xA984)))
    saved = bytes(m.d[0x9F14:0x9F24])
    m.d[0x9F14:0x9F24] = t
    P.tm_copy(m, 0x7A8, 0x9F14)
    m.d[0x9F14:0x9F24] = saved


# --- navigation points (0x22d87 : one per turn) -------------------------------------------------------
def _nav_flags(m, n, bit):                # 0x22766 (4), 0x22789 (1), 0x227ac (2) : flags D25E
    return 1 if m.b(0xD25E + 0x19 * n) & bit == bit else 0


def F_227cf(m, n, bit):
    m.sb(0xD25E + 0x19 * n, m.b(0xD25E + 0x19 * n) | bit)


def F_22d18(m, n, d, j):
    """Point n seen (flag 4) closer than 16 000, if its ship j (if there is one) is on the screen."""
    if not _nav_flags(m, n, 4) and d < 0x3E80 and (j == -1 or m.o(ia.SCREEN_X, j) != -0x7FFF):
        F_227cf(m, n, 4)


def F_22d4f(m, n, d):
    """Arrival at point n : closer than 6 000 (types 3, 4 : ships) or 1 500."""
    if (0x1770 if m.w(0xD25B + 0x19 * n) in (3, 4) else 0x5DC) > d:
        F_22bb7(m, n, 0)


def F_22b64(m):
    """A ship 0-9 in flight (type >= 12) in mode 10 (AE4C) whose point (C8AE) is not beyond
    the current point of the list (C684)."""
    for si in range(10):
        if m.w(TYPE + 2 * si) >= 0xC and m.w(0xAE4C + 2 * si) == 0xA \
                and m.b(0xC8AE + si) <= m.b(0xC684):
            return 1
    return 0


def F_22b9c(m):
    return 1 if m.w(0xAE4C) == 1 or F_22b64(m) else 0


def F_22a5f(m):
    """Next point of the list (C684 + 1) ; after three turns of the list without a valid point :
    back to the first one (C684 = 0, 660D = C462). Returns 1 if a point was found."""
    import mission
    si = 0
    while si < 3:
        if mission.F_229d5(m, m.b(0xC684) + 1):
            break
        if m.b(0xC684) == 0:
            si += 1
    if si >= 3:
        m.sb(0xC684, 0)
        m.sb(0x660D, m.b(0xC462))
    return 1 if si < 3 else 0


def F_22ab4(m):
    """Objective reached : first point of the list (C462) neither to skip nor already visited ; at the end
    of the list : the first one, then the next valid one (0x22a5f) ; right screen to redraw."""
    import mission
    mission.F_229d5(m, 0)
    while True:
        if mission.F_229d5(m, m.b(0xC684)) and not _nav_flags(m, m.b(0xC462 + m.b(0xC684)), 1):
            break
        m.sb(0xC684, m.b(0xC684) + 1)
        if m.b(0xC684) >= m.b(0xBD18) or m.b(0xC462 + m.b(0xC684)) == -1:
            break
    if m.b(0xC684) >= m.b(0xBD18) or m.b(0xC462 + m.b(0xC684)) == -1:
        mission.F_229d5(m, 0)
        F_22a5f(m)
    m.sw(0xCA46 + 2, 0)                     # (0x221a9 (1))


def F_22bb7(m, n, force):
    """Arrival at point n. Chosen point (660D) : "Objective Reached" (or "Already Visited"), next
    objective (0x22ab4) ; unless a ship of the group (D3E6) is waiting (0x22b9c) and the point has another
    one : "Wait for <class>" (type 1 : nothing if its ship 0x6EA6 is in state 1). Point of another
    type than 1, not chosen or reached : visited (flag 1) ; radio message 6 of its ship
    if it belongs to the group and was not yet visited."""
    r = 0x19 * n
    t = m.w(0xD25B + r)
    c = m.w(0xD3E6)
    di = ia.F_45353(m, m.w(0xD3E6))
    other = 1 if m.b(0x660D) != n else 0
    cont = 0
    if m.b(0x660D) == n:
        if force or not F_22b9c(m) or di == -1 or m.b(0xD25D + r) == m.w(0xD3E6):
            msg = 0x8E6 if _nav_flags(m, n, 1) else 0x8F6
            F_21bac(m, msg, m.ds, byte(m, 0x2E19), 4)
            other = cont = 1
        elif not (t == 1 and m.b(0x6EA6 + 0x2A * c) == 1):
            name = T.string_near(m, m.w(0x49DC + 0x6F * m.w(CLASS + 2 * di)))
            t_ = b"Wait for " + name + b"\0"
            a = m.w(0x779) & 0xFFFF
            m.d[a:a + len(t_)] = t_
            F_21bac(m, m.w(0x779), m.ds, byte(m, 0x2E19), 4)
    if t != 1 and other:
        if not _nav_flags(m, n, 1) and di != -1 and m.b(0xD25D + r) == m.w(0xD3E6) \
                and m.w(CLASS + 2 * di) != 8:
            ia.F_24410(m, di, 6)
        F_227cf(m, n, 1)
    if cont:
        F_22ab4(m)


def F_22d87(m, n):
    """Navigation point n (one per turn, C0B8 modulo BD18) : position (0x22b25), seen, arrived."""
    import mission
    j = mission.F_22b25(m, n)
    if _nav_flags(m, n, 4) and _nav_flags(m, n, 1) and m.b(0x660D) != n:
        return
    v = [ia.s32(b - a) for a, b in zip(m.vec(ia.pv(0)), m.vec(0xD263 + 0x19 * n))]
    d = ia.en_word(m.t.length(v))
    F_22d18(m, n, d, j)
    if mission.F_22fc2(m, n):
        if j != -1:
            F_22d4f(m, n, d)
    elif m.b(0x689A + 0x4D * m.b(0xD25D + 0x19 * n)) >= 1:
        F_22d4f(m, n, d)


def F_24bba_logic(m, si=0):
    """Turn without a frame (VOL.PRG : catching up) : from 0x24bba, only what changes the state of the game :
    target (0x240b1), damage (0x2deda), navigation points (0x22d87), and in the cockpit view :
    alarm, distance of the radar (0x230d2), following of the chosen point (mode 5 of the right screen already
    shown : 0x22d87), light AUTO (0x21c4e), communications (0x2449b) ; end of mission (0x249ea).
    (A change of mode of the right screen during a turn without a frame is only seen at the next
    drawn turn.)"""
    F_240b1(m)
    F_2deda(m, si)
    n = m.b(0xBD18)
    if n != 0:
        F_22d87(m, rem(m.w(0xC0B8), n))
    if m.w(0x6624) == 0:
        alarm(m)
        right_logic(m)
        if rem(m.w(0xC752), 4) == 0:
            m.sb(0x8D92, F_21c4e(m, 0))
        F_2449b(m)
    F_249ea(m)


def right_logic(m):
    """The right screen's part of a turn without a frame : following of the chosen point (mode 5), distance
    of the radar, the radio's menu, the face."""
    if ia.F_22029(m, 1) == 5:
        import mission
        mission.F_230d2(m, 1)
        if m.w(0xCA48) == 5:
            if F_22e38(m, m.b(0x660D)):
                F_22a5f(m)
                m.sw(0xCA46 + 2, 0)
            else:
                F_22d87(m, m.b(0x660D))
    if ia.F_22029(m, 1) == 4 and m.w(0xCA48) == 4:   # (the radio's menu refreshed)
        import radio
        radio.F_25dc4(m)
    if ia.F_22029(m, 1) == 6:            # (the face : its random draw, its end)
        import cockpit
        cockpit.F_2486d(m)


def _defs():
    """DEFS of aff68 (NAME or NAME=value) : the 68030's pacing of the instruments (INSTR_HALF, INSTR_EVERY,
    RIGHT_EVERY)."""
    d = {}
    for x in __import__("os").environ.get("DEFS", "").split(","):
        if x:
            k, _, v = x.partition("=")
            d[k] = int(v) if v else 1
    return d


def F_24a1f_part(m):
    """screens_part (-DRIGHT_EVERY=n) : the right screen drawn one instruments' frame in n ; the others : the
    left screen, right_logic, the hands."""
    m.rs_phase = getattr(m, "rs_phase", 0) + 1
    if m.rs_phase >= _defs()["RIGHT_EVERY"]:
        m.rs_phase = 0
        F_24a1f(m)
        return
    F_24a1f_left(m)
    right_logic(m)
    if m.w(0x3077) and m.l(0xA88C) != 0:
        F_2435d(m)


def F_24bba(m, si=0):
    """Instruments, at each turn of the flight loop (0x6ee3) ; DEFS INSTR_HALF (aff68 : instr_half set) : one
    drawn frame in two (INSTR_EVERY : in n), the others F_24bba_logic."""
    d = _defs()
    if "INSTR_HALF" in d:
        ph = getattr(m, "ih_phase", 0)
        if "INSTR_EVERY" in d:
            ph += 1
            draw = ph >= d["INSTR_EVERY"]
            if draw:
                ph = 0
        else:
            ph = 0xFF if ph == 0 else 0
            draw = ph != 0
        m.ih_phase = ph
        if not draw:
            return F_24bba_logic(m, si)
    F_240b1(m)
    F_2deda(m, si)
    n = m.b(0xBD18)
    if n != 0:
        F_22d87(m, rem(m.w(0xC0B8), n))
    if m.w(0x6624) == 0:
        F_23dcc(m)                       # (0x246e6)
        F_21e3e(m)
        F_24217(m)
        F_231de(m)
        F_221fa(m)
        if "RIGHT_EVERY" in d and "INSTR_HALF" in d:
            F_24a1f_part(m)
        else:
            F_24a1f(m)
        F_243cc(m)
        F_21f2b(m)
        F_21d42(m)
        F_2472c(m)
        F_2449b(m)
    F_224e6(m)
    F_249ea(m)


# --- weapons screen (mode 1 of screen 0) --------------------------------------------------------------
def F_225d3(m):
    """Left screen, mode 1 : title (0x83F, centred), line, chosen weapon (6632 : ship_class +0 of
    the weapon, or 0x770) and gun (6630 : 0x770 if -1, 0x84E if 0x80), silhouette of the ship of the
    player (image 0 of [A864] at 8DE6 / 8DE8) and its weapons (image 2 (type - 0x18) + loaded + 1, at
    6452 / 6454 + 4 x slot)."""
    di = 0xC472
    si = di + 5 * m.w(0x6632) + 1
    F_2211a(m, 0)
    T.F_7597(m, 0x9F02, m.w(0x9F3A), m.w(0x9F3C), 0x83F, 2)
    y = s16(m.w(0x9F3C) + 5)
    P.tm_line(m, 0x9F36, s16(m.w(0x9F3A) + 2), y, s16(m.w(0x9F3E) - 2), y, byte(m, 0x2E1C))
    a = 0x770 if m.w(0x6632) == -1 else m.w(0x49DC + 0x6F * m.w(si))
    c = m.w(0x6630)
    b = 0x770 if c == -1 else (0x84E if c == 0x80 else m.w(0x49DC + 0x6F * c))
    T.F_10990(m, T.string_near(m, 0x858), a)
    T.F_10990(m, T.string_near(m, 0x864), b)
    k = s8(m.b(0xBFF4))
    m.sw(0x8DE6, m.w(0x9F3A) + m.w(0x64CE + 4 * k))
    m.sw(0x8DE8, m.w(0x9F3C) + m.w(0x64D0 + 4 * k))
    P.tm_image(m, 0x9F36, m.w(0x8DE6), m.w(0x8DE8), m.l(0xA864), 0)
    si = di + 1
    n = 0
    while s8(m.b(di)) > n:
        idx = s16((m.w(si) - 0x18) * 2 + s8(m.b(si + 4)) + 1)
        e = m.w(si + 2)
        P.tm_image(m, 0x9F36, s16(m.w(0x8DE6) + m.w(0x6452 + 4 * e)),
                   s16(m.w(0x8DE8) + m.w(0x6454 + 4 * e)), m.l(0xA864), idx)
        n += 1
        si += 5


# --- damage report (mode 2 of screen 0, key D) ----------------------------------------------------------
DAMAGE = 0xD24C                          # damage of the player's 9 systems (0 : none ; 1 to 4 : Light... Destroyed)


def _damaged(m):
    return sum(1 for k in range(9) if s8(m.b(DAMAGE + k)) >= 1)


def F_25100(m):
    """Left screen, mode 2 : the systems damaged counted (8DF7) ; title "DAMAGE REPORT" (0x9EC, centred), line ;
    none : "NO INTERNAL / DAMAGE" (0x9FA) from y0 + 0x14 ; else the silhouette of the ship (image 0 of [A864] at
    8DE6 / 8DE8, like the weapons), the cycle started (8DF2 = 1, 8DEA = 1), "%d Unit%c Damaged" at the bottom of
    the screen (0x2232d, colour 2E1C, blinking -1)."""
    m.sw(0x8DF4, 0)
    n = _damaged(m)
    m.sb(0x8DF7, n)
    F_2211a(m, 0)
    T.F_7597(m, 0x9F02, m.w(0x9F3A), m.w(0x9F3C), 0x9EC, 2)
    y = s16(m.w(0x9F3C) + 6)
    P.tm_line(m, 0x9F36, s16(m.w(0x9F3A) + 2), y, s16(m.w(0x9F3E) - 2), y, byte(m, 0x2E1C))
    if n == 0:
        T.F_7597(m, 0x9F02, m.w(0x9F3A), s16(m.w(0x9F3C) + 0x14), 0x9FA, 2)
        return
    k = s8(m.b(0xBFF4))
    m.sw(0x8DE6, m.w(0x9F3A) + m.w(0x64CE + 4 * k))
    m.sw(0x8DE8, m.w(0x9F3C) + m.w(0x64D0 + 4 * k))
    P.tm_image(m, 0x9F36, m.w(0x8DE6), m.w(0x8DE8), m.l(0xA864), 0)
    m.sw(0x8DF2, 1)
    m.sw(0x8DEA, 1)
    import cockpit
    cockpit.F_2232d(m, b"%d Unit%c Damaged" % (n, 0x20 if n == 1 else 0x73), byte(m, 0x2E1C), -1)


def F_2523f(m):
    """Left screen, mode 2, the next images : the count changed : redrawn (0x221a9(0)) ; else, each 0x19 images
    (8DF2), the next damaged system (8DF0, looping) : "%s\nDamage: %s" (its name [94E + 2 k], its level [969 + 2
    level] ; 8DA0) centred from (x0 + 1, y0 + 7), its part of the silhouette (image [960 + k] of [A864] at
    8DE6 / 8DE8 + [92A + 4 k] : 8DEC / 8DEE ; the screen under it kept in [926]), a line from (x0 + 0x24, y0 +
    0x16) to it (colour 0xA9) ; 2 images later all of it rubbed out (the part given back, the text and the line
    in 2E16) ; 8DEA alternates."""
    old = s8(m.b(0x8DF7))
    n = _damaged(m)
    m.sb(0x8DF7, n)
    if n != old:
        import radio
        radio.F_221a9(m, 0)
        return
    if n == 0:
        return
    m.sw(0x8DF2, m.w(0x8DF2) - 1)
    if s16(m.w(0x8DF2)) > 0:
        return
    x0, y0 = m.w(0x9F3A), m.w(0x9F3C)
    if m.w(0x8DEA) == 1:
        m.sw(0x8DF2, 0x19)
        k, lvl = s8(m.b(0x8DF0)), 0
        for _ in range(9):
            k += 1
            if k >= 9:
                k = 0
            lvl = s8(m.b(DAMAGE + k))
            if lvl >= 1:
                m.sb(0x8DF0, k)
                break
        sy = s8(m.b(0x8DF0))
        t = b"%s\nDamage: %s\0" % (T.string_near(m, m.w(0x94E + 2 * sy)), T.string_near(m, m.w(0x969 + 2 * lvl)))
        m.d[0x8DA0:0x8DA0 + len(t)] = t
        T.F_7597(m, 0x9F02, s16(x0 + 1), s16(y0 + 7), 0x8DA0, 2)
        m.sb(0x8DF6, m.b(0x960 + sy))
        m.sw(0x8DEC, m.w(0x92A + 4 * sy) + m.w(0x8DE6))
        m.sw(0x8DEE, m.w(0x92C + 4 * sy) + m.w(0x8DE8))
        P.tm_save(m, 0x9F36, m.l(0x926), m.w(0x8DEC), m.w(0x8DEE), m.l(0xA864), s8(m.b(0x8DF6)))
        P.tm_line(m, 0x9F36, s16(x0 + 0x24), s16(y0 + 0x16), m.w(0x8DEC), m.w(0x8DEE), 0xA9)
        P.tm_image(m, 0x9F36, m.w(0x8DEC), m.w(0x8DEE), m.l(0xA864), s8(m.b(0x8DF6)))
    else:
        P.tm_restore(m, 0x9F36, m.l(0x926), m.w(0x8DEC), m.w(0x8DEE), m.l(0xA864), s8(m.b(0x8DF6)))
        m.sb(0x9F0C, m.b(0x2E16))
        T.F_7597(m, 0x9F02, s16(x0 + 1), s16(y0 + 7), 0x8DA0, 2)
        m.sb(0x9F0C, m.b(0x2E1C))
        P.tm_line(m, 0x9F36, s16(x0 + 0x24), s16(y0 + 0x16), m.w(0x8DEC), m.w(0x8DEE), byte(m, 0x2E16))
        m.sw(0x8DF2, 2)
    m.sw(0x8DEA, 0 if m.w(0x8DEA) else 1)


# --- cockpit at the start of a stage (0x3ea73) --------------------------------------------------------
def F_3e9f7(m):
    """Colours of the lights (B9 to BE) and of the background of the view (index [2E25] : blue 8) from 2E00
    (TM entry 5 : registers of the DAC, low bytes of the words r, g, b)."""
    c = bytes(m.d[0x2E00:0x2E06])
    for si in range(6):
        a = 0xA868 + 6 * si
        m.d[a:a + 6] = c
        _dac(m, 0xB9 + si, a)
    m.d[0x9EFC:0x9F02] = c
    m.sw(0x9F00, 8)
    _dac(m, byte(m, 0x2E25), 0x9EFC)


def _dac(m, i, a):
    for k in range(3):
        m.dac[(3 * i + k) % 768] = m.b(a + 2 * k) & 0x3F


def F_245c7(m):
    """Four fixed lights (8CB2 + 2 i = 1 : image i of block 4 of the cockpit's file, place
    07B8 / 07BA + 0x10 cockpit + 4 i) ; the block is loaded then freed."""
    if m.l(0x75B) == 0:
        m.sl(0x75B, m.boundary(0x72DB, s8(m.b(0x9D64)), 4, 0))
    k = s8(m.b(0xBFF4))
    for i in range(4):
        if m.w(0x8CB2 + 2 * i) == 1:
            t = (k << 4) + 4 * i
            P.tm_image(m, SCREEN, m.w(0x7B8 + t), m.w(0x7BA + t), m.l(0x75B), i)
    m.boundary(0x70C4, 0x75B, 0)


def F_3ea73(m, v):
    """View v of the cockpit (at the start of the stage : v = 0, front view ; 4 : full screen, auto
    pilot) : screen cleared (2E16), image of the
    cockpit (block 0 of file [9D64] = ship_class + 0x11, or image kept at 9D66), colours,
    lights, left and right screens redrawn, radar ; geometry of the view (0x87c1), its
    buffer (allocated : 0x5386)."""
    import boundaries
    if F_221c4(m):
        import cockpit
        cockpit.F_26004(m)
    if byte(m, 0x3BEE) == v:
        if m.w(0xA812) != 0:
            P.tm_fill(m, 0xA812, byte(m, 0x2E25))
        else:
            F_5386(m)
        return
    if m.w(0xA812) != 0:                     # 0x5363 : buffer of the view freed
        m.boundary(0xE101, 0xA812)
    saved = bytes(m.d[0x9EA2:0x9EB2])
    for k, val in enumerate((0, 0, 0x13F, 0xC7)):
        m.sw(0x9EA6 + 2 * k, val)
    P.tm_fill(m, 0xA83C, byte(m, 0x2E16))
    m.sb(0x3BEE, v)
    m.sb(0x9D64, m.b(0xBFF4) + 0x11)
    if v in (4, 6, 7):                       # full screen (4 : 320 x 128 at y = 24, frame 2E06 ;
        if v == 4 and m.w(0x2E06) == 1 or v == 7:   #  6 : 320 x 200, geometry 5 ; 7 : ejection
            k, b = (0x9D7A, 7) if v == 7 else (0x9D76, 6)   #  pod, COCKPIT.VGA block 7,
            if m.l(k) != 0:                  #  geometry 0 of its table, 9EB2)
                P.tm_image(m, SCREEN, 0, 0, m.l(k), 0)
            else:
                p = m.boundary(0x72DB, 8, b, 0)
                P.tm_image(m, SCREEN, 0, 0, p, 0)
                m.boundary(0x10612, p)
        boundaries.F_87c1(m, {4: 4, 6: 5, 7: 0}[v])
        m.sw(0xC2, 1)
        for k, val in enumerate((0, 0, m.w(0x3BE0) - 1, m.w(0x3BE2) - 1)):
            m.sw(0xA816 + 2 * k, val)
        F_5386(m)
        m.d[0x9EA2:0x9EB2] = saved
        return
    if v not in (0, 1, 2, 3):                # (5 : like 4 without its frame, geometry 4 ; beyond 7 :
        if v == 5:                           #  nothing ; never)
            boundaries.F_87c1(m, 4)
            m.sw(0xC2, 1)
            for k, val in enumerate((0, 0, m.w(0x3BE0) - 1, m.w(0x3BE2) - 1)):
                m.sw(0xA816 + 2 * k, val)
            F_5386(m)
        m.d[0x9EA2:0x9EB2] = saved
        return
    if m.l(0x9D66 + 4 * v) != 0:             # image 0 of block v of the cockpit's file (kept at
        P.tm_image(m, SCREEN, 0, 0, m.l(0x9D66 + 4 * v), 0)    #  9D66 + 4 v, else loaded)
    else:
        p = m.boundary(0x72DB, s8(m.b(0x9D64)), v, 0)
        P.tm_image(m, SCREEN, 0, 0, p, 0)
        m.boundary(0x10612, p)
    if v != 0:                               # side and rear views : the image and the geometry only
        boundaries.F_87c1(m, v)
        m.sw(0xC2, 1)
        for k, val in enumerate((0, 0, m.w(0x3BE0) - 1, m.w(0x3BE2) - 1)):
            m.sw(0xA816 + 2 * k, val)
        F_5386(m)
        m.d[0x9EA2:0x9EB2] = saved
        return
    F_3e9f7(m)
    F_245c7(m)
    for i in range(7):                       # 0x21ccb
        m.sb(0x8CA8 + i, 0)
        m.sb(FLAG_BITS + i, 0)
    m.sw(0xCA46, 0)                          # 0x221a9 (0), (1) : screens to redraw
    m.sw(0xCA48, 0)
    F_24a1f(m)
    F_23013(m)
    F_243eb(m)
    boundaries.F_87c1(m, 0)
    m.sw(0xC2, 1)
    for k, val in enumerate((0, 0, m.w(0x3BE0) - 1, m.w(0x3BE2) - 1)):
        m.sw(0xA816 + 2 * k, val)
    F_5386(m)
    m.d[0x9EA2:0x9EB2] = saved


def F_5386(m):
    """Buffer of the view allocated (0xdc35) and filled with the background, if it does not exist."""
    if m.w(0xC2) != 0 and m.w(0xA812) == 0:
        if m.boundary(0xDC35, 0xA812, byte(m, 0x2E25), 0x20) & 0xFFFF == 0:
            raise ia.NotModelled("memoire insuffisante (0x61bd)")
