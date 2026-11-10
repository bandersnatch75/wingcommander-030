#!/usr/bin/env python3
# Preparation of a TrainSim mission (docs/analysis.md, "Preparation of a mission") : model of the
# functions of the original, same names (F_xxxxx) and same conventions as ia.py (Mem : DGROUP
# little-endian). Checked by check_ia.py -p (hooks placed before the click on the opponent).
# Outside the model (boundaries, writes recorded then replayed like the displays) : loading and
# release of the blocks of the files (0x72db, 0x10612), images of the classes and of the cockpit (0x307f9,
# 0x3eeda, 0x3f587, 0x3e96f, 0x3f068).
import struct
from pathlib import Path

import ia
import flight
from ia import m16, s32, ldiv
from container import blocks

GAMEDAT = Path(__file__).resolve().parents[2] / "orig/gog/GAMEDAT"
_BLOCKS = {}


def block(name, n):
    """Block n (decompressed) of file name of GAMEDAT (the player's copy)."""
    name = name.upper()
    if name not in _BLOCKS:
        _BLOCKS[name] = [b[3] for b in blocks((GAMEDAT / name).read_bytes())]
    return _BLOCKS[name][n]


def string(m, a):
    s = bytearray()
    while m.d[a & 0xFFFF]:
        s.append(m.d[a & 0xFFFF])
        a += 1
    return s.decode("latin-1")


FILE_PCSHIP_V05 = 73

def cockpit_file(cls):
    """File number for cockpit class cls (class + 0x11 ; class 5 : FILE_PCSHIP_V05)."""
    return FILE_PCSHIP_V05 if cls == 5 else cls + 0x11


def fname(m, n):
    """Name of file n : table of the files (DGROUP, [8A54] + 16 n : name, then disk...)."""
    return string(m, m.w(0x8A54) + 16 * n)


def F_3601a(m, a, b):
    """Data of mission b of series a, read from the missions file (name in DGROUP,
    number at 1E6E + 2 x [9D90] : MODULE.000...) : record (955C, 0x18), 16 waves (687C, 0x4D
    each), 9156 (0x400), 32 pilots (6E80, 0x2A each), 959C (0x28), 9574 (0x28, per series)."""
    name = fname(m, m.w(0x1E6E + 2 * m.w(0x9D90)))
    for k, (off, n, dest) in enumerate((
            ((4 * a + b) * 0x18, 0x18, 0x955C),
            ((64 * a + 16 * b) * 0x4D, 0x4D0, 0x687C),
            ((a << 12) + (b << 10), 0x400, 0x9156),
            ((128 * a + 32 * b) * 0x2A, 0x540, 0x6E80),
            ((4 * a + b) * 0x28, 0x28, 0x959C),
            (a * 0x28, 0x28, 0x9574))):
        m.display(0x72DB)              # (loading of block k)
        d = block(name, k)[off:off + n]
        m.d[dest:dest + n] = d
        m.display(0x10612)             # (release)


def F_3f51e(m, a):
    """Objects reset (0x286e6, 0 to 63) and variables of the flight ; images (outside the model)."""
    if m.w(0x2E12) == 1:
        return
    m.sw(0x2E12, 1)
    m.sb(0x3BEE, -1)
    for i in range(0x40):
        ia.F_286e6(m, i)
    m.sw(0xC752, 0)
    m.sw(0xC0B8, 0)
    m.sw(0x3BCE, 0)
    m.sw(0x6643, 0)
    m.sw(0x6626, -1)
    m.sw(0x662A, -1)
    m.sw(0x662E, -1)
    for k in range(4):
        m.sb(0xC13A + 0xD * k, -1)
    m.display(0x3EEDA, a)
    m.display(0x3F587)


def F_46068(m, p):
    """Wave of the mission containing pilot record p : the first active one (byte +0x1E =
    1), else the active wave preceding the first one that contains it ; -1 if none."""
    prem = -1
    for v in range(16):
        f = 0x687C + 0x4D * v
        for k in range(10):
            if m.w(f + 0x39 + 2 * k) == p:
                if m.b(f + 0x1E) == 1:
                    return v
                if prem == -1:
                    prem = v
    if prem == -1:
        return -1
    v = prem
    while m.b(0x687C + 0x4D * v + 0x1E) > 1:
        v -= 1
    return v


def F_319f2(m, ax, ay, x, z):           # point of the map (x / 100 / 256, z / 100 / 256)
    m.sw(ax, m16(ldiv(x, 100) >> 8))
    m.sw(ay, m16(ldiv(z, 100) >> 8))
    if m.w(0x1114):                       # (the map's scale, 0x319c3 : 1114 cleared before the only call)
        import navmap
        x, y = navmap.F_319c3(m, m.w(ax), m.w(ay))
        m.sw(ax, x)
        m.sw(ay, y)


def F_31c3e(m):
    """Navigation points of the mission (records of 0x40 bytes at 9156, end : -1) -> table of
    0x19 bytes at D256 (x, y of the map, type, index, pointers, position) ; selectable
    points at C462 ; choice of the first one (0x229d5)."""
    m.sw(0x1114, 0)                      # 0x3198e(0)
    m.sb(0xBD18, 0)
    si, di = 0, 0x9156
    loc = [0, 0, 0]
    bp6 = 0
    while m.w(di) != -1:
        t = m.w(di)
        p = m.w(di + 2)
        n = m.b(0xBD18)
        r = 0x19 * n
        m.sb(0xD25E + r, 0)
        if 0 <= t <= 4:
            if t == 0:
                loc = m.vec(0x689B + 0x4D * p)
                bp6 = 0x687C + 0x4D * p
            else:
                f = 0x6E80 + 0x2A * p
                bp6 = m.w(0x49DC + 0x6F * m.w(f))
                loc = [s32(u + v) for u, v in zip(m.vec(0x689B + 0x4D * m.b(f + 8)), m.vec(f + 9))]
            m.sb(0xC462 + si, n)
            si += 1
        m.sw(0xD25B + r, t)
        m.sb(0xD25D + r, m.b(di + 2))
        m.sw(0xD261 + r, di + 4)
        m.svec(0xD263 + r, loc)
        F_319f2(m, 0xD256 + r, 0xD258 + r, loc[0], loc[2])
        m.sw(0xD25F + r, bp6)
        m.sb(0xBD18, m.b(0xBD18) + 1)
        di += 0x40
    m.sb(0xC462 + si, -1)
    m.sw(0xD25B + 0x19 * m.b(0xBD18), -1)
    m.sb(0xC684, 0)
    m.sb(0x660D, 0)
    if m.b(0xBD18):
        while not F_229d5(m, m.b(0xC684)):         # (first selectable point)
            m.sb(0xC684, m.b(0xC684) + 1)


def F_30627(m):
    """Ships of the mission : the player (record 9560), then the records 9562.. (8) whose
    pilot is available and wave active ; navigation points ; 8CF4 = first record of
    type 8."""
    for a in (0xC27E, 0x9D94, 0x9E16, 0x9E12, 0x9E42, 0x9E2C):
        m.sw(a, 0)
    di = m.w(0x9560)
    f = 0x6E80 + 0x2A * di
    m.sw(0xC242, m.w(f))
    m.display(0x307F9, m.w(0xC242), 0)  # (images of the player's ship_class)
    ia.F_2cacc(m, 0, m.w(0xC242), -1)
    m.sb(f + 8, m.b(0x955C))
    if m.w(0x3077) == 0 and m.w(0xC0) != -1:
        m.sb(f + 8, m.b(0xC0))
    ia.F_314aa(m, 0, di, -1)
    for k in range(9):
        m.sb(0xD24C + k, 0)
    m.sw(0xD92, 1)
    m.sw(0x662C, -1)
    for k in range(8):
        p = m.w(0x9562 + 2 * k)
        if p == -1:
            continue
        v = m.w(0x6E80 + 0x2A * p + 0x20)
        if not ia.F_30538(m, v):
            continue
        if F_46068(m, p) != -1:
            continue
        ia.F_3166d(m, p, m.w(0x955C))
        if m.w(0x662C) == -1 and 4 < v < 14:
            m.sw(0x662C, m.w(0x6607))
    m.sw(0xD92, 0)
    F_31c3e(m)
    n = 0
    if getattr(m, "falcon", False):      # Falcon : among the 32 records of the mission (the original
        while n < 32 and m.w(0x6E80 + 0x2A * n) != 8:   #  goes further, until it wraps around the
            n += 1                                      #  segment ; 8CF4 is not used by the TrainSim)
        if n == 32:
            n = -1
    else:
        while m.w(0x6E80 + 0x2A * n) != 8:
            n += 1
    m.sw(0x8CF4, n)
    m.sb(0xC9C, 0)
    m.sw(0x6641, 0)


def F_305c7(m, a, b):
    """Preparation of mission b of series a (TrainSim : from the screen of the choice)."""
    F_3601a(m, a, b)
    F_3f51e(m, a)
    r = m.display_l(0x3E96F, 0x2D22, 0, m.l(0x9D7E))   # (images, within the free memory : returns
                                                          #  what is left of it)
    m.sl(0x9D88, r)
    m.sl(0x5D57, m.l(0x5CE8))
    F_30627(m)
    m.display(0x3F068, 4 if a == 0 else m.w(0xC242))   # (cockpit of the ship_class : outside the model)


