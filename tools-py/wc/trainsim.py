#!/usr/bin/env python3
# TrainSim stages (0x419ee): the wave forced at the start of a new campaign ([3004]), "Victory"
# (0x3b5c1, fireworks 0x3ade0 / 0x3ae00) after the last wave, "Game Over" (0x3b755). Same
# conventions as mission.py (Mem: DGROUP little-endian; boundaries: m.affichage). Without a screen
# (bench), drawing is skipped.
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import cockpit  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import pilotes as P  # noqa: E402
from ia import ldiv, m16, s32  # noqa: E402

VIEW = 0xA812
SPARKS = 0x9B1E         # 30 sparks of 12 bytes: frame (-1: free), x, y, colour 0-2, sound (long)
VICTORY, GAME_OVER = 0x251E, 0x2526     # texts ("Victory", "Game Over")


def _has_screen(m):
    return hasattr(m, "ram")


def forced_wave(m):
    """New campaign ([3004], after the launch 0x3b4ee of stage 2): time 100, D22C = byte [49EC +
    0x6F [BFF8]] + 1, D24E = 4, C430 = C988 = C432 = C98A = 0, next wave forced (660B = 2,
    0x312dd), time 25."""
    m.sw(0x9D96, 0x64)
    m.sb(0xD22C, m.b(0x49EC + 0x6F * m.w(0xBFF8)) + 1)
    m.sb(0xD24E, 4)
    for a in (0xC430, 0xC988, 0xC432, 0xC98A):
        m.sw(a, 0)
    m.sw(0x660B, 2)
    ia.F_312dd(m)
    m.sw(0x9D96, 0x19)


def _scaled_text(m, text, scale):
    """0x3e516: text centred at (3BE4, 3BE6), at the scale given."""
    if _has_screen(m):
        cockpit.F_3e516(m, text, m.w(0x3BE4), m.w(0x3BE6), scale)
    else:
        m.affichage(0x3E516, text, m.w(0x3BE4), m.w(0x3BE6), scale)


def F_3ade0(m):
    """Fireworks: the 30 sparks free."""
    for si in range(0x1E):
        m.sw(SPARKS + 12 * si, -1)


def F_3ae00(m, desc, n):
    """Fireworks drawn into desc (sparks n - 1 down to 0): image frame + 8 x colour of [9B1A] at (x,
    y); frame 1: a sound placed by x (0x7f - 0x7f x / 0x13f), its handle kept; after frame 7: free,
    sound released (0x8494). -> number of free sparks."""
    free = 0
    for si in range(n - 1, -1, -1):
        a = SPARKS + 12 * si
        if m.w(a) == -1:
            free += 1
            continue
        if _has_screen(m):
            P.tm_image(m, desc, m.w(a + 2), m.w(a + 4), m.l(0x9B1A), m16(m.w(a) + 8 * m.w(a + 6)))
        f = m.w(a)
        m.sw(a, f + 1)
        if f == 7:
            m.sw(a, -1)
            m.affichage(0x8494, m.w(a + 8), m.w(a + 0xA), si)
        elif m.w(a) == 1:
            pan = (0x7F - ldiv(m.w(a + 2) * 0x7F, 0x13F)) & 0xFF
            h = cockpit.son(m, 0x63E, getattr(m, "ds", 0), 0, 0x7F, pan, si, 1)
            if getattr(m, "falcon", False):
                h = 0                        # (Falcon: no handle from its sound player)
            m.sw(a + 8, h & 0xFFFF)
            m.sw(a + 0xA, (h >> 16) & 0xFFFF if not getattr(m, "falcon", False) else 0)
    return free


def victory(m):
    """0x3b5c1, after the last wave: fireworks (TITLE.VGA block 0x11 in 9B1A, letters block 1 in
    9D60), 80 steps (0x6d7d): from the first image on, one chance in 8 (0x86b6(7)) a spark is born
    at random in the view (A81A, A81C), colour 0-2; images: fireworks, "Victory" growing (0xc800 /
    di, di from 500 to 100 by 10), view copied (0x53bb). (A key cuts it short: not modelled.)"""
    shown = 0
    F_3ade0(m)
    m.sl(0x9B1A, m.affichage_l(0x72DB, 9, 0x11, 0))
    m.sl(0x9D60, m.affichage_l(0x72DB, 9, 1, 0))
    di = 0x1F4
    m.sw(0xB0, 1)
    for _ in range(0x50):
        if ia.hasard(m, 7) == 0 and shown:
            for si in range(0x1E):
                a = SPARKS + 12 * si
                if m.w(a) == -1:
                    m.sw(a, 0)
                    m.sw(a + 2, ia.F_ae23(m, m.w(0xA81A), 0))
                    m.sw(a + 4, ia.F_ae23(m, m.w(0xA81C), 0))
                    m.sw(a + 6, ia.F_ae23(m, 2, 0))
                    break
        if mission.F_6d7d(m):
            shown = F_3ae00(m, VIEW, 0x1E)
            _scaled_text(m, VICTORY, ldiv(0xC800, di) & 0xFFFF)
            m.affichage(0x53BB)
            m.image()
        if di > 0x64:
            di -= 10
    m.affichage(0x10612, m.l(0x9D60))
    m.affichage(0x10612, m.l(0x9B1A))