# --- start of the flight loop (0x6e29, before the first turn) -----------------------------------------
def F_3f6f7(m):
    m.sw(0x65A, 1)
    m.sw(0x656, 1)
    m.sw(0x658, 0)


from asteroids import F_4879a, F_487be  # noqa: E402  (objects of the field given back)


def F_22fc2(m, n):                       # navigation point n : a ship (types 1 to 4) ?
    return 1 if m.w(0xD25B + 0x19 * n) in (1, 2, 3, 4) else 0


def F_45f74(m, p):                       # pilot record p missing or destroyed (+0x26 = 3)
    return 1 if p == -1 or m.b(0x6E80 + 0x2A * p + 0x26) == 3 else 0


def F_460dc(m, p, out):
    """Position of the ship of record p : the ship in flight, else the navigation point of
    its wave + its offset (1), else (absent, or in no wave) 0 and a zero vector."""
    s = ia.F_45353(m, p)
    if s != -1:
        m.svec(out, m.vec(ia.pv(s)))
        return 1
    if F_45f74(m, p):
        return 0
    v = F_46068(m, p)
    if v != -1:
        m.svec(out, [s32(a + b) for a, b in zip(m.vec(0x689B + 0x4D * v), m.vec(0x6E89 + 0x2A * p))])
        return 1
    m.svec(out, [0, 0, 0])
    return 0


def F_228ee(m, n):
    """Navigation point n to skip : name (D25F, D261 : strings) starting with '.', ship of a
    named pilot ([6EA6] of its record), or the last point of the table is a point of the player
    (type 0) and point n is a ship of type 7 present."""
    r = 0x19 * n
    if m.b(m.w(0xD25F + r)) == 0x2E or m.b(m.w(0xD261 + r)) == 0x2E:
        return 1
    p = m.b(0xD25D + r)
    if F_22fc2(m, n) and m.b(0x6EA6 + 0x2A * p) != 0:
        return 1
    if F_22fc2(m, n) and m.w(0xD25B + 0x19 * m.b(0xBD18)) == 0:
        j = ia.F_45353(m, p)
        if m.w(0x6E86 + 0x2A * p) == 7 and j != -1:
            return 1
    return 0


def F_230d2(m, f):
    """Distance to the chosen navigation point (660D) : C686 = length of the vector in the frame
    of the player, integer (the result of 0x27262 >> 8) ; returns (length, azimuth, elevation) : f (radar,
    0x231de) : radar point (0x22ed7, done by the caller : instruments.py)."""
    n = m.b(0x660D)
    F_22b25(m, n)
    v = [s32(b - a) for a, b in zip(m.vec(ia.pv(0)), m.vec(0xD263 + 0x19 * n))]
    L, az, el = ia._spherical(m, ia._in_frame(m, v, 0))
    m.sl(0xC686, s32(s32(L) >> 8))
    return s32(L), az, el


def F_229d5(m, n):
    """Choice of navigation point n (C684, brought back into the list C462 ; -1 : last) ; returns 0 if
    the point is to be skipped (0x228ee), else 660D, type of the point in CDE2, distance (0x230d2)."""
    if n < 0:
        n = 0
        while m.b(0xC462 + n) != -1 and m.b(0xBD18) > n:
            n += 1
        n -= 1
    if m.b(0xBD18) < n:
        n = 0
    if m.b(0xC462 + n) == -1:
        n = 0
    m.sb(0xC684, n)
    if F_228ee(m, m.b(0xC462 + n)):
        return 0
    m.sb(0x660D, m.b(0xC462 + m.b(0xC684)))
    m.sw(0xCDE2, m.w(0xD25B + 0x19 * m.b(0x660D)))
    F_230d2(m, 0)
    return 1


def F_22b25(m, n):                       # position of navigation point n (ships)
    if F_22fc2(m, n):
        return F_460dc(m, m.b(0xD25D + 0x19 * n), 0xD263 + 0x19 * n)
    return -1


def F_21aea(m):
    for a in (0x8D2B, 0x8D2D, 0x8D3A, 0x8D3C):
        m.sw(a, 0)
    m.sb(0x8D2A, 0)
    m.sb(0x8D39, 0)


def F_304a9(m):                          # wingman : order 8 (flies with the player)
    m.sw(0x6641, 0)
    m.sb(0xC284, -1)
    c = m.w(0x662C)
    if c != -1:
        m.sb(0xC284 + c, -1)
        m.sw(0x6647, -1)
        ia.F_457a6(m, c, 8)
    F_21aea(m)


def F_30e9f(m, v):
    """Start of wave v (navigation point C178) : ships 1-9 released (destroyed if they
    are on the screen), objects of 6610 released, wave (0x30dfc), its ships (0x3166d), state of the
    next waves, positions of the navigation points, wingman."""
    m.sw(0xC178, v)
    f = 0x687C + 0x4D * v
    m.sw(0x660B, 2 if m.b(f + 0x6B) == 2 else -1)
    m.sw(0x31C2, 0x7FFF)
    for i in range(1, 10):
        t = m.o(ia.TYPE, i)
        if t == 0 or m.b(0xC16E + i) == -1:
            continue
        if t >= 12 and m.o(0xAE4C, i) == 5:
            m.sb(0x6EA6 + 0x2A * m.o(0xC974, i), 3)
        if t == 13:
            m.display(0x70C4, 0xC754 + 4 * i)   # (memory of the images freed)
        if m.o(ia.SCREEN_X, i) != -0x7FFF:
            ia.F_2e7c5(m, -1, i)
        else:
            ia.F_286e6(m, i)
    F_487be(m)
    m.sw(0xBFF6, 0)
    ia.F_30dfc(m, f)
    for k in range(10):
        p = m.w(f + 0x39 + 2 * k)
        if p != -1:
            ia.F_3166d(m, p, v)
    for k in range(0, 8, 2):
        if m.b(f + 0x2D + k) != -1:
            m.sb(0x687C + 0x4D * m.b(f + 0x2E + k) + 0x1E, m.b(f + 0x2D + k))
    for n in range(m.b(0xBD18)):
        F_22b25(m, n)
    F_304a9(m)
    m.sb(0xC9C, 0)


def F_2a893(m):
    """Scenery : objects 0x22-0x29 around the camera (0x2a78b), 0x2A-0x30 (type 2) far away, in
    a random direction (axes of object 63 turned), random image."""
    p = m.vec(0xC9F)
    for s in range(0x22, 0x31):
        if s < 0x2A:
            d = ia.F_ae23(m, 0x578, 0)
            r1 = s32(ia.F_44de3(m, d) << 8)
            r2 = s32(ia.F_44de3(m, d) << 8)
            ia.F_2a78b(m, s, p, d, r2, r1)
        else:
            m.so(ia.TYPE, s, 2)
            m.sw(0x914E, ia.F_44de3(m, 0x2D))
            m.sw(0x914C, ia.F_44de3(m, 0x2D))
            ia.F_27bc4(m, 0x3D, 0x3F)
            d, a = flight.rotate(m.t, m.w(0x914C), m.vec(0xB1AA), m.vec(0xB7AA), yaw=True)
            m.svec(0xB1AA, d)
            m.svec(0xB7AA, a)
            h, a = flight.rotate(m.t, m.w(0x914E), m.vec(0xB4AA), m.vec(0xB7AA))
            m.svec(0xB4AA, h)
            m.svec(0xB7AA, a)
            m.svec(ia.pv(s), [ia.fmul(c, 0x3A9800) for c in m.vec(0xB7AA)])
            m.so(0xBB02, s, m16(ia.F_ae23(m, 5, 0) + 0x20))


def F_2a1bd(m, v, obj):
    """View v (6624) on object obj (6600) ; cut-off distance C42A = max(10, radius) ; images
    of the view (0x3ea73, outside the model) ; camera (0x2988d) ; scenery (0x2a893)."""
    if v == m.w(0x6624):
        if v == 4:
            m.sw(0xC9D, 1 - m.w(0xC9D))
        return
    if v == 6 and m.w(0x6626) == -1:
        return
    m.sb(0x6600, obj)
    if v == 4 and m.o(ia.TYPE, ia._byte8(obj)) == 13:
        v = 8
    m.sw(0x6624, v)
    m.sw(0xC42A, ia.maxi(m.o(ia.RADIUS, obj), 10) if obj != -1 else 10)
    if 0 <= v <= 3:
        m.display(0x3EA73, v)
    elif v == 4:                         # chase (death of the player) : full screen ; camera 1 200
        m.display(0x3EA73, 4)          #  behind object 6600, its axes, still
        if m.w(0x3BCE) == 0:
            t = m.b(0x6600)
            k = 0x3D
            d = [ia.fmul(c, -0x4B000) for c in m.vec(ia.FRONT + 12 * t)]
            m.svec(ia.POS + 12 * k, [s32(a + b) for a, b in zip(m.vec(ia.pv(t)), d)])
            m.svec(ia.TOP + 12 * k, m.vec(ia.TOP + 12 * t))
            m.svec(ia.FRONT + 12 * k, d)
            ia.F_27c33(m, k)
            m.svec(ia.SPEED + 12 * k, [0, 0, 0])
    elif v == 14:                        # tactical (F6) : full screen, camera placed (0x2c530)
        ia.F_2c530(m, 1)
    elif v == 6:                         # camera on the decoy (Return, 6643 = 1 ; 0x2a636) : full screen ;
        m.display(0x3EA73, 4)          #  camera 600 to the right of the decoy 6626, the player's top,
        d, k = m.w(0x6626), ia.CAMERA_OBJECT   #  its front towards the decoy, still
        t = [ia.fmul(c, 0x25800) for c in m.vec(ia.RIGHT + 12 * d)]
        m.svec(ia.pv(k), [s32(a + b) for a, b in zip(m.vec(ia.pv(d)), t)])
        f = [s32(b - a) for a, b in zip(m.vec(ia.pv(k)), m.vec(ia.pv(d)))]
        m.svec(ia.TOP + 12 * k, m.vec(ia.TOP))
        m.svec(ia.FRONT + 12 * k, f)
        ia.F_27c33(m, k)
        m.svec(ia.SPEED + 12 * k, [0, 0, 0])
        m.sw(0x9EA0, 0x20)
        m.sw(0x9150, 0)
    elif v == 7:                         # target (F7) : full screen, axes of the camera = the player's,
        m.display(0x3EA73, 4)          #  speed zero (camera : 0x2988d)
        ia.F_27bc4(m, 0, ia.CAMERA_OBJECT)
        m.svec(ia.SPEED + 12 * ia.CAMERA_OBJECT, [0, 0, 0])
    elif v == 8:                         # (F5 / F9 on a capital ship, 0x2a5b6) full screen ; the camera's
        m.display(0x3EA73, 4)          #  axes : right = 6600's, top = - its front, front = its top ;
        t, k = ia._s8(m.b(0x6600)), ia.CAMERA_OBJECT   #  still
        m.svec(ia.RIGHT + 12 * k, m.vec(ia.RIGHT + 12 * t))
        m.svec(ia.TOP + 12 * k, m.vec(ia.FRONT + 12 * t))
        ia.v_neg(m, ia.TOP + 12 * k)
        m.svec(ia.FRONT + 12 * k, m.vec(ia.TOP + 12 * t))
        ia.F_27c33(m, k)
        m.svec(ia.SPEED + 12 * k, [0, 0, 0])
    elif v == 9:                         # (death of the player) full screen 320 x 200
        m.display(0x3EA73, 6)
    elif v == 10:                        # (ejection) inside the pod
        m.display(0x3EA73, 7)
    elif v in (11, 15):                  # (ejection) towards the pod, (landing) camera free ;
                                         #  rotations of the camera zero
        m.display(0x3EA73, 4)
        for a in (0xCE98, 0xCA3A, 0xD24A):
            m.sw(a, 0)
        for a in (0x6605, 0x6603, 0x6601):
            m.sw(a, 1)
    elif v == 13:                        # (pilot lost) player and 662C still ; camera with the axes
        m.display(0x3EA73, 4)          #  of 6600, towards the leader of the player's wave (0x45353),
        m.svec(ia.SPEED, [0, 0, 0])        #  10 below and 400 behind it, moving back by 35 per step
        if m.w(0x662C) != -1:
            m.svec(ia.SPEED + 12 * m.w(0x662C), [0, 0, 0])
        k = ia.CAMERA_OBJECT
        ia.F_27bc4(m, m.b(0x6600), k)
        ia._orient(m, k, m.vec(ia.pv(ia.F_45353(m, m.w(0x8CF4)))))   # (0x26c90)
        m.svec(ia.pv(k), ia.F_26cfa(m, k, 0, -10, -400))
        m.svec(ia.SPEED + 12 * k, [ia.fmul(c, -0x2300) for c in m.vec(ia.FRONT + 12 * k)])
    elif v == 12:                        # (autopilot) full screen view, camera ahead of the
        m.display(0x3EA73, 4)          #  player (500 to the right, 2000 ahead), still, on him
        ia.F_27bc4(m, 0, 0x3D)
        m.svec(ia.POS + 12 * 0x3D, ia.F_26cfa(m, 0, 0x1F4, 0, 0x7D0))
        m.svec(ia.SPEED + 12 * 0x3D, [0, 0, 0])
        ia._orient(m, 0x3D, m.vec(ia.POS))          # (0x26c90)
    # (view 5, 0x2a27d : only the attract demo's camera script could set it, it does not : nothing)
    if m.w(0x3BCE) == 1:
        m.sw(0x3BCE, 0)
        ia.F_2988d(m)
        m.sw(0x3BCE, 1)
    else:
        ia.F_2988d(m)
    F_2a893(m)


# --- launch (0x3b4ee) and TrainSim stage (0x419ee) ----------------------------------------------------
def F_6d7d(m):                           # step, screen copied (B0 <= 1), rendering
    ia.F_5515(m)
    if m.w(0xB0) <= 1:
        m.display(0x5415)
    return ia.F_6b06(m)


def F_2a1a4(m, v, obj):                  # view v imposed (even if it is already the current view)
    m.sw(0x6624, -1)
    F_2a1bd(m, v, obj)


def F_3b4ee(m):
    """Launch : 40 steps (0x6d7d) from the cockpit view, the text of the mission growing
    (0xc800 / size, from 400 to 100 by steps of 10 ; 0x3e516, 0x53bb : outside the model) ; AC = 1
    during the launch."""
    m.sl(0x9D60, m.display_l(0x72DB, 9, 1))
    m.sw(0xAC, 1)
    F_2a1a4(m, 0, 0)
    si = 0x190
    m.sw(0xB0, 1)
    for _ in range(0x28):                # (a key stops the launch : outside the model)
        if F_6d7d(m):
            m.display(0x3E516, ldiv(0xC800, si) & 0xFFFF)   # ("Get Ready" at scale 0xc800 / si)
            m.display(0x53BB)
        if si > 0x64:
            si -= 10
    m.display(0x10612)
    m.display(0x5415)
    m.sw(0xAC, 0)
    m.display(0x83F6)


def F_loop_start(m, di):
    """Start of the flight loop (0x6e29, before the first turn) : wave di (-1 : that of the
    player's record), cockpit view, camera, cursor at the centre of the view."""
    m.sw(0xB0, 1)
    m.sw(0x8501, 0xA812)
    F_3f6f7(m)
    if di == -1:
        di = m.b(0x6E88 + 0x2A * m.w(0x9560))
    F_30e9f(m, di)
    F_2a1bd(m, 0, 0)
    ia.F_27bc4(m, 0, 0x3E)
    m.read_input("cursor")
    m.sw(0xC6, 0)
    m.sw(0xAE, 0)


def F_3c0bb(m):
    """Launch of a campaign mission : music, cockpit view imposed, sound, 25 steps
    (0x6d7d) with the launch tube (0x3c000, 4 lines ; 0x53bb, 0x24bba : outside the model) ; AC = 1
    during the launch. (A key stops it : outside the model.)"""
    m.display(0x7EEB, ia.F_80db(m), 1, 0)
    m.sl(0x9D58, m.display_l(0x72DB, 1, 7, 0))
    m.sw(0xAC, 1)
    F_2a1a4(m, 0, 0)
    ia.snd(m, 0x5B6, 0, 0x7F, 0x40, 0, 0xA)
    m.sw(0xB0, 1)
    tube = [m.w(0x25BA + 2 * k) for k in range(4)]   # (local copy of 25BA ; growing step)
    step = 1
    for n in range(0x19):
        if F_6d7d(m):
            for k in range(4):
                m.display(0x3C000, tube[k])
                tube[k] = m16(tube[k] - step)
            m.display(0x53BB)
            m.display(0x24BBA)
        if n % 5 == 0:
            step += 1
    m.display(0x10612)
    m.display(0x5415)
    m.sw(0xAC, 0)
    m.display(0x83F6)


TABLE_SERIES = 0xDFCE                    # table of the series of the campaign (CAMP.000 block 1, near heap)


def campaign_state(m, a, b):
    """State of the campaign before the mission (the original : loading of the saved game, outside the flight) :
    table of the series (CAMP.000 block 1) at DFCE (9A88), series a (C256), mission b (C255)."""
    t = block("CAMP.000", 1)
    m.d[TABLE_SERIES:TABLE_SERIES + len(t)] = t
    m.sw(0x9A88, TABLE_SERIES)
    m.sb(0xC256, a)
    m.sb(0xC255, b)


def F_mission(m, a, b):
    """Mission b of series a of the campaign (0x40514 : a = C256, b = C255) : state of the campaign,
    preparation, launch (0x3c0bb), then the start of the loop (0x6e29(-1))."""
    campaign_state(m, a, b)
    F_305c7(m, a, b)
    F_3c0bb(m)
    F_loop_start(m, -1)


def F_stage_trainsim(m):
    """A TrainSim stage (0x41adb, [3079] = 0 to 3), up to the first turn of the loop."""
    m.sw(0x3077, 1)
    ia.F_6b9b(m)
    F_305c7(m, 0, m.w(0x3079))
    F_3b4ee(m)
    if m.w(0x3004):                      # (new campaign : forced wave, trainsim.py)
        import trainsim
        trainsim.forced_wave(m)
    m.display(0x221A9)
    m.display(0x221A9)
    F_loop_start(m, m.w(0x307B))