def game_over(m):
    """0x3b755, the player lost: letters (9D60), the player explodes (0x2e449(0): debris 6600), view 4
    (6624), C42A = 100; camera at the debris + its forward axis x -0x2C00, axes copied (B1B6 ->
    B492), B792, 0x27c33(0x3D), 0x26f4a(CDBE), 0x2988d, 0x2a893; music 0x16; 80 steps, from the 21st
    "Game Over" growing (di from 700 to 100 by 10). (A key cuts it short: not modelled.)"""
    m.sl(0x9D60, m.affichage_l(0x72DB, 9, 1, 0))
    s = ia.F_2e449(m, 0) & 0xFF
    m.sb(0x6600, s)
    s = s - 256 if s > 127 else s
    m.sw(0x6624, 4)
    m.sw(0xC42A, 0x64)
    cam = ia.CAMERA_OBJET
    d = [ia.fmul(c, -0x12C00) for c in m.vec(ia.AVANT + 12 * s)]   # (a local of 0x3b755)
    m.svec(ia.pv(cam), [s32(a + b) for a, b in zip(m.vec(ia.pv(s)), d)])
    m.svec(ia.HAUT + 12 * cam, m.vec(ia.HAUT + 12 * s))
    m.svec(ia.AVANT + 12 * cam, d)
    ia.F_27c33(m, cam)
    m.svec(ia.VIT + 12 * cam, [0, 0, 0])
    ia.F_2988d(m)
    mission.F_2a893(m)
    m.affichage(0x7EEB, 0x16, 2, 1)
    di = 0x2BC
    m.sw(0xB0, 1)
    for si in range(0x50):
        if mission.F_6d7d(m):
            if si > 0x14:
                _scaled_text(m, GAME_OVER, ldiv(0xC800, di) & 0xFFFF)
            m.affichage(0x53BB)
            m.image()
        if di > 0x64:
            di -= 10
    m.affichage(0x7F11)
    m.affichage(0x10612, m.l(0x9D60))


# --- high scores (squadron TrainSim table) and new campaign reset ------------------------------------
TABLE = 0x9DB2          # 6 entries of 5 bytes: pilot (8: the player; 0xff: none), score (long)
PLAYER = 8


def _s8(v):
    return v - 256 if v & 0x80 else v


def _score(m, k):
    return s32(m.l(TABLE + 5 * k + 1))


def F_40a69(m, k, pilot, score):
    """Entry k = (pilot, score)."""
    m.sb(TABLE + 5 * k, pilot)
    m.sl(TABLE + 5 * k + 1, score & 0xFFFFFFFF)


def F_40b42(m, pilot):
    """-> entry of the pilot (searched from the last), or -1."""
    for k in range(5, -1, -1):
        if _s8(m.b(TABLE + 5 * k)) == pilot:
            return k
    return -1


def F_40a97(m):
    """Table sorted, higher scores first (each entry against the following ones, swapped)."""
    for si in range(6):
        for di in range(si + 1, 6):
            if _score(m, di) > _score(m, si):
                a, b = TABLE + 5 * si, TABLE + 5 * di
                m.d[a:a + 5], m.d[b:b + 5] = m.d[b:b + 5], m.d[a:a + 5]


def F_40b68(m, pilot, score):
    """Score of the pilot written (in his entry, else the last), table sorted -> his entry."""
    k = F_40b42(m, pilot)
    F_40a69(m, k if k != -1 else 5, pilot, score)
    F_40a97(m)
    return F_40b42(m, pilot)


def F_40ba8(m):
    """Initial table: 5 pilots drawn (0xae23(14), not the player, not twice), scores from 10 000 +
    0x86b6(2000), each 100 + 0x86b6(1500) lower; the player last with 0."""
    score = 0x2710 + ia.hasard(m, 0x7D0)
    for si in range(5):
        while True:
            di = ia.F_ae23(m, 0xE, 0)
            if di == PLAYER:
                continue
            if any(_s8(m.b(TABLE + 5 * k)) == di for k in range(si)):
                continue
            break
        score -= 0x64 + ia.hasard(m, 0x5DC)
        F_40a69(m, si, di, score)
    F_40a69(m, 5, PLAYER, 0)


def F_367a0(m):
    """Pilot pointers: 98CA + 2k -> 9912 + 0x26 k (k < 8), player record C240 = 9A42, 9558 = C274,
    9556 = C278."""
    for si in range(8):
        m.sw(0x98CA + 2 * si, 0x9912 + 0x26 * si)
    m.sw(0xC240, 0x9A42)
    m.sw(0x9558, 0xC274)
    m.sw(0x9556, 0xC278)


def F_37869(m):
    """New campaign: player record (C240 <- 17C8, 0x44 bytes), pilot records (9912 <- 180C, 0x156),
    high score table (0x40ba8), pointers (0x367a0)."""
    m.d[0xC240:0xC240 + 0x44] = m.d[0x17C8:0x17C8 + 0x44]
    m.d[0x9912:0x9912 + 0x156] = m.d[0x180C:0x180C + 0x156]
    F_40ba8(m)
    F_367a0(m)


def score_place(m, score):
    """Start of 0x4120e: the player's score (his entry, else 9DCC) lower than score -> written and
    sorted (0x40b68) -> his place, else -1."""
    k = F_40b42(m, PLAYER)
    cur = s32(m.l(0x9DCC)) if k == -1 else _score(m, k)
    if cur < s32(score):
        return F_40b68(m, PLAYER, score)
    return -1