# --- death of the player (0x3b300, after the flight loop : AE = 4) ------------------------------------
def F_30771(m):                          # images of the types 13 freed
    for s in range(10):
        if m.o(ia.TYPE, s) == 13:
            m.display(0x70C4, 0xC754 + 4 * s)
            m.so(0xBFE0, s, -1)


def F_30cea(m):                          # images of the escorts freed (buffer of the view freed, then given back)
    m.display(0x5363)
    F_30771(m)
    for si in range(3):
        if m.b(0xC13A + 0xD * si) != -1:
            m.display(0x30AFB, si)
    m.display(0x5386)


def F_30d29(m):                          # images of the escorts reloaded
    m.display(0x5363)
    F_30771(m)
    for si in range(3):
        c = m.b(0xC13A + 0xD * si)
        if c != -1:
            m.display(0x307F9, c, si)


def F_3e946(m, lst, arg):              # pointers of a list (6 bytes per entry, end 0) freed
    si = lst
    while m.w(si) != 0:
        p = m.w(si) & 0xFFFF
        if m.l(p) != 0:
            m.display(0x70C4, p)          # (arg : not used by the model)
        si += 6


def F_25f61(m):                          # face of the radio and its images freed
    m.display(0x70C4, (0x8E90 + 4 * m.w(0xB08)) & 0xFFFF)
    for a in (0x808, 0x810, 0x80C):
        m.display(0x70C4, a)
    for a in (0xB06, 0xB04, 0xB08):
        m.sw(a, -1)


def F_31063(m):                          # texts and faces of the radio (14 speakers) freed
    for p in range(14):
        for k in range(11):
            a = 0x8ED6 + 0x2C * p + 4 * k
            if m.l(a) != 0:
                m.display(0x70C4, a)
            if m.l(0x8E90 + 4 * p) != 0:
                m.display(0x70C4, 0x8E90 + 4 * p)


def F_3f459(m):
    """Cockpit freed (2E10) : buffer of the view, table of the views, font 2, images of the lists 2DD0 /
    2DB2, of the cockpit (75B, 769, 75F, 926), of the radio."""
    if m.w(0x2E10) == 0:
        return
    m.sw(0x2E10, 0)
    m.display(0x5363)
    if m.w(0x9EB2):
        m.display(0x4A10, m.w(0x9EB2))
        m.sw(0x9EB2, 0)
    m.display(0x7550, 2)
    if m.l(0xA88C) != 0:                  # (the hands' buffers freed)
        m.sw(0xA96E, 0)
        m.sw(0x9F14, 0)
    m.sb(0x9D64, m.b(0xBFF4) + 0x11)
    F_3e946(m, 0x2DD0, 4)
    F_3e946(m, 0x2DB2, 0)
    for a in (0x75B, 0x769, 0x75F, 0x926):
        m.display(0x70C4, a)
    F_25f61(m)
    F_31063(m)
    m.display(0x4A10, m.w(0x8CBE))


def fade(dac, scrn, colour):
    """Fade 0xee9b (display only, reference of the 68030 : death.i) : colours present on the screen
    (0xefd6, in increasing order), their components (6 bits) led together towards those of the
    target colour by 0xf039 (Bresenham : gaps |d|, biggest gap M, errors M / 2 ; at each
    step, error + |d|, beyond M : -M and one notch towards the target) ; M steps, one VBL (70 Hz) before
    each one -> DAC after each step."""
    present = sorted(set(scrn))
    cur = [dac[3 * k + j] for k in present for j in range(3)]
    target = [dac[3 * colour + j] for _ in present for j in range(3)]
    d = [abs(a - b) for a, b in zip(cur, target)]
    direction = [1 if a < b else -1 for a, b in zip(cur, target)]
    mx = max(d, default=0)
    err = [mx // 2] * len(d)
    out, dac = [], bytearray(dac)
    for _ in range(mx):
        for i in range(len(d)):
            err[i] += d[i]
            if err[i] > mx:
                err[i] -= mx
                cur[i] += direction[i]
        for i, k in enumerate(present):
            dac[3 * k:3 * k + 3] = bytes(cur[3 * i:3 * i + 3])
        out.append(bytes(dac))
    return out


def F_3b300(m):
    """Death of the player (AE = 4) : AC = 1, cockpit freed, music ; view 9 (full screen, camera at his
    place towards the rear) : 7 steps with the broken cockpit (file of the cockpit, block 3) and the pilot
    protecting himself from the blast (PILOTANM.VGA, block 0, images 0 to 7 at (160, 199)), the 8th on the background
    (2E17) ; then view 4 (chase) : 60 steps, the player explodes at the 3rd ; screen faded to the
    colour 2E16 (0xee9b : fade, display only), filled, palette given back (0xcc00). (A key shortens : outside the model.)"""
    import cockpit
    import pilots as P
    m.sw(0xAC, 1)
    F_30cea(m)
    F_3f459(m)
    m.display(0x7F11)
    if m.w(0x9D86) == 1:
        m.display(0x7CC4, 0x20)
    m.display(0x7EEB, 0x20, 2, 1)
    expl = m.display_l(0x72DB, 2, 0, 0)
    broken = m.display_l(0x72DB, m.b(0x9D64), 3, 0)
    cockpit.sound(m, 0x536, getattr(m, "ds", 0), 0, 0x7F, 0x40, 0x1E, 0xA)
    F_2a1bd(m, 9, 0)
    m.sw(0xB0, 1)
    for f in range(8):
        if f == 7:
            P.tm_fill(m, 0xA812, m.b(0x2E17) & 0xFF)
        else:
            F_6d7d(m)
            P.tm_image(m, 0xA812, 0, 0, broken, 0)
        P.tm_image(m, 0xA812, 0xA0, 0xC7, expl, f)
        m.display(0x53BB)
        m.image()
    m.display(0x5363)
    m.display(0x70C4, None)            # (images freed : pointers of the stack)
    m.display(0x70C4, None)
    F_30d29(m)
    F_2a1bd(m, 4, 0)
    m.sw(0xB0, 1)
    for f in range(0x3C):
        if F_6d7d(m):
            m.display(0x53BB)
        if f == 2:
            ia.F_2e449(m, 0)
        m.image()
    F_30cea(m)
    m.sw(0x9EA8, 0)
    m.sw(0x9EAC, 0xC7)
    m.display(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    P.tm_fill(m, 0x9EA2, m.b(0x2E16) & 0xFF)
    m.display(0xCC00)


# --- ejection (Ctrl E : AE = 2 ; 0x40514 : 0x3b960, 0x249ea, then 0x3be82 if AE = 3) -----------------
def F_3b960(m):
    """Ejection : cockpit freed, music ; view 9 : 10 steps, the cockpit without canopy (file of the
    cockpit, block 3) and the pilot going up (PILOTANM.VGA block 1 : images 2530 / 253A, 5) ; table
    of the views of the pod (file 8 -> 9EB2), pod (ship_class 0x38, object 6628, at the player,
    speed = top x -5 + that of the player) ; view 10 (inside the pod) : 10 steps, its cockpit
    (blocks 0 and 5) going down ; scripted camera (DGROUP:2544, 0x4a6e5 : views 11, 10, 4) : the
    pod turns (pitch 4), the abandoned fighter explodes at the 10th step ; 200 steps at most (or
    end of the music, 0x7f2e) ; fade to colour 2E16 (0xee9b), screen filled, palette given back.
    (A key shortens : outside the model.)"""
    import cockpit
    import pilots as P
    ds = getattr(m, "ds", 0)
    F_30cea(m)
    F_3f459(m)
    m.display(0x3F764, 0x1F)
    m.display(0x7EEB, 0x1F, 2, 1)
    F_2a1bd(m, 9, 0)
    cpt = m.display_l(0x72DB, m.b(0x9D64), 3, 0)
    pil = m.display_l(0x72DB, 2, 1, 0)
    cockpit.sound(m, 0x61E, ds, 0, 0x7F, 0x40, 1, 0xA)
    y, di = 0xC7, 4
    m.sw(0xB0, 1)
    for si in range(10):
        if F_6d7d(m):
            P.tm_image(m, 0xA812, 0, 0, cpt, 0)
            k = min(si, 4)
            P.tm_image(m, 0xA812, 0xA0, y, pil, m.w(0x2530 + 2 * k))
            if m.w(0x253A + 2 * k) != -1:
                P.tm_image(m, 0xA812, 0xA0, y, pil, m.w(0x253A + 2 * k))
            P.tm_image(m, 0xA812, 0xA0, y + 1, pil, 5)
            m.display(0x53BB)
        if si > 1:
            y -= di
            di = min(di + 4, 0x14)
        m.image()
    m.display(0x10612, pil)
    m.display(0x10612, cpt)
    m.display(0x5363)
    m.display(0x76E1, 8)               # table of the views of the pod (file 8)
    n = m.display(0x113E1, 8, 8)           # (size of block 8 of file 8)
    p = m.display(0x4ADF, n)
    m.sw(0x9EB2, p)
    if p == 0:
        raise ia.NotModelled("memoire epuisee (0x61bd)")
    m.display(0x71F0, 8, 8, p)
    m.sl(0x628B, m.display_l(0x72DB, 2, 2, 0))
    s = ia.F_286b8(m)                    # pod
    m.sw(0x6628, s)
    ia.F_2cacc(m, s, 0x38, -1)
    m.so(0xBB8E, s, 0x7D00)
    ia.F_27bc4(m, 0, s)
    m.svec(ia.pv(s), m.vec(ia.POS))
    ia.v_times(m, ia.TOP + 12 * s, -0x500, ia.SPEED + 12 * s)
    ia.v_plus(m, ia.SPEED + 12 * s, ia.SPEED, ia.SPEED + 12 * s)
    F_2a1bd(m, 10, s)
    cpt = m.display_l(0x72DB, m.b(0x9D64), 0, 0)
    cpt5 = m.display_l(0x72DB, m.b(0x9D64), 5, 0)
    cockpit.sound(m, 0x626, ds, 0, 0x7F, 0x40, 1, 0xA)
    y = 0x28
    m.sw(0xB0, 1)
    for _ in range(10):
        if F_6d7d(m):
            P.tm_image(m, 0xA812, 0, y, cpt, 0)
            P.tm_image(m, 0xA812, 0, y - 1, cpt5, 0)
            m.display(0x53BB)
        y += di
        m.image()
    m.display(0x10612, cpt5)
    m.display(0x10612, cpt)
    F_30d29(m)
    k = ia.CAMERA_OBJECT                  # camera : axes of the player (front = his top, top = -his
    m.svec(ia.FRONT + 12 * k, m.vec(ia.TOP))   #  front), 600 below the pod
    m.svec(ia.RIGHT + 12 * k, m.vec(ia.RIGHT))
    m.svec(ia.TOP + 12 * k, m.vec(ia.FRONT))
    ia.v_neg(m, ia.TOP + 12 * k)
    d = [ia.fmul(c, -0x25800) for c in m.vec(ia.TOP + 12 * s)]
    m.svec(ia.pv(k), [ia.s32(a + b) for a, b in zip(m.vec(ia.pv(s)), d)])
    m.sw(0x3BCC, s)
    ia.F_4a6e5(m, 0x2544)
    m.sw(0xB0, 1)
    m.display(0xC942, 0, 0, 0)
    si = 0
    while True:
        ia._rotate_object(m, s, 4, "pitch")
        if F_6d7d(m):
            m.display(0x53BB)
        if si == 10:                     # the abandoned fighter explodes
            ia.F_2e449(m, 0)
            cockpit.sound(m, 0x536, ds, 0, 0x7F, 0x40, 0x1F, 0xC)
        si += 1
        m.image()
        if si > 0xC8 or m.display(0x7F2E):
            break
    m.sw(0x3BCE, 0)
    if m.w(0x9EB2):
        m.display(0x4A10, m.w(0x9EB2))
        m.sw(0x9EB2, 0)
    m.display(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    P.tm_fill(m, 0x9EA2, m.b(0x2E16) & 0xFF)
    m.display(0xCC00)
    F_30cea(m)
    m.display(0x7F11)
    m.display(0x3F7B4, 0x1F)


def F_249ea(m):
    """After the ejection (campaign) : wave of the player in state 3 and no enemy closer than
    30 000 -> AE = 3 (pilot lost)."""
    if m.w(0x3077) == 0 and m.b(0x6EA6 + 0x2A * m.w(0x8CF4)) == 3 and ia.F_45afa(m, 0, 0x7530) == 0:
        m.sw(0xAE, 3)


def F_3be82(m):
    """Pilot lost (AE = 3 after the ejection) : AC = 1, cockpit freed, view 13 imposed (the camera
    moves away from the still player) ; 400 steps, with from the 160th on the text [255A] (y 0x32), from the
    300th the text 0x25B1 (y 0x38) (0x3e665 : outside the model) ; fade to colour 2E16, screen
    filled, palette given back. (A key shortens : outside the model.)"""
    import pilots as P
    m.sw(0xAC, 1)
    F_3f459(m)
    F_2a1a4(m, 0xD, 0)
    m.sl(0x9D60, m.display_l(0x72DB, 9, 1, 0))
    for si in range(0x190):
        if F_6d7d(m):
            if si >= 0x12C:
                m.display(0x3E665, 0xA812, 0x38, 0x25B1)
            elif si >= 0xA0:
                m.display(0x3E665, 0xA812, 0x32, m.w(0x255A))
            m.display(0x53BB)
        m.image()
    F_30cea(m)
    m.display(0x70C4, 0x9D60)
    m.sw(0x9EA8, 0)
    m.sw(0x9EAC, 0xC7)
    m.display(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    P.tm_fill(m, 0x9EA2, m.b(0x2E16) & 0xFF)
    m.display(0xCC00)


# --- landing (AE = 1 ; 0x40514 : 0x3f459, 0x3c22e(662E), then 0x3f63c, debriefing 0x39c55) -------------
SPRITES = 0x2042                         # sprites of the scenes (overlay 0x38ea0) : 0x16 bytes each


def _s8(v):
    return ((v & 0xFF) ^ 0x80) - 0x80


def F_39424(m, i, x, y, dx, dy, img, scl, angle, flags):
    """Sprite i : position, move per image, image, scale, angle, flags ; animation
    reset to the start (+9 = 0) unless it is fixed (+9 = FF)."""
    a = SPRITES + 0x16 * i
    for k, v in enumerate((x, y, dx, dy)):
        m.sw(a + 2 * k, v)
    m.sl(a + 0xD, img)
    if m.d[a + 9] != 0xFF:
        m.sb(a + 9, 0)
    m.sw(a + 0x13, scl)
    m.sw(a + 0x11, angle)
    m.sb(a + 0x15, flags)


def F_392a5(m, i):
    """Sprite i drawn (SUPERTM, [9AAE]) : animation (script [+B], one byte per word : 0x00-0x3F
    next image, 0x40 back, 0x80 | n jump to n), image + base (+8), position += move,
    at (9AE6, 9AE8) near."""
    import pilots as P
    a = SPRITES + 0x16 * i
    f = 0
    if m.d[a + 9] != 0xFF:
        n = (m.d[a + 9] + 1) & 0xFF
        while True:
            f = m.d[(m.w(a + 0xB) + 2 * _s8(n)) & 0xFFFF]
            g = f & 0xC0
            if g == 0:
                m.sb(a + 9, m.d[a + 9] + 1)
            elif g == 0x40:
                m.sb(a + 0xA, 0)
                n = (n - 1) & 0xFF
            elif g == 0x80:
                n = f & 0x3F
                m.sb(a + 9, n)
            if not f & 0xC0:
                break
    f = (f + m.d[a + 8]) & 0xFF
    m.sw(a, m.w(a) + m.w(a + 4))
    x = m16(m.w(0x9AE6) + m.w(a))
    m.sw(a + 2, m.w(a + 2) + m.w(a + 6))
    y = m16(m.w(0x9AE8) + m.w(a + 2))
    if hasattr(m, "ram"):                # (bench : no screen ; checked by aff68)
        P.su_draw(m, m.w(0x9AAE) & 0xFFFF, x, y, m.l(a + 0xD), _s8(f), m.w(a + 0x11),
                      m.w(a + 0x13), _s8(m.b(a + 0x15)))


def F_30d62(m):                          # ships 0-9 removed (0x286e6)
    for s in range(10):
        ia.F_286e6(m, s)


def F_3c22e(m, s):
    """Landing on carrier s : ships removed, music ; scripted camera (264A) ;
    100 steps : the deck seen from above (SCRAMBLE.VGA block 8 in place of the image of the carrier) and
    the fighter (image of ship_class C242), objects 0 and s drawn at imposed places on the screen
    (ACC4 / AD44, scale B8F6), steps done here (0x556c, 0x2acf9, 0x2b06b, 0x28d7b, 0x2a9a6, 0x8818,
    0x8939) ; then the camera on the carrier, 35 steps in the hangar (sprites 0, 1, 3, 4 :
    SCRAMBLE.VGA block 4 ; fighter at scale 0x6000 / n), 50 steps of arrival (tables 260A, 261C).
    (A key shortens : outside the model.)"""
    import cockpit
    import pilots as P
    ds = getattr(m, "ds", 0)
    e, f15 = 0xB4, 0x10
    m.sw(0x2E06, 0)
    for k in (1, 2, 3):
        m.display(0x30AFB, k)
    F_30d62(m)
    m.display(0x83F6)
    m.display(0x3F764, 0x1C)
    m.display(0x7EEB, 0x1C, 2, 1)
    deck = m.display_l(0x72DB, 1, 8, 0)
    hangar = m.display_l(0x72DB, 1, 4, 0)
    img = m.l(0x4A43 + 0x6F * m.w(0xC242))
    m.sw(0x9AAE, 0xA812)
    m.sw(0x3BCC, s)
    ia.F_4a6e5(m, 0x264A)
    m.sw(0x9AE6, 0x208)
    m.sw(0x9AE8, 0x40)
    x, di = 0x14, 0x40
    m.sl(0xC754, img)
    m.sw(0xB7CA, 0)
    m.sw(0xBB02, 0x24)
    m.sw(0xBEB2, 0xB4)
    m.sw(0xB862, 0x12C)
    m.sl(0xC754 + 4 * s, deck)
    m.so(0xB7CA, s, 0)
    m.so(0xBB02, s, 3)
    m.so(0xBEB2, s, 0)
    m.so(0xB8F6, s, 0x100)
    m.so(0xB862, s, 0x7D0)
    n = 0x14
    m.sw(0xB0, 1)
    for si in range(0x64):
        m.so(ia.TYPE, 0, 0)
        m.so(ia.TYPE, s, 0)
        ia.F_2988d(m)
        m.sw(0xB0, m.w(0xB0) - 1)
        if m.w(0xB0) < 1:
            m.sw(0xB0, m.w(0xB2))
            m.sw(0xC752, m.w(0xC752) + 1)
            ia.F_556c(m)
            m.display(0x5415)
            ia.F_2acf9(m)
            ia.F_2b06b(m)
            ia.F_28d7b(m)
            ia.F_2a9a6(m)
            if si < 0x18:
                di = m16(di + m.w(0x25C2 + 2 * si))
                m.sw(0xBB02, m.b(0x25F2 + si))
            elif si < 0x30:
                di = m16(di - m.w(0x25C2 + 2 * (0x2F - si)))
                m.sw(0xBB02, m.b(0x25F2 + 0x2F - si))
            q = ((((m.w(0xC6D2) & 0xFFFF) << 4) & 0xFFFF) // (n & 0xFFFF)) & 0xFFFF
            m.sw(ia.SCREEN_X, x - m.w(0x3BE4))
            m.sw(0xAD44, di - m.w(0x3BE6))
            m.sw(0xB8F6, q)
            m.so(ia.SCREEN_X, s, m.w(0x9AE6) - m.w(0x3BE4))
            m.so(0xAD44, s, m.w(0x9AE8) - m.w(0x3BE6))
            m.so(ia.TYPE, 0, 0xC)
            m.so(ia.TYPE, s, 0xC)
            m.display(0x8818)
            m.display(0x8939)
            m.display(0x53BB)
        m.sw(0xC0B8, m.w(0xC0B8) + 1)
        m.sw(0x9AE6, m.w(0x9AE6) - 2)
        x, n = m16(x + 2), m16(n + 2)
        m.sw(0xB862, m.w(0xB862) + 0xA)
        k = ia.CAMERA_OBJECT
        m.svec(ia.pv(k), [ia.s32(a + b) for a, b in zip(m.vec(ia.pv(k)), m.vec(ia.SPEED + 12 * k))])
        m.image()
    m.so(ia.TYPE, 0, 0)
    m.so(ia.TYPE, s, 0)
    ia.F_27bc4(m, s, ia.CAMERA_OBJECT)
    m.svec(ia.pv(ia.CAMERA_OBJECT), m.vec(ia.pv(s)))
    m.sw(0xC42A, m.o(ia.RADIUS, s))
    m.sw(0x9AE6, 0)
    m.sw(0x9AE8, 0)
    x, di, n = 0xC8, 0x20, 0x64
    F_39424(m, 0, 0x64, 0x50, 1, 0, hangar, 0x100, 0, 0)
    F_39424(m, 1, 0x74, 0x82, 0, 0, hangar, 0x100, 0, 0)
    F_39424(m, 3, 0x12C, 0x6E, -4, 0, hangar, 0xC0, 0, 0x10)
    F_39424(m, 4, 0x12D, 0x6E, -4, 0, hangar, 0xC0, 0, 0x10)
    sound = cockpit.sound(m, 0x5A6, ds, 1, 0x7F, 0, 0, 0xA)
    bx, by = 0x3C, 0xA

    def scene(q):
        P.tm_image(m, 0xA812, m.w(0x9AE6) + 0xEF, m.w(0x9AE8), deck, 0)
        P.tm_image(m, 0xA812, m.w(0x9AE6) + 0xF0, m.w(0x9AE8), deck, 1)
        F_392a5(m, 0)
        P.su_draw(m, 0xA812, x, di, img, f15, 0, q, 0)
        for i in (3, 4, 1):
            F_392a5(m, i)
        P.tm_image(m, 0xA812, m.w(0x9AE6) + bx, m.w(0x9AE8) + by, hangar, 0x10)
        P.tm_image(m, 0xA812, m.w(0x9AE6) + 0x50, m.w(0x9AE8) + 0x86, hangar, 8)
        P.tm_image(m, 0xA812, e, m.w(0x9AE8), deck, 2)
        m.display(0x53BB)

    q = 0
    m.sw(0xB0, 1)
    for si in range(0x23):
        ia._rotate_object(m, ia.CAMERA_OBJECT, -1, "yaw")
        if F_6d7d(m):
            q = m16(int(0x6000 / n))
            scene(q)
        m.sw(0x9AE6, m.w(0x9AE6) + 2)
        e, n, x, di = m16(e + 4), m16(n - 1), m16(x - 2), m16(di + 1)
        if sound:
            m.display(0xB4CE, sound, 0xA, 4 * si, 0)
        m.image()
    m.sw(0xB0, 1)
    for si in range(0x32):
        if F_6d7d(m):
            scene(q)
        k = si + 1
        if k < 9:
            x = m16(x + m.w(0x260A + 4 * k))
            di = m16(di + m.w(0x260C + 4 * k))
        elif k < 0x17:
            if k == 9:
                sound = cockpit.sound(m, 0x56E, ds, 0, 0x7F, int(2 * x / 5), 0, 0xA)
            di = m16(di + m.w(0x261C + 2 * k))
        if k == 0x17:
            m.display(0x8494, sound & 0xFFFF, (sound >> 16) & 0xFFFF, 0)
            cockpit.sound(m, 0x5AE, ds, 0, 0x7F, int(2 * x / 5), 1, 0xA)
        bx += 1
        if k % 7 == 0:
            by -= 1
        m.image()
    m.display(0x83F6)
    m.display(0x7F11)
    m.display(0x3F7B4, 0x1C)
    m.display(0x30AFB, 0)
    m.display(0x10612, deck)
    m.display(0x10612, hangar)
    m.sw(0x3BCE, 0)
    m.sw(0x2E06, 1)


# --- debriefing (after the landing : 0x39c55(0x6f38())) -----------------------------------------------
def F_6f38(m):
    """State of the fighter (0 to 3) : damage (C17A x 5), fuel lost (D22C x 30 / ship_class +0x10),
    armours lost (2 x total of 4 (max - left) / max, ship_class +5F to +65) ; thresholds 5, 40, 70."""
    cl = 0x49DC + 0x6F * m.w(ia.CLASS)
    di = m16(m.w(0xC17A) * 5)
    di = m16(di + int((m.b(0xD22C) * 0x1E) / m.w(cl + 0x10)))
    dx = 0
    for k, a in enumerate((0xC85E, 0xC860, 0xC862, 0xC864)):
        mx = m.w(cl + 0x5F + 2 * k)
        dx = m16(dx + int(m16(m16(mx - m.w(a)) * 4) / mx))
    di = m16(di + m16(dx * 2))
    return 0 if di < 5 else 1 if di < 0x28 else 2 if di < 0x46 else 3


def F_74e5(m, c, f, col, bg):
    """Text context c : font f (FONTS.FNT block f, loaded once at 9EB4 + 4 f), colours ;
    current context (0xd820)."""
    import wctext as T
    if m.l(0x9EB4 + 4 * f) == 0:
        m.sl(0x9EB4 + 4 * f, m.display_l(0x72DB, 0, f, 0x10 if f == 1 else 0))
    m.sl(c + 6, m.l(0x9EB4 + 4 * f))
    m.sb(c + 0xA, col)
    m.sb(c + 0xB, bg)
    T.F_d820(m, c)


def F_54aa(m):
    """Context of the subtitles of the scenes (A82A) : A98E = the whole screen (A83C) from
    line 152, buffer A8A6, font 0, colours 2E17 / 2E16."""
    m.d[0xA98E:0xA99E] = bytes(m.d[0xA83C:0xA84C])
    m.sw(0xA994, 0x98)
    m.sw(0xA82A, 0xA98E)
    m.sw(0xA836, 0xA8A6)
    m.sb(0xA83A, 2)
    F_74e5(m, 0xA82A, 0, m.b(0x2E17), m.b(0x2E16))
    import wctext as T
    T.F_d820(m, 0xA82A)


def _image_scene(m, x, y, img, i):       # (bench : no screen)
    if hasattr(m, "ram"):
        import pilots as P
        P.tm_image(m, 0x9ED6, x, y, img, i)


def F_394d3(m):
    """An image of the debriefing scene (if counter B0 reaches 0 : B2 steps in B2) in
    9ED6 : hangar (SCRAMBLE.VGA block 1), sprites 0, 3, 4, 2, fighter (file of the cockpit, block 8 :
    according to ship_class C242), its damage (block 9 : table 20B0 + 0xA0 c, 5 bytes per damage ; order
    9A90), the mechanic (block 5) and his mouth (block 6, image 9AE4) ; shown (0x54f8)."""
    m.sw(0xB0, m.w(0xB0) - 1)
    if m.w(0xB0) >= 1:
        return
    m.sw(0xB0, m.w(0xB2))
    x0, y0 = m.w(0x9AB8), m.w(0x9ABA)
    _image_scene(m, m16(m.w(0x9AE6) - 1), m.w(0x9AE8), m.l(0x9ABC), 0)
    _image_scene(m, m.w(0x9AE6), m.w(0x9AE8), m.l(0x9ABC), 1)
    for i in (0, 3, 4, 2):
        F_392a5(m, i)
    if m.b(0x9ADC) == 0:
        _image_scene(m, m16(x0 + 0x28), m16(y0 - 0x28), m.l(0x9AD4), m.w(0x9AE4))
    c = m.w(0xC242)
    ch = m.l(0x9AD8)
    if 0 <= c <= 3:
        _image_scene(m, m16(x0 + 0xA), m16(y0 - (0x19, 0x10, 0xF, 0xB)[c]), m.l(0x9AC4), m.w(0x9B10))
        _image_scene(m, x0, y0, ch, 0)
        if c == 0:                       # (canopy turned, 0x7a8a)
            if hasattr(m, "ram"):
                import pilots as P
                P.su_draw(m, 0x9ED6, m.w(0x9ACC), m.w(0x9ACE), ch, 1, m.w(0x9AEA), 0xFF, 0)
        else:
            dx, dy = ((0x99, 5), (0x94, 0), (0x9E, 6))[c - 1]
            _image_scene(m, m16(x0 + dx), m16(y0 + dy), ch, 2)
            _image_scene(m, m.w(0x9ACC), m.w(0x9ACE), ch, 1)
    for di in range(m.w(0x9ADE)):
        si = (0x20B0 + c * 0xA0 + _s8(m.b(0x9A90 + di)) * 5) & 0xFFFF
        _image_scene(m, m16(x0 + m.w(si + 1)), m16(y0 + m.w(si + 3)), m.l(0x9B12), m.b(si))
    if m.b(0x9ADC) == 1:
        if m.w(0x9AEC) != -1000:
            _image_scene(m, m.w(0x9AEC), m.w(0x9AEE), m.l(0x9AC0), 0)
        _image_scene(m, 0x64, 0x7F, m.l(0x9AD4), m.w(0x9AE4))
    m.display(0x54F8)
    m.image()


def F_39c55(m, g):
    """Debriefing (state g of the fighter, 0x6f38) : scene of the hangar (buffer 9ED6, 0x542b ; subtitles
    0x54aa) ; damage drawn at random ([2330 + 2 g] among 32, without duplicate : 9A90) ; images
    (cockpit block 8 ; SCRAMBLE.VGA blocks 1, 3, 4, 9, 5, 6) ; sprites 3, 4, 0, 2 ; 30 images (the
    fighter advances), 30 with the mechanic talking (mouth : bytes [237B + 2 g] after the 7th) ;
    subtitle [2338 + 2 g] (0x109b2, "%X%Y%F%s%P" : x 0, y 160, colour 2E18) ; wait of 300
    ticks or for a key (0x7adb). (A key shortens : outside the model.)"""
    import cockpit
    import wctext as T
    ds = getattr(m, "ds", 0)
    m.display(0x3F764, 0x1D)
    m.display(0x7EEB, 0x1D, 2, 1)
    m.display(0xEA79, 0x184, 0x168)
    m.display(0x542B)
    m.sw(0x9ADE, m.w(0x2330 + 2 * g))
    for di in range(m.w(0x9ADE)):
        while True:
            r = ia.F_ae23(m, 0x1F, 0) & 0xFF
            if all(m.d[0x9A90 + k] != r for k in range(di)):
                break
        m.sb(0x9A90 + di, r)
    m.sb(0x9D64, m.b(0xC242) + 0x11)
    m.sl(0x9AD8, m.display_l(0x72DB, m.b(0x9D64), 8, 0))
    m.sl(0x9ABC, m.display_l(0x72DB, 1, 1, 0))
    m.sl(0x9AC4, m.display_l(0x72DB, 1, 3, 0))
    loc = m.display_l(0x72DB, 1, 4, 0)
    m.sl(0x9B12, m.display_l(0x72DB, 1, 9, 0))
    m.sl(0x9AC0, m.display_l(0x72DB, 1, 5, 0))
    m.sb(0x9ADC, 1)
    m.sl(0x9AD4, m.display_l(0x72DB, 1, 6, 0))
    F_54aa(m)
    m.sw(0x9AAE, 0x9ED6)
    m.sw(0x9AE6, 0x20)
    m.sw(0x9AE8, 0)
    F_39424(m, 3, 0x8C, 0x58, 2, 0, loc, 0x80, 0, 0)
    F_39424(m, 4, 0x8B, 0x58, 2, 0, loc, 0x80, 0, 0)
    F_39424(m, 0, 0xF0, 0x5E, -1, 0, loc, 0x100, 0, 0x10)
    F_39424(m, 2, 0xA0, 0x78, 0, 0, loc, 0x100, 0, 0)
    m.sw(0x9AE4, 0)
    m.sw(0x9B10, 0x22)
    m.sw(0x9AEC, -1000)
    c = m.w(0xC242)
    if 0 <= c <= 3:                      # place of the fighter, of its canopy
        y, dx, dy = ((0x8C, -0x37, -0x19), (0x82, -0x1E, -5), (0x86, 0, -2), (0x7E, -0x1C, -0xD))[c]
        m.sw(0x9AB8, 0x7C)
        m.sw(0x9ABA, y)
        m.sw(0x9ACC, 0x7C + dx)
        m.sw(0x9ACE, y + dy)
        if c == 0:
            m.sw(0x9AEA, 0x168)
    sound = cockpit.sound(m, 0x59E, ds, 0, 0x60, 0x40, 0, 9)
    m.sw(0xB0, 1)
    for _ in range(0x1E):
        F_394d3(m)
        m.sw(0x9ABA, m.w(0x9ABA) - 2)
        m.sw(0x9ACE, m.w(0x9ACE) - 2)
    m.display(0x8494, sound & 0xFFFF, (sound >> 16) & 0xFFFF, 0)
    m.sw(0x9AEC, m.w(0x9AB8) + 0xB4)
    m.sw(0x9AEE, m.w(0x9ABA) + 0x32)
    p = m.w(0x237B + 2 * g) & 0xFFFF
    sound = cockpit.sound(m, 0x58E, ds, 0, 0x60, 0x40, 0, 9)
    m.sw(0xB0, 1)
    for si in range(0x1E):
        if m.w(0xC752) == 0x1D:
            m.sw(0xB0, 1)
        F_394d3(m)
        m.sw(0x9AEC, m.w(0x9AEC) - 4)
        m.sw(0x9AEE, m.w(0x9AEE) - 1)
        if c == 0:
            m.sw(0x9AEA, m.w(0x9AEA) - 2)
        elif c in (1, 3) or c == 2 and si:
            m.sw(0x9ACC, m.w(0x9ACC) + 2)
        elif c == 2:
            m.sw(0x9ACE, m.w(0x9ACE) - 1)
        if si > 6 and m.d[p] != 0x40:
            m.sw(0x9AE4, _s8(m.d[p]))
            p += 1
    m.display(0x8494, sound & 0xFFFF, (sound >> 16) & 0xFFFF, 0)
    if hasattr(m, "ram"):
        import pilots as P
        P.tm_fill(m, 0xA98E, m.b(0x2E16) & 0xFF)
    args = (0, 0xA0, m.b(0x2E18) & 0xFF, m.w(0x2338 + 2 * g) & 0xFFFF)
    if hasattr(m, "ram"):
        T.F_109b2(m, cockpit.string_ds(m, 0x2457), *args)
    else:                                # (bench : boundary, writes recorded)
        m.display(0x109B2, 0x2457, *args)
    m.display(0x7550, 0)
    m.display(0x7ADB, 0x12C)
    m.display(0x7F4F)
    for a in (0x9AD8, 0x9ABC, 0x9AC4):
        m.display(0x10612, m.l(a))
    m.display(0x10612, loc)
    for a in (0x9B12, 0x9AC0, 0x9AD4):
        m.display(0x10612, m.l(a))
    m.display(0x5490)
    if hasattr(m, "ram"):
        import pilots as P
        P.tm_fill(m, 0xA98E, m.b(0x2E16) & 0xFF)
    m.display(0x7F11)
    m.display(0x3F7B4, 0x1D)


# --- end of the mission (0x40514 : 0x3f63c before the debriefing ; 0x40143, 0x40301 after) ------------
def F_3eeb7(m, s):                       # scenery object s freed (image, end)
    m.display(0x70C4, (0xC754 + 4 * s) & 0xFFFF)
    ia.F_286e6(m, s)


def F_3ef82(m):                          # scenery of the series freed (9F46, objects 2E08)
    m.display(0x70C4, 0x9F46)
    for si in range(4):
        di = m.w(0x2E08 + 2 * si)
        if di != -1:
            F_3eeb7(m, di)
            m.sw(0x2E08 + 2 * si, -1)


def F_3f66b(m):
    """Images of the lists 2CDA / 2D22 freed, escort 3 ; image pointers of the classes reset
    (as before the preparation)."""
    F_3e946(m, 0x2CDA, 0)
    F_3e946(m, 0x2D22, 0)
    m.display(0x30AFB, 3)
    for a in (0x5667, 0x57B4, 0x5745, 0x5618, 0x5765, 0x56F6):
        m.sl(a, 0)
    for a in (0x5E35, 0x5DC6, 0x5C79, 0x5C0A):
        m.sl(a, m.l(0x5EA4))
    m.sl(0x5D57, m.l(0x5CE8))


def F_3f63c(m):
    """End of the mission (if 2E12) : buffer of the view, scenery, asteroids (0x487be), objects 0 to 63
    (0x286e6), images freed."""
    import asteroids as AST
    if m.w(0x2E12) == 0:
        return
    m.sw(0x2E12, 0)
    m.display(0x5363)
    m.sw(0xC2, 0)
    F_3ef82(m)
    AST.F_487be(m)
    for s in range(0x40):
        ia.F_286e6(m, s)
    F_3f66b(m)


def F_40120(m, p, n, k):                 # record of pilot p (98CA + 2 p) : missions + n, victories + k
    f = m.w(0x98CA + 2 * p) & 0xFFFF
    m.sw(f + 0x20, m.w(f + 0x20) + n)
    m.sw(f + 0x22, m.w(f + 0x22) + k)


def F_40143(m):
    """Record of the player (C240) : thresholds of victories 5 (C250) and 25 (C251), ship_class flown (C24C),
    missions (+0x20 : 1, 5, 10, 15 -> C24B / C252 to C254), victories (+0x22 : + 9E12 ; a step of
    5 crossed -> C27C + 1) ; wingmen 0-7 : that of the mission (662C, D1A2) one mission and 9E16
    victories, the others alive (C260) one chance in 3 of nothing, else one mission and 0 to 9E12."""
    c = m.w(0xC240) & 0xFFFF
    si, k = m.w(c + 0x22), m.w(0x9E12)
    if si < 5 and si + k >= 5:
        m.sb(0xC250, 1)
    elif si < 0x19 and si + k >= 0x19:
        m.sb(0xC251, 1)
    cl = m.w(0xC242)
    if m.b(0xC24C + cl) == 0:
        m.sb(0xC24C + cl, 1)
    si = int(si / 5)
    m.sw(c + 0x20, m.w(c + 0x20) + 1)
    n = m.w(c + 0x20)
    if n == 1:
        m.sb(0xC24B, 1)
    if n in (1, 5):
        m.sb(0xC252, 1)
    elif n == 10:
        m.sb(0xC253, 1)
    elif n == 15:
        m.sb(0xC254, 1)
    m.sw(c + 0x22, m.w(c + 0x22) + k)
    if int(m.w(c + 0x22) / 5) > si:
        m.sw(0xC27C, m.w(0xC27C) + 1)
    for di in range(8):
        if m.w(0x662C) != -1 and m.b(0xD1A2 + m.w(0x662C)) == di:
            F_40120(m, di, 1, m.w(0x9E16))
        elif m.w(0xC260 + 2 * di) == 0:
            r = ia.F_ae23(m, 2, 0)
            F_40120(m, di, r, 0 if r == 0 else ia.F_ae23(m, m.w(0x9E12), 0))


def _record_mission(m):                   # 9A88 + 0x5A (series - 1) + 0x14 mission + 0xA
    return (m.w(0x9A88) + (m.b(0xC256) - 1) * 0x5A + m.b(0xC255) * 0x14 + 0xA) & 0xFFFF


def F_4026e(m):                          # possible points of the mission (16 objectives)
    f = _record_mission(m)
    return m16(sum(m.b(f + 4 + si) for si in range(0x10)))


def F_402af(m):                          # points of the completed objectives (0x227ac : D25E + 0x19 i, bit 1)
    f = _record_mission(m)
    return m16(sum(m.b(f + 4 + si) for si in range(0x10) if m.b(0xD25E + 0x19 * si) & 2))


def F_40301(m):
    """Summary : date (12E6) ; points (0x402af / 0x4026e : all -> C27C + 1) accumulated (C280) ; next
    mission (C255) ; end of the series : next series and ship_class according to the points (record of the
    series : +2 missions, +3 threshold, +5 cinematic 3008, +6/+7 if reached, +8/+9 else ; 300A),
    series done (C258, C257), change of fighter (3000, 2FFA) ; medal (3006) : threshold of the
    mission (+2) and 9D94 (C27E - 15 at least 0, if 9E42)."""
    p = m.w(0x9558) & 0xFFFF
    m.sl(0x12E6, m.l(p))
    si = (m.w(0x9A88) + (m.b(0xC256) - 1) * 0x5A) & 0xFFFF
    di = _record_mission(m)
    a, b = F_402af(m), F_4026e(m)
    if a == b:
        m.sw(0xC27C, m.w(0xC27C) + 1)
    m.sw(0xC280, m.w(0xC280) + a)
    m.sb(0xC255, m.b(0xC255) + 1)
    if m.b(0xC255) >= m.b(si + 2):
        m.sw(0x3002, m.w(0xC242))
        m.sw(0x3008, m.b(si + 5))
        m.sb(0xC258 + m.b(0xC257), m.b(0xC256))
        m.sb(0xC257, m.b(0xC257) + 1)
        if m.w(si + 3) <= m.w(0xC280):
            m.sb(0xC256, m.b(si + 6))
            m.sw(0xC242, m.b(si + 7))
            m.sw(0x300A, 0)
        else:
            m.sb(0xC256, m.b(si + 8))
            m.sw(0xC242, m.b(si + 9))
            m.sw(0x300A, 1)
        if m.w(0x3002) != m.w(0xC242):
            m.sw(0x3000, 1)
            m.sw(0x2FFA, 1)
        m.sw(0xC280, 0)
        m.sb(0xC255, 0)
        bx = (m.w(0x9A88) + m.b(0xC256) * 0x5A) & 0xFFFF
        if m.b(bx + 5) == m.w(0x3008) and m.w(0x3008) < 0x40:
            m.sw(0x3008, -1)
    if m.w(0x9E42):
        m.sw(0x9D94, ia.maxi(m16(m.w(0xC27E) - 0xF), 0))   # (5, 10 or 15 : always 15, the original)
    if m.w(di + 2) <= m.w(0x9D94) and m.w(0x3006) == -1:
        m.sl(0x12E6, m.l(p))
        m.sw(0x3006, m.w(di))


def end_before_debrief(m, a, b):
    """0x406e0 : next series and mission kept, those of mission (a, b) put back ; without
    ejection (2FFE), promotion (briefing.promotion) and debriefing of the commander -> (next series and mission,
    debriefing played)."""
    import briefing
    ns, nm = m.b(0xC256), m.b(0xC255)
    m.sb(0xC256, a)
    m.sb(0xC255, b)
    if m.w(0x2FFE):
        return ns, nm, False
    briefing.promotion(m)
    return ns, nm, True


def end_after_debrief(m, ns, nm, played):
    """After the debriefing : promoted (2FFC) -> rank + 1. (Then the scenes that follow, the series and the
    mission of the one just finished : funeral of a wingman... ; finally end_next.)"""
    if played and m.w(0x2FFC):
        f = (m.w(0xC240) & 0xFFFF) + 0x1E
        m.sw(f, m.w(f) + 1)


def end_next(m, ns, nm):
    """0x4082a : next series and mission put back."""
    m.sb(0xC256, ns)
    m.sb(0xC255, nm)


def F_40473(m):
    """Date (record [9558] : day, year) : + 0 or 1 day ; + 5 more at the start of a series (C255 = 0) ;
    past day 365, the next year."""
    p = m.w(0x9558) & 0xFFFF
    r = ia.F_ae23(m, 1, 0)
    m.sw(p, m.w(p) + r + (5 if m.b(0xC255) == 0 else 0))
    if m.w(p) >= 0x16E:
        m.sw(p, m.w(p) - 0x16D)
        m.sw(p + 2, m.w(p + 2) + 1)


def F_40c66(m):
    """Between two missions, 3 pilots play the TrainSim : pilot drawn among 14 (0xae23(14) : not the
    player 8, not a dead wingman C260 ; one absent from the table only 20 times in 100, rand() of C) ;
    his score (his entry, else entry 0xae23(5)) + 50 + 0x86b6(gap / d) x d, gap = first score + 2000
    - that score, d doubled while gap / d > 30 000 (kept from one pilot to the next) ; written (0x40b68)."""
    import trainsim as TS
    d = 1
    for _ in range(3):
        while True:
            si = ia.F_ae23(m, 0xE, 0)
            if si == 8:
                continue
            if si < 8 and m.w(0xC260 + 2 * si):
                continue
            if TS.F_40b42(m, si) == -1 and m16(ldiv(ia.c_rand(m) * 100, 0x8000)) > 0x14:
                continue
            break
        k = TS.F_40b42(m, si)
        if k == -1:
            k = ia.F_ae23(m, 5, 0)
        gap = s32(TS._score(m, 0) + 0x7D0 - TS._score(m, k))
        while ldiv(gap, d) > 0x7530:
            d = m16(d * 2)
        r = ia.random(m, ldiv(gap, d) & 0xFFFF)
        TS.F_40b68(m, si, s32(m16(r) * d + TS._score(m, k) + 0x32))
