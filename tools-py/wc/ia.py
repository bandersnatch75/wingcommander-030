#!/usr/bin/env python3
# Modele de l'IA des ships de l'original (docs/analysis.md, "IA des ships") : fonctions de
# decision ecrites d'after le code, sur une copy du segment des payload (DGROUP) ; verifiees une
# a une contre l'original sur des step reels (tools-py/wc/check_ia.py : DGROUP entier et value
# rendue identiques). Les names F_xxxxx renvoient a l'offset de la function inside WC.EXE.
import struct
import flight
from flight import fmul, fdiv, s32, m16, div16

# tableaux par objet (DGROUP)
POS, SPEED, RIGHT, TOP, FRONT = 0xA9C2, 0xCAE2, 0xAEB6, 0xB1B6, 0xB4B6
TYPE, STATE, CLASS, RADIUS, SCREEN_X = 0xBD1A, 0xCA56, 0xBFF8, 0xC3B0, 0xACC4
SETPOINT, TIMER, FLAG_BITS = 0xB9F6, 0xC68A, 0xC38C
AIMED_PITCH, AIMED_YAW, AIMED_ROLL = 0xC6BE, 0xC378, 0xB8E2
VEC_TMP, DIR_TMP = 0xBAF6, 0x913E        # vector to la target, direction normalisee
DIST, COS_I, COS_J = 0xCE96, 0xB854, 0xACC2
THREAT, DELAY_THREAT = 0x9E2E, 0x9E18    # par objet : menace la plus near, delay (step)


class Mem:
    """Copie du segment des payload ; words / words longs / raw signes, vecteurs."""

    def __init__(self, d, tables):
        self.d = bytearray(d)
        self.t = tables                  # flight.Tables (WC.EXE)
        self.sounds = None                 # poignees rendues par le pilote du sound (iterateur)
        self.displays = None           # ecritures des fonctions d'display (iterateur)
        self.entrees = None              # rendus du module d'entrees (iterateur)
        self.keyboard = (0, 0, 0)         # Ctrl, Alt, Maj (table des touches de l'int 9)

    def entree(self, kind):
        """Module d'entrees de l'original (0xcfc : file d'evenements, states des commandes, cursor ;
        outside model) : enregistrement following, du kind expected ; ses ecritures en memoire (sound
        state) sont rejouees ; rend (value, evenement). Genres : keyboard, peek (0xcfc:0x7d0),
        poll (0xd8e:0xa), state (0xcfc:0x795), d8d (0xd8d:0), cursor (0xb87:6)."""
        e = next(self.entrees, None) if self.entrees is not None else None
        if e is None or e[0] != kind:
            raise NonModelise("entree %s" % kind)
        for a, v in e[1]:
            self.d[a] = v
        return e[2], e[3]

    def display(self, off, *args):
        """Fonction d'display du cockpit (wctext, voyants, voix : outside model) : ses ecritures
        en memoire, relevees sur l'original, sont rejouees ; rend sa value."""
        e = next(self.displays, None) if self.displays is not None else None
        if e is None or e[0] != off:
            raise NonModelise("display 0x%x" % off + (" (releve : 0x%x)" % e[0] if e else " (releve done)"))
        for a, v in e[1]:
            self.d[a] = v
        self.dx_display = e[3] if len(e) > 3 else 0
        return e[2]

    def display_l(self, off, *args):
        """Comme display, pour une function qui rend un word long (dx:ax)."""
        ax = self.display(off, *args)
        return ((self.dx_display & 0xFFFF) << 16) | (ax & 0xFFFF)

    def sound(self):
        """Poignee rendue par le pilote du sound (0xb343, outside model : il n'written que inside sound
        state, DGROUP:7700-79FF)."""
        v = next(self.sounds, None) if self.sounds is not None else None
        if v is None:
            raise NonModelise("pilote du sound")
        return v

    def w(self, a):
        return struct.unpack_from("<h", self.d, a & 0xFFFF)[0]

    def sw(self, a, v):
        struct.pack_into("<H", self.d, a & 0xFFFF, v & 0xFFFF)

    def l(self, a):
        return struct.unpack_from("<i", self.d, a & 0xFFFF)[0]

    def sl(self, a, v):
        struct.pack_into("<I", self.d, a & 0xFFFF, v & 0xFFFFFFFF)

    def b(self, a):
        return struct.unpack_from("<b", self.d, a & 0xFFFF)[0]

    def sb(self, a, v):
        self.d[a & 0xFFFF] = v & 0xFF

    def vec(self, a):
        return list(struct.unpack_from("<3i", self.d, a & 0xFFFF))

    def svec(self, a, v):
        struct.pack_into("<3I", self.d, a & 0xFFFF, *[c & 0xFFFFFFFF for c in v])

    def image(self):
        """Image d'une cinematique (pilote automatique : after chaque 0x6ca0) ; sur le Falcon,
        montree a sa cadence (hook_image)."""

    # tableaux par objet
    def o(self, base, i):
        return self.w(base + 2 * i)

    def so(self, base, i, v):
        self.sw(base + 2 * i, v)


def pv(i):
    return POS + 12 * i


# --- primitives sur la memoire --------------------------------------------------------------
def v_minus(m, a, b, out):               # 0x27038 : out = b - a
    va, vb = m.vec(a), m.vec(b)
    m.svec(out, [s32(vb[k] - va[k]) for k in range(3)])


def v_plus(m, a, b, out):                # 0x26faa : out = a + b
    va, vb = m.vec(a), m.vec(b)
    m.svec(out, [s32(va[k] + vb[k]) for k in range(3)])


def v_times(m, a, s, out):                # 0x2707f : out = a x s (fmul)
    m.svec(out, [fmul(c, s) for c in m.vec(a)])


def v_scal(m, a, b):                     # 0x273f4
    return flight.dot(m.vec(a), m.vec(b))


def v_long(m, a):                        # 0x8e41
    return m.t.length(m.vec(a))


def v_norm(m, a):                        # 0x2754f : 1 si normalise, 0 si nul
    v = m.vec(a)
    n = s32(m.t.length(v))
    if n == 0:
        return 0
    m.svec(a, [fdiv(c, n) for c in v])
    return 1


def v_neg(m, a):                         # 0x26f69
    m.svec(a, [s32(-c) for c in m.vec(a)])


def en_word(x):                           # 0x26d7c : 24.8 -> entier 16 bits sature
    x = s32(x)
    if x < -0x7FFF00:
        return -0x7FFF
    if x > 0x7FFF00:
        return 0x7FFF
    return m16(x >> 8)


def sign(x):                            # 0x26e6d : -256, 0, 256 (24.8)
    return -256 if x < 0 else (256 if x > 0 else 0)


def angle180(a):                         # 0x26ea1 (rest du C : sign du dividende)
    r = a - int(a / 360) * 360
    if r < -180:
        r += 360
    if r > 180:
        r -= 360
    return r


def mini(a, b):                          # 0x70a0
    return a if a < b else b


def maxi(a, b):                          # 0x70b2
    return a if a > b else b


def random(m, n):                        # 0x86b6 (state DGROUP:3BD0 / 3BD2)
    e = ((m.w(0x3BD0) & 0xFFFF) << 16) | (m.w(0x3BD2) & 0xFFFF)
    v, e = flight.random(e, n & 0xFFFF)
    m.sw(0x3BD0, e >> 16)
    m.sw(0x3BD2, e)
    return v


# --- perception (110B) -----------------------------------------------------------------------
def F_27de1(m, i, p):
    """Vecteur de l'objet i au point p (address d'un vector) -> VEC_TMP ; rend la distance
    (entier) moins le rayon de i."""
    pt = m.vec(p) if isinstance(p, int) else p      # (address, ou vector)
    m.svec(VEC_TMP, [s32(b - a) for a, b in zip(m.vec(pv(i)), pt)])
    return m16(en_word(v_long(m, VEC_TMP)) - m.o(RADIUS, i))


def F_27e1d(m, i, j):
    """Distance between i et j, rayons deduits."""
    return m16(F_27de1(m, i, pv(j)) - m.o(RADIUS, j))


def F_27e41(m, i, p):
    """Vers le point p : DIST = distance - 2 rayons de i (sic), DIR_TMP = direction normalisee,
    COS_I = cos(before de i, direction) x 100 (16 bits, >> 8 arithmetique)."""
    m.sw(DIST, m16(F_27de1(m, i, p) - m.o(RADIUS, i)))
    m.svec(DIR_TMP, m.vec(VEC_TMP))
    v_norm(m, DIR_TMP)
    m.sw(COS_I, m16(m16(v_scal(m, DIR_TMP, FRONT + 12 * i)) * 100) >> 8)


def F_27ead(m, i, j):
    """Perception de la target j par i : comme 0x27e41 to j, DIST - rayon de j, puis COS_J =
    cos(before de j, direction de j to i) x 100."""
    F_27e41(m, i, pv(j))
    m.sw(DIST, m16(m.w(DIST) - m.o(RADIUS, j)))
    v_neg(m, DIR_TMP)
    m.sw(COS_J, m16(m16(v_scal(m, DIR_TMP, FRONT + 12 * j)) * 100) >> 8)


# --- flags, states (11E9) -------------------------------------------------------------------
def F_44df8(m, i, mask):
    return 1 if m.o(FLAG_BITS, i) & mask else 0


def F_44e25(m, i, mask):
    m.so(FLAG_BITS, i, m.o(FLAG_BITS, i) | mask)


def F_44e3f(m, i):
    m.so(FLAG_BITS, i, 0)
    m.sb(0xC854 + i, -1)
    m.so(0xBE26, i, 0)


def F_4588f(m, i, s):
    e = m.o(STATE, i)
    if e < 7 or e < s:
        m.so(STATE, i, s)
    if m.o(STATE, i) == 8 and F_44df8(m, i, 1):
        m.so(STATE, i, -1)


def F_2d1c9(m, i):
    for a in (AIMED_YAW, AIMED_PITCH, AIMED_ROLL):
        m.so(a, i, 0)


def F_44e62(m, i, j):
    """Reaction a la menace j : nouvelle menace -> angles vises remis a 0 ; mode BE26 = 3,
    flag 1, timer 0, state -1 (0x4588f)."""
    if m.b(0xC854 + i) != j:
        m.sb(0xC854 + i, j)
        F_2d1c9(m, i)
    m.so(0xBE26, i, 3)
    F_44e25(m, i, 1)
    m.so(TIMER, i, 0)
    F_4588f(m, i, -1)


# --- menaces (11E9) ---------------------------------------------------------------------------
def F_44f12(m, i, s):
    """Delai (step) before que s passe a moins de R = rayons + 30 de i ; 0x7FFF trop far
    (> R + 1500), 0x7FBC without speed relative, 25 / 0x7D00 si le point le plus near au delay
    estime rest outside de R ; sinon recherche par dichotomie."""
    R = m16(m.o(RADIUS, i) + m.o(RADIUS, s) + 30)
    d = [s32(b - a) for a, b in zip(m.vec(pv(i)), m.vec(pv(s)))]
    L = s32(m.t.length(d))
    if s32((R << 8) + 0x5DC00) < L:
        return 0x7FFF
    v = [s32(b - a) for a, b in zip(m.vec(SPEED + 12 * i), m.vec(SPEED + 12 * s))]
    W = s32(m.t.length(v))
    if W == 0:
        return 0x7FBC
    T = en_word(fdiv(L, W))
    if T >= 30:
        return T

    def near(k):
        p = [s32(d[c] + fmul(v[c], s32(k << 8))) for c in range(3)]
        return en_word(s32(m.t.length(p)))
    dist = near(T)
    if dist > R:
        return 25 if m16(R + R) >> 4 > dist else 0x7D00
    k, found = 0, False
    while not found and k < T:
        k = m16(k + maxi(m16(T - k) >> 1, 1))
        if near(k) <= R:
            found = True
    return k


def F_450f5(m, i, s):
    if m.o(THREAT, i) == s:
        return m.o(DELAY_THREAT, i)
    if s < 10 and m.o(THREAT, s) == i:
        return m.o(DELAY_THREAT, s)
    if m.o(TYPE, s) == 9 and (m.o(SCREEN_X, s) == -0x7FFF or m.o(SCREEN_X, i) == -0x7FFF):
        return 0x7FFF
    return F_44f12(m, i, s)


def F_45162(m, i):
    """Menace la plus near (delay < 30) parmi les objects de type >= 9 sauf 11 : rangee en
    THREAT / DELAY_THREAT ; rend sound number ou -1."""
    best, delay = -1, 30
    for s in range(61):
        if s == i or m.o(TYPE, s) < 9 or m.o(TYPE, s) == 11:
            continue
        t = F_450f5(m, i, s)
        if t < delay:
            delay, best = t, s
    if best != -1:
        m.so(THREAT, i, best)
        m.so(DELAY_THREAT, i, delay)
    return best


def F_45353(m, j):
    """Premier ship (0-9) en flight (type >= 12 et state != 9, ou type 1) dont la target
    (DGROUP:C974 + 2 i) est j ; rend sound number ou -1 (aussi en DGROUP:9E14)."""
    m.sw(0x9E14, -1)
    if j == -1:
        return -1
    for s in range(10):
        t = m.o(TYPE, s)
        if (t >= 12 and m.o(STATE, s) != 9) or t == 1:
            if m.o(0xC974, s) == j:
                m.sw(0x9E14, s)
                return s
    return m.w(0x9E14)


# --- setpoint (1135) --------------------------------------------------------------------------
def F_2d09b(m, i, delta):
    m.sl(SETPOINT + 4 * i, flight.change_setpoint(m.l(SETPOINT + 4 * i), delta, m.o(0xAE60, i)))


def F_2d124(m, i, wanted):
    """Consigne to la speed wanted (24.8), d'au plus l'acceleration de la ship_class (x 2 si le
    flag 1 est leve)."""
    a = flight.acceleration(m.t, i, m.o(CLASS, i), m.b(0xD1A2 + i))
    d = s32(wanted - m.l(SETPOINT + 4 * i))
    if F_44df8(m, i, 1):
        a = s32(a * 2)
    if m16(abs(m16(d))) > a:                # (value absolue du word bas)
        d = fmul(sign(d), a)
    F_2d09b(m, i, d)


def F_2d1ed(m, i):
    return en_word(m.t.length(m.vec(SPEED + 12 * i)))


# --- speed wanted (11E9), virages ------------------------------------------------------------
def F_4596c(m, i):                       # setpoint to la speed maximale
    F_2d124(m, i, s32(m.o(0xAE60, i) << 8))


def F_458e1(m, i):                       # setpoint to 0
    F_2d124(m, i, 0)


def F_44eb2(m, i):
    m.so(0xBE26, i, m.o(0xBE26, i) - 1)
    if m.o(0xBE26, i) <= 0:
        F_44e3f(m, i)
    else:
        F_44e25(m, i, 2)


def F_44ee4(m, i):
    """Vrai si l'state n'est step 1 et |speed| <= speed maximale."""
    if m.o(STATE, i) == 1:
        return 0
    return 1 if F_2d1ed(m, i) <= m.o(0xAE60, i) else 0


def F_45440(m, i):                       # true si les trois angles vises sont nuls
    return 1 if (m.o(AIMED_ROLL, i) | m.o(AIMED_YAW, i) | m.o(AIMED_PITCH, i)) == 0 else 0


def F_43ed8(m, i, a):
    """Virage au random : yaw a, yaw -a, pitch a, pitch -a."""
    r = random(m, 3)
    if r == 0:
        m.so(AIMED_YAW, i, a)
    elif r == 1:
        m.so(AIMED_YAW, i, -a)
    elif r == 2:
        m.so(AIMED_PITCH, i, a)
    elif r == 3:
        m.so(AIMED_PITCH, i, -a)


def F_27cc0(m, rel, out, i):             # repere de l'objet i (camera)
    v = m.vec(rel)
    m.svec(out, [flight.dot(v, m.vec(a + 12 * i)) for a in (RIGHT, TOP, FRONT)])


def _frame(m, i, p):
    rel = [s32(a - b) for a, b in zip(p, m.vec(pv(i)))]
    return [flight.dot(rel, m.vec(a + 12 * i)) for a in (RIGHT, TOP, FRONT)]


def F_43bc7(m, i, j, k, a):
    """Virage par rapport a la position de j predite a k step, view de i : gap surtout
    vertical (|y| > |x|) -> yaw = a (-a si x < 0) ; sinon pitch = a (-a si y > 0)."""
    m.so(AIMED_ROLL, i, 0)
    p = [s32(c + fmul(v, s32(k << 8))) for c, v in zip(m.vec(pv(j)), m.vec(SPEED + 12 * j))]
    x, y, z = _frame(m, i, p)
    if abs(y) > abs(x):
        m.so(AIMED_YAW, i, -a if x < 0 else a)
    else:
        m.so(AIMED_PITCH, i, -a if y > 0 else a)


def F_43af5(m, i, j, a):
    """Comme 0x43bc7 a un step, axes echanges : |x| < |y| -> yaw = a (-a si x > 0) ; sinon
    pitch = a (-a si y > 0)."""
    m.so(AIMED_ROLL, i, 0)
    p = [s32(c + v) for c, v in zip(m.vec(pv(j)), m.vec(SPEED + 12 * j))]
    x, y, z = _frame(m, i, p)
    if abs(x) < abs(y):
        m.so(AIMED_YAW, i, -a if x > 0 else a)
    else:
        m.so(AIMED_PITCH, i, -a if y > 0 else a)


def F_2f80d(m, i, n):                    # afterburner (flight.afterburner)
    o = {"i": i, "state": m.o(STATE, i), "timer": m.o(TIMER, i), "speed": m.vec(SPEED + 12 * i),
         "ship_class": m.o(CLASS, i), "d1a2": m.b(0xD1A2 + i), "drapeaux_c38c": m.o(FLAG_BITS, i)}
    o = flight.afterburner(m.t, o, n)
    m.so(STATE, i, o["state"])
    m.so(TIMER, i, o["timer"])


# --- reaction, esquive, sequenceur (11DF) ------------------------------------------------------
def F_43cb3(m, i):
    """Esquive de la menace (octet C854 + i) : plus de menace -> flags effaces ; delay >= 30
    -> speed maximale et decompte BE26 ; sinon selon les cosine : fuir en freinant, accelerer
    ou afterburner, puis virage (0x43ed8 si la menace arrive de face, sinon 0x43bc7)."""
    j = m.b(0xC854 + i)
    if j == -1:
        F_44e3f(m, i)
        return
    delay = F_450f5(m, i, j)
    if delay >= 30:
        F_4596c(m, i)
        F_44eb2(m, i)
        return
    F_27e41(m, i, pv(j))
    ci, cj = m.w(COS_I), m.w(COS_J)
    if ci > 75:
        if cj < -70:
            F_458e1(m, i)
        else:
            F_4596c(m, i)
    elif ci < -70 and F_44ee4(m, i):
        F_2f80d(m, i, 8)
    else:
        F_4596c(m, i)
    if F_45440(m, i):
        if m.w(COS_I) < -60 and m.w(COS_J) > 60:
            F_43ed8(m, i, 14)
        else:
            F_43bc7(m, i, j, delay >> 1, maxi(mini(m.w(COS_I), 25), 0))


def F_43db7(m, i):
    j = F_45162(m, i)
    if j != -1:
        F_44e62(m, i, j)
    if F_44df8(m, i, 1):
        F_43cb3(m, i)
    return F_44df8(m, i, 1)


def F_43e01(m, i):
    """Sequenceur : 1 si occupe (state 9, reaction en cours, manoeuvre step done : octet C9B0 + i
    decompte) ; 0 when une nouvelle decision est due (C236 + i + 1, C9B0 recharge de CA4C)."""
    if m.o(STATE, i) == 9:
        return 1
    if m.o(TYPE, i) != 13 and F_43db7(m, i):
        return 1
    m.sb(0xC9B0 + i, m.b(0xC9B0 + i) - 1)
    if m.b(0xC9B0 + i) > 0:
        return 1
    m.sb(0xC236 + i, m.b(0xC236 + i) + 1)
    m.sb(0xC9B0 + i, m.b(0xCA4C + i))
    return 0


class NonModelise(Exception):
    """Branche de l'original step encore modelisee (rencontree : comptee a part par check_ia)."""


# --- random du runtime C, sante, interpolation ------------------------------------------------
TARGET, TEAM, MANOEUVRE, PILOT = 0xC284, 0xBE94, 0xC69E, 0xC94C
AGGRESSION, SITUATION = 0xBE4E, 0x31C4


def c_rand(m):
    """rand() de Turbo C (0x2276) : seed 32 bits DGROUP:87F2 (bas) / 87F4 (haut) x 0x015A4E35
    + 1 ; rend le word haut & 0x7FFF."""
    g = ((m.w(0x87F4) & 0xFFFF) << 16) | (m.w(0x87F2) & 0xFFFF)
    g = (g * 0x015A4E35 + 1) & 0xFFFFFFFF
    m.sw(0x87F2, g)
    m.sw(0x87F4, g >> 16)
    return (g >> 16) & 0x7FFF


def percent(m):                         # (rand() x 100) / 0x8000
    return c_rand(m) * 100 // 0x8000


def F_4646e(m, i):
    """Sante (pourcentage) : boucliers et blindage (DGROUP:C85E + 8 i, 4 words) ponderes par la
    ship_class (+0x5F, +0x61, +0x63, +0x65), plus 26 - degats (octet D22C + i) x 26 / (+0x10)."""
    if m.o(TYPE, i) < 12:
        return 100
    rec = 0x49DC + 0x6F * m.o(CLASS, i)
    c = lambda k: struct.unpack_from("<h", m.t.d, rec + k)[0]
    s = 0
    for k, (f, field) in enumerate(((23, 0x5F), (27, 0x61), (12, 0x63), (12, 0x65))):
        s = m16(s + div16(m16(m.w(0xC85E + 8 * i + 2 * k) * f), c(field)))
    return m16(s + 26 - div16(m16(m.b(0xD22C + i) * 26), c(0x10)))


def F_46435(m, x0, x1, x, y0, y1):       # interpolation lineaire bornee
    if x < x0:
        return y0
    if x > x1:
        return y1
    return m16(div16(m16(m16(y1 - y0) * m16(x - x0)), m16(x1 - x0)) + y0)


# --- states des manoeuvres (11E9) ---------------------------------------------------------------
def F_45841(m, i, man):                  # engage la manoeuvre man
    m.so(MANOEUVRE, i, man)
    m.sb(0xBEA8 + i, 0)
    m.so(0xC34E, i, 0)


def F_457fa(m, i, v):
    F_45841(m, i, -1)
    m.so(0xC364, i, v)
    m.sb(TARGET + i, -1)


def F_457a6(m, i, mode):                 # change de mode tactique
    F_2d1c9(m, i)
    F_457fa(m, i, -1)
    m.so(0xCDE2, i, mode)


def F_45589(m, j):                       # un ship de type 11 aimed-t-il j ?
    for s in range(10):
        if m.o(TYPE, s) == 11 and m.b(TARGET + s) == j:
            return 1
    return 0


def F_451dd(m, j):                       # target absente, step un chasseur, ou en manoeuvre 9
    if j == -1 or m.o(TYPE, j) < 12 or m.o(MANOEUVRE, j) == 9:
        return 1
    return 0


def F_45f97(m, k):
    if k == -1 or m.b(0x6EA6 + 0x2A * k) in (3, 2):
        return 1
    return 0


def F_2f637(m, i, v):
    n = m.b(0xC472 + 0x33 * i)
    for s in range(max(n, 0)):
        if m.w(0xC473 + 0x33 * i + 5 * s) == v:
            return s
    return -1


def F_46513(m, i):
    return F_2f637(m, i, 0x21)


def _enemy_alive(m, s, i):
    return m.o(TYPE, s) >= 12 and m.o(STATE, s) != 9 and m.o(TEAM, s) != m.o(TEAM, i)


def F_45afa(m, i, dmax):                 # un enemy a moins de dmax ?
    m.sw(0xCA4A, -1)
    for s in range(10):
        if _enemy_alive(m, s, i):
            d = F_27e1d(m, i, s)
            m.sw(DIST, d)
            if d < dmax:
                m.sw(0xCA4A, s)
                return 1
    return 0


def F_45cb9(m, j, dmax):                 # un enemy de j le aimed a moins de dmax (non sign) ?
    for s in range(10):
        if _enemy_alive(m, s, j) and m.b(TARGET + s) == j:
            d = F_27e1d(m, s, j)
            m.sw(DIST, d)
            if (d & 0xFFFF) < (dmax & 0xFFFF):
                m.sw(0xCA4A, s)
                return 1
    m.sw(0xCA4A, -1)
    return 0


def F_45a56(m, i, dmax):                 # enemy le plus near (distance non signee < dmax)
    m.sw(DIST, 0)
    m.sw(0xCA4A, -1)
    for s in range(10):
        if _enemy_alive(m, s, i):
            d = F_27de1(m, s, pv(i))
            if (d & 0xFFFF) < (dmax & 0xFFFF):
                if m.w(0xCA4A) == -1 or d < m.w(DIST):
                    m.sw(0xCA4A, s)
                    m.sw(DIST, d)
    c = m.w(0xCA4A)
    if c != -1:
        F_27ead(m, i, c)
        m.sw(DIST, F_27e1d(m, i, c))
    return m.w(0xCA4A)


def F_4546b(m, a, b):                    # b est derriere a, le nez sur lui, a moins de 7 000
    F_27ead(m, a, b)
    return 1 if m.w(COS_I) < -60 and m.w(COS_J) > 85 and m.w(DIST) < 7000 else 0


def F_45500(m, j):                       # un enemy de j le prend en chasse ?
    for s in range(10):
        if _enemy_alive(m, s, j) and m.b(TARGET + s) == j and F_4546b(m, j, s):
            return s
    return -1


def F_46388(m, i):                       # la target rest-t-elle valable ?
    c = m.b(TARGET + i)
    if F_451dd(m, c) == 0 and m.o(TEAM, c) != m.o(TEAM, i):
        return 1
    return 0


def F_43e60(m, i):
    """Nouvelle target : equipe 1, une fois sur deux, le player s'il est a moins de 5 000 et que
    personne ne le serre deja ; sinon l'enemy le plus near a moins de 16 000."""
    if m.o(TEAM, i) == 1 and percent(m) < 50 and not F_45cb9(m, 0, 16000) \
            and F_27e1d(m, i, 0) < 5000:
        m.sb(TARGET + i, 0)
        return
    m.sb(TARGET + i, F_45a56(m, i, 16000))


def F_42069(m, i):
    s = F_45500(m, i)
    if s != -1 and m.b(TARGET + i) != s:
        m.sb(TARGET + i, s)
    elif not F_46388(m, i):
        F_43e60(m, i)
    return m.b(TARGET + i)


def F_420b3(m, i):
    """Choix de la target (order 2) : celle du leader (DGROUP:D3E6 + 2 i, par 0x45353) si la sante
    le permet, sinon 0x42069."""
    p = F_45353(m, m.o(0xD3E6, i))
    if p == -1:
        m.sb(TARGET + i, F_42069(m, i))
        return m.b(TARGET + i)
    if m.o(TYPE, p) == 1 or F_45f97(m, m.o(0xD3E6, i)):
        F_42069(m, i)
        return m.b(TARGET + i)
    h = F_4646e(m, i)
    threshold = m16(70 - 15 * maxi(mini(m.o(PILOT, i), 4), 0))
    if h > threshold:
        m.sb(TARGET + i, p)
        if m.o(TEAM, p) == m.o(TEAM, i):
            m.sb(TARGET + i, -1)
        return m.b(TARGET + i)
    if F_46388(m, i) and percent(m) > 3:
        F_42069(m, i)
        return m.b(TARGET + i)
    m.sb(TARGET + i, p)
    return m.b(TARGET + i)


# --- choice de la manoeuvre (11DF) ---------------------------------------------------------------
def F_44541(m, i):                       # agressivite (octet BE4E + i) en 3 niveaux
    a = m.b(AGGRESSION + i)
    return 0 if a < 15 else (1 if a < 30 else 2)


def F_44565(m, i):                       # manoeuvre au random inside la lst du pilote
    p = m.w(0x3200 + 2 * m.o(PILOT, i)) & 0xFFFF
    n = 0
    while m.d[(p + n) & 0xFFFF] != 0xFF:
        n += 1
    return m.b(p + random(m, n))


def F_44740(m, tab, i):
    """Ligne de table (3 raw : threshold, manoeuvre A, B) : on kept la manoeuvre en cours si
    elle est A ou B (sinon 10 % de changer si A et B < 45 ; 5 % de toute facon) ; un changement
    tire A si random(100) < threshold, sinon B."""
    cur = m.o(MANOEUVRE, i)
    change = cur == -1
    p0, p1, p2 = m.b(tab), m.b(tab + 1), m.b(tab + 2)
    if p1 != cur and p2 != cur:
        if percent(m) < 10 and p1 < 45 and p2 < 45:
            change = True
    if not change and random(m, 100) < 5:
        change = True
    if change:
        cur = p1 if random(m, 100) < p0 else p2
    return cur


def F_447f2(m, i, sit):
    tab = m16(0x3627 + m.o(PILOT, i) * 0x51 + sit * 9 + F_44541(m, i) * 3)
    r = F_44740(m, tab, i)
    if r == 0x2D:
        return 0x1D
    if r == 0x2E:
        return F_44565(m, i)
    return r


def F_44596(m, i, sit):
    """Manoeuvre d'un pilote without table (pilote -1, equipe != 1) selon la situation."""
    new = 1 if random(m, 100) < 3 or m.o(MANOEUVRE, i) == -1 else 0
    if F_44541(m, i) == 2:
        return 0x15
    if m.w(SITUATION + 2 * i) == sit or random(m, 100) < 20:
        if sit in (0, 3, 4, 7) and not new:
            return m.o(MANOEUVRE, i)
    level = m.o(PILOT, i)
    if sit == 0:
        if m.o(TYPE, m.b(TARGET + i)) == 13:
            return 0x1D
        if percent(m) < m16(level * 5 + 60):
            return 0x28
        return F_44565(m, i)
    if sit == 1:
        return 0xE
    if sit == 2:
        return 0x27
    if sit == 3:
        if F_46513(m, i) != -1 and percent(m) < 10:
            return 0x16
        return F_44565(m, i)
    if sit == 4:
        if random(m, 100) < m16(level * 20 + 30):
            return 0x1D
        return F_44565(m, i)
    if sit == 5:
        return 0x1A
    if sit == 6:
        return 0xF if level >= 2 else 0xD
    if sit == 7:
        return F_44565(m, i)
    if sit == 8:
        return 0x2A
    return 0xE


def F_44859(m, i, sit):
    cur = m.o(MANOEUVRE, i)
    k = m.b(0xD1A2 + i)
    if k == -1:
        if m.o(TEAM, i) == 1:
            r = F_447f2(m, i, sit)
        else:
            r = F_44596(m, i, sit)
    else:
        tab = m16(0x320A + k * 0x51 + sit * 9 + F_44541(m, i) * 3)
        r = F_44740(m, tab, i)
    if cur != r:
        F_45841(m, i, r)


def _octet(v):
    return ((v + 0x80) & 0xFF) - 0x80


def F_448ed(m, i, sit):
    """Agressivite (octet BE4E + i) selon la situation et la sante."""
    level = m.o(PILOT, i)
    base = m.b(0x37BC + level)
    a = m.b(AGGRESSION + i)
    if sit in (-1, 2):
        a = _octet(a - m.b(0x37CE + level))
    elif sit in (3, 4, 7):
        a = _octet(a + base)
    elif sit == 5:
        a = _octet(a - base)
    elif sit == 6:
        a = _octet(a + _octet(base * 2))
    elif sit == 8:
        a = _octet(div16(a, 2))
    m.sb(AGGRESSION + i, a)
    h = F_4646e(m, i)
    a = m.b(AGGRESSION + i)
    if h < 40:
        a = _octet(a + _octet(base * 2))
    elif h < 75:
        a = _octet(mini(m16(a + base), 28))
    else:
        a = _octet(mini(a, 7))
    m.sb(AGGRESSION + i, a)
    if sit == 6 and m.b(AGGRESSION + i) >= 30:
        m.sb(AGGRESSION + i, 29)
    if m.b(AGGRESSION + i) < 0:
        m.sb(AGGRESSION + i, 0)


def F_444c9(m, i):
    if i < 12:
        return
    if m.b(0x37BC + m.o(PILOT, i)) == 0:
        h = 100
    else:
        h = F_4646e(m, i)
    if h < 30:
        v = 30
    elif h < 75:
        v = F_46435(m, 30, 74, h, 29, 15)
    else:
        v = F_46435(m, 75, 100, h, 14, 0)
    m.sb(AGGRESSION + i, v)


def F_449d4(m, i):
    """Situation tactique vis-a-vis de la target (DGROUP:31C4 + 2 i), puis agressivite et
    manoeuvre : -1 plus de target, 1 target lente, 2 far (> 8 000), 3 elle me colle (cos < -60,
    sound nez sur me, < 7 000), 4 face a face, 5 je la colle, 6 aimed par un type 11, 7 compteur
    C942, 8 target en state 9, 0 sinon."""
    c = m.b(TARGET + i)
    agr0 = m.b(AGGRESSION + i)
    sit, without = -1, 0
    if F_45589(m, i):
        sit = 6
    elif F_451dd(m, c):
        without = 1
    elif m.o(STATE, c) == 9:
        sit = 8
    else:
        sit = 0
        F_27ead(m, i, c)
        if m.w(DIST) > 8000:
            sit = 2
        elif m.b(0xC942 + i) > 0:
            sit = 7
        elif m.w(COS_I) > 55 and m.w(COS_J) < -55:
            sit = 5
        elif m.w(COS_I) > 75 and m.w(COS_J) > 75:
            sit = 4
        elif m.w(COS_I) < -60 and m.w(COS_J) > 85 and m.w(DIST) < 7000:
            sit = 3
        elif m.l(SETPOINT + 4 * c) < 0x14:
            sit = 1
    F_448ed(m, i, sit)
    if sit != -1:
        F_44859(m, i, sit)
    if sit == -1 and without:
        if not F_45afa(m, i, 16000):
            F_457a6(m, i, -1)
        else:
            F_43e60(m, i)
        F_444c9(m, i)
    if i == m.w(0x662C) and m.o(TYPE, 0) == 12 and m.b(0xD236 + m.w(0x662C)) == -1:
        # (l'ailier designe : message radio when il devient agressif, ou rarement when le
        # player faiblit)
        if agr0 < 15 and m.b(AGGRESSION + i) >= 15:
            F_24410(m, i, 4)
        else:
            h0 = F_4646e(m, 0)
            if c_rand(m) * 1000 // 0x8000 < 4 and h0 < 35:
                F_24410(m, i, 8 if F_4646e(m, i) > h0 else 4)
    m.sw(SITUATION + 2 * i, sit)


# --- arithmetique du runtime, angles (residents) ---------------------------------------------
def lmul(a, b):                          # 0:358d (32 bits gardes)
    return s32(a * b)


def ldiv(a, b):                          # 0:35c8 (troncature to 0)
    q = abs(a) // abs(b)
    return s32(q if (a < 0) == (b < 0) else -q)


def cdiv(a, b):                          # idiv 16 bits
    q = abs(a) // abs(b)
    return m16(q if (a < 0) == (b < 0) else -q)


def F_8cd1(m, a, b):
    """Racine entiere de a^2 + b^2 (total 64 bits) par paires de bits, le rest kept 32 bits
    comme l'original (grandes valeurs : 1 ou 2 de plus ou de moins que la root exacte) ; laisse
    0 en DGROUP:3F4A-3F51 (total decalee) et compte les calls en 3F52."""
    for k in range(4):
        m.sw(0x3F4A + 2 * k, 0)
    m.sw(0x3F52, m.w(0x3F52) + 1)
    n = (a * a + b * b) & 0xFFFFFFFFFFFFFFFF
    root, rest = 0, 0
    for _ in range(32):
        rest = ((rest << 2) | (n >> 62)) & 0xFFFFFFFF
        n = (n << 2) & 0xFFFFFFFFFFFFFFFF
        root = (root << 1) & 0xFFFFFFFF
        trial = ((root << 1) | 1) & 0xFFFFFFFF
        if trial <= rest:
            rest -= trial
            root = (root + 1) & 0xFFFFFFFF
    return s32(root)


def _angle_table(m, x):
    """Mot bas de x, value absolue ; (indice, negatif) ou None outside table (|x| > 0x100)."""
    a = m16(x)
    neg = a < 0
    if neg:
        a = m16(-a)
    if (a & 0xFFFF) > 0x100:
        return a, neg, None
    return a, neg, m.w(0x3D48 + 2 * a)


def F_8ba1(m, x):                        # arc sinus (degres) ; |x| > 1 : |x| render tel quel
    a, neg, t = _angle_table(m, x)
    if t is None:
        return a
    r = m16(90 - t)
    return m16(360 - r) if neg else r


def F_8bcb(m, x):                        # arc cosine (degres)
    a, neg, t = _angle_table(m, x)
    if t is None:
        return a
    return m16(180 - t) if neg else t


# --- aim (110B) ------------------------------------------------------------------------------
def _spherical(m, v):                    # 0x27262 : length, azimut, elevation
    L = s32(m.t.length(v))
    if L == 0:
        return L, None, None
    az = F_8bcb(m, fdiv(v[2], F_8cd1(m, v[0], v[2])))
    if v[0] < 0:
        az = m16(-az)
    return L, az, m16(F_8bcb(m, fdiv(v[1], L)) - 90)


def F_27262(m, v, out):
    L, az, el = _spherical(m, m.vec(v))
    m.sl(out, L)
    if L:
        m.sw(out + 4, az)
        m.sw(out + 6, el)


def _aim(m, i, k, v, mode, p_yaw, p_pitch):
    """0x28026 : angles de yaw et de pitch pour amener le nez de i sur le vector v (world),
    a k degres near ; mode 1 (octet B84A + i) : par azimut / elevation ; 1 si v est nul."""
    c = [flight.dot(v, m.vec(a + 12 * i)) for a in (RIGHT, TOP, FRONT)]
    if mode == 1:
        L, a, b = _spherical(m, c)
        if L == 0:
            return 1
        a = m16(a - k) if a > 0 else m16(a + k)
    else:
        L = s32(m.t.length(c))
        if L == 0:
            return 1
        a = F_8ba1(m, fdiv(c[0], F_8cd1(m, c[0], c[2])))
        b = m16(-F_8ba1(m, fdiv(c[1], L)))
        if c[2] < 0:                     # target derriere
            a = m16(-a)
            b = m16(b + 180) if b > 0 else m16(b - 180)
        b = m16(b - k) if b > 0 else m16(b + k)
    m.sw(p_yaw, angle180(m16(-a)))
    m.sw(p_pitch, angle180(m16(-b)))
    return 0


def F_28026(m, i, k, v, mode, p_yaw, p_pitch):
    return _aim(m, i, k, m.vec(v), mode, p_yaw, p_pitch)


def _aim_vec(m, i, k, v):              # 0x28149
    return _aim(m, i, k, v, m.b(0xB84A + i), AIMED_YAW + 2 * i, AIMED_PITCH + 2 * i)


def F_28149(m, i, k, v):
    _aim_vec(m, i, k, m.vec(v))


def _aim_point(m, i, p):               # 0x28177
    _aim_vec(m, i, 0, [s32(a - b) for a, b in zip(p, m.vec(pv(i)))])


def F_28177(m, i, p):
    _aim_point(m, i, m.vec(p))


def F_281ac(m, i, j):                    # aim l'objet j
    _aim_point(m, i, m.vec(pv(j)))


def _shift(m, p, v, k):                # 0x26cb5 : p + v normalise x k (k entier)
    if k == 0:
        return p
    v = flight.normalise(m.t, v)
    return [s32(a + fmul(c, s32(m16(k) << 8))) for a, c in zip(p, v)]


def F_28205(m, i, j):                    # aim derriere j (rayon + 500)
    _aim_point(m, i, _shift(m, m.vec(pv(j)), m.vec(FRONT + 12 * j),
                                m16(-m16(m.o(RADIUS, j) + 500))))


def F_28268(m, i, j):                    # aim au-dessus de j
    _aim_point(m, i, _shift(m, m.vec(pv(j)), m.vec(TOP + 12 * j), m16(m.o(RADIUS, j) + 500)))


# --- execution des manoeuvres (1205, 11E9) ------------------------------------------------------
def F_465f0(m, d):                       # distance de securite (DGROUP:9E46)
    m.sw(0x9E46, d)


def F_465fb(m, i):                       # over de la manoeuvre
    F_4588f(m, i, -1)
    F_45841(m, i, -1)


def F_45865(m, i, man):
    if m.o(MANOEUVRE, i) != man:
        F_45841(m, i, man)
        F_2d1c9(m, i)


def F_46709(m, i):                       # stage suivante (octet BEA8 + i)
    if m.o(MANOEUVRE, i) != -1:
        m.sb(0xBEA8 + i, m.b(0xBEA8 + i) + 1)


def F_4593e(m, i):                       # setpoint to la speed de croisiere de la ship_class
    F_2d124(m, i, s32(m.w(0x49DC + 0x6F * m.o(CLASS, i) + 0x16) << 8))


def F_45a3b(m, dmin):                    # la target est near et me tourne le dos
    return 1 if m.w(DIST) < dmin and m.w(COS_J) < -50 else 0


def F_44b9c(m, i, d):                    # tenir la distance d (sinon la speed de la target)
    if m.w(DIST) > d:
        F_4596c(m, i)
    elif m.w(DIST) < d:
        F_458e1(m, i)
    else:
        F_2d124(m, i, m.l(SETPOINT + 4 * m.b(TARGET + i)))


def F_476b7(m, i, j):
    """Manoeuvre 2 (degagement) : first step, virage (0x43af5) ; ensuite, au-dela de 3 rayons
    de j -> virage au random et over ; virage done -> nouveau virage ; afterburner near de la target (ou 1 fois
    sur 10), sinon speed maximale."""
    if m.b(0xBEA8 + i) == 0:
        F_43af5(m, i, j, 40 if m.w(COS_I) > 80 else 10)
        F_46709(m, i)
        return
    if m16(m.o(RADIUS, j) * 3) < m.w(DIST):     # assez far : virage au random et over
        F_43ed8(m, i, 8)
        F_465fb(m, i)
        return
    if F_45440(m, i):
        if m.w(COS_I) > 80:
            F_43af5(m, i, j, 40)
        elif m.w(COS_I) < -65 or random(m, 100) < 4:
            F_43ed8(m, i, 16)
    if (m.w(DIST) <= m.w(0x9E46) or random(m, 100) < 10) and F_44ee4(m, i):
        F_2f80d(m, i, 10)
    else:
        F_4596c(m, i)


def F_4754c(m, i, j, a):
    """Lacet de -35 / +35 en alternance (pitch a / -a), cycle de 6 stages ; over a l'stage 12."""
    di = 1
    F_4596c(m, i)
    n = m.b(0xBEA8 + i)
    r = n - int(n / 6) * 6
    if r == 0:
        m.so(AIMED_YAW, i, -35)
        m.so(AIMED_PITCH, i, a)
    elif r == 3:
        m.so(AIMED_YAW, i, 35)
        m.so(AIMED_PITCH, i, -a)
    elif r in (1, 4):
        di = F_45440(m, i)
        m.so(0xC34E, i, 0)
    elif r in (2, 5):
        m.so(0xC34E, i, m.o(0xC34E, i) + 1)
        di = 1 if m.o(0xC34E, i) >= 4 else 0
    if m.b(0xBEA8 + i) >= 12:
        F_465fb(m, i)
    if di:
        F_46709(m, i)


def F_47602(m, i, j):                    # manoeuvre 24
    F_4754c(m, i, j, 0)


def F_47304(m, i, j):
    """Manoeuvre 29 (poursuite) : speed de croisiere ; virage done -> aim j ; shot."""
    F_4593e(m, i)
    di = 1 if m.o(AIMED_PITCH, i) == 0 and m.o(AIMED_YAW, i) == 0 else 0
    if di:
        F_27ead(m, i, j)
        F_281ac(m, i, j)
    F_45c3f(m, i, 0 if di else 1)


def F_46f4d(m, i, j):                    # manoeuvre 39 : aim j a speed maximale
    if F_451dd(m, j):
        F_465fb(m, i)
        return
    F_4596c(m, i)
    if F_45440(m, i):
        F_281ac(m, i, j)
    if random(m, 100) < 4:
        F_43ed8(m, i, 5)


def F_470dc(m, i, j):                    # serrer j (distance rayons) et shoot
    if F_45440(m, i):
        F_281ac(m, i, j)
    F_44b9c(m, i, m16(m16(m.o(RADIUS, i) * 6) + m.o(RADIUS, j)) >> 1)
    F_45c3f(m, i, 1)


def F_4712d(m, i, j):
    """Manoeuvre 40 : derriere j et near -> 0x470dc ; sinon se placer au-dessus (j me fait
    face) ou derriere lui, a speed maximale."""
    if F_451dd(m, j):
        F_465fb(m, i)
    elif F_45a3b(m, m16(m.o(RADIUS, j) + 2000)):
        F_470dc(m, i, j)
    else:
        F_4596c(m, i)
        if F_45440(m, i):
            if m.w(COS_J) > 80:
                F_28268(m, i, j)
            else:
                F_28205(m, i, j)


def F_46ca9(m, i, j):                    # manoeuvre 12 : afterburner puis demi-turn
    n = m.b(0xBEA8 + i)
    if n == 0:
        F_2f80d(m, i, 10)
        F_46709(m, i)
    elif n == 1:
        if m.o(STATE, i) == -1:
            m.so(AIMED_YAW, i, 180)
            F_46709(m, i)
    elif F_45440(m, i):
        F_465fb(m, i)


def F_46fab(m, i, j):                    # manoeuvre 17 : quart de turn
    if m.b(0xBEA8 + i) == 0:
        m.so(AIMED_YAW, i, 90)
        F_46709(m, i)
    elif F_45440(m, i):
        F_465fb(m, i)


def F_46902(m, i, j):                    # manoeuvre 8 : deux demi-turns en pitch
    F_4593e(m, i)
    n = m.b(0xBEA8 + i)
    if n in (0, 2):
        m.so(AIMED_PITCH, i, 180)
        F_46709(m, i)
    elif n == 1:
        if F_45440(m, i):
            F_46709(m, i)
        F_4593e(m, i)
    elif n == 3:
        if F_45440(m, i):
            F_465fb(m, i)
    else:
        F_465fb(m, i)


def F_46d0a(m, i, j):                    # manoeuvre 19 : afterburner jusqu'a sound terme
    if m.b(0xBEA8 + i) == 0:
        F_2f80d(m, i, 10)
        F_46709(m, i)
    elif m.o(STATE, i) == -1:
        F_465fb(m, i)


def F_47372(m, i, j):                    # manoeuvres 27, 30, 36, 45
    if m.w(COS_J) < 80:
        F_47304(m, i, j)
    else:
        F_4712d(m, i, j)


def F_47397(m, i, j):
    """Manoeuvre 18 : contre un type 13, 0x47372 ; sinon aim j, croisiere au-dela de 3 000
    (sinon setpoint to 0), et shoot."""
    if m.o(TYPE, j) == 13:
        F_47372(m, i, j)
        return
    if F_45440(m, i):
        F_281ac(m, i, j)
    if m.w(DIST) > 3000:
        F_4593e(m, i)
    else:
        F_458e1(m, i)
    F_45c3f(m, i, 1)


def F_474d6(m, i, j):
    """Manoeuvre 37 : over au-dela de 2 000 ; sub 700, afterburner (si possible), sinon
    speed maximale ; j ahead -> virage to lui (0x43af5, au plus 20)."""
    if m.w(DIST) > 2000:
        F_465fb(m, i)
        return
    if m.w(DIST) < 700 and F_44ee4(m, i):
        F_2f80d(m, i, 10)
    else:
        F_4596c(m, i)
    if m.w(COS_I) > 0 and F_45440(m, i):
        F_43af5(m, i, j, mini(20, m.w(COS_I)))


def F_46e03(m, i, j):                    # manoeuvre 15 : demi-turn en yaw, d'un cote au random
    F_4596c(m, i)
    if m.b(0xBEA8 + i) == 0:
        m.so(AIMED_YAW, i, m16((random(m, 2) * 2 - 1) * 180))
        F_46709(m, i)
    elif F_45440(m, i):
        F_465fb(m, i)


def F_473f4(m, i, j):                    # manoeuvre 31 : tonneau (roll 45) en attendant le shot
    if m.o(0xBB8E, i) > 0:
        m.so(AIMED_ROLL, i, 45)
    else:
        F_47304(m, i, j)


def F_47280(m, i, j):
    """Manoeuvre 41 : virage au random, puis afterburner ; relance du virage tant que j est
    inside l'axis (cos > 95)."""
    n = m.b(0xBEA8 + i)
    if n == 0:
        F_43ed8(m, i, 10)
        F_46709(m, i)
    elif n == 1:
        if F_45440(m, i):
            F_2f80d(m, i, 10)
            F_46709(m, i)
        else:
            F_4596c(m, i)
    elif m.o(STATE, i) == -1:
        F_465fb(m, i)
    elif m.w(COS_I) > 95:
        F_43ed8(m, i, 10)


def F_46fe6(m, i, j):                    # manoeuvre 23 : quart de turn de l'other cote
    if m.b(0xBEA8 + i) == 0:
        m.so(AIMED_YAW, i, -90)
        F_46709(m, i)
    elif F_45440(m, i):
        F_465fb(m, i)


def F_2f67e(m, i):                       # shot de la premiere weapon de categorie 11
    k = 0
    while k < m.b(_weapon(i, 0)):
        if m.w(_class(m.w(_weapon(i, k) + 1)) + 2) == 11:
            return F_2f228(m, i, k)
        k += 1
    return -1


def F_2f87d(m, i):                       # state 3 pour 10 step
    m.so(TIMER, i, 10)
    F_4588f(m, i, 3)


def F_44de3(m, n):                       # random(2 n) - n
    return m16(random(m, m16(n * 2)) - n)


def F_26bda(m, i):                       # word long +0x1C de la ship_class (+1/3 si octet D1A2 > 8)
    v = m.l(_class(m.o(CLASS, i)) + 0x1C)
    if i < 10 and m.b(0xD1A2 + i) > 8:
        v = s32(v + ldiv(v, 3))
    return v


def F_4522e(m, i, lim):                  # angles de yaw et de pitch bornes a +-lim
    for a in (AIMED_YAW, AIMED_PITCH):
        if m.o(a, i) > lim:
            m.so(a, i, lim)
        elif m.o(a, i) < m16(-lim):
            m.so(a, i, -lim)


def F_27f90(m, i, j):                    # roll pour aligner le haut de i sur celui de j
    v = flight.normalise(m.t, [flight.dot(m.vec(TOP + 12 * i), m.vec(RIGHT + 12 * j)),
                             flight.dot(m.vec(TOP + 12 * i), m.vec(TOP + 12 * j)), 0])
    a = F_8bcb(m, v[1])
    if v[0] >= 0:
        a = m16(360 - a)
    return angle180(a)


def F_44018(m, i, d, c):
    """Consigne to c (word long) : directement si l'gap est couvert en d / speed step a
    l'acceleration +0x1C ; sinon step de 0x100 ou de cette acceleration."""
    q = (d & 0xFFFF) // (maxi(en_word(m.l(SETPOINT + 4 * i)), 1) & 0xFFFF)
    e = lmul(F_26bda(m, i), q)
    h = s32(e - abs(s32(c - m.l(SETPOINT + 4 * i))))
    if h <= 0:
        F_2d124(m, i, c)
    elif h < 0x3200:
        F_2d09b(m, i, 0x100)
    else:
        F_2d09b(m, i, F_26bda(m, i))


def _formation(m, i, p, j):              # 0x440ed : p est un vector
    flag = 0
    c = maxi(s32(m.l(SETPOINT + 4 * j) - 0x200), 0)
    t1 = [fmul(x, lmul(15, m.l(SETPOINT + 4 * j))) for x in m.vec(FRONT + 12 * j)]
    t2 = [s32(a + b) for a, b in zip(p, t1)]
    F_27e41(m, i, t2)
    cos1 = m.w(COS_I)
    F_27e41(m, i, p)
    if m.w(COS_I) < 0:
        F_2d124(m, i, 0)
        if cdiv(m.w(DIST), maxi(en_word(m.l(SETPOINT + 4 * j)), 1)) > 0x31:
            flag = 1
    elif m.w(DIST) > 175 and F_45440(m, i):
        flag = 1
    F_44018(m, i, m.w(DIST), c)
    if m.w(COS_I) > 85 and m.w(DIST) > 175:
        m.so(AIMED_ROLL, i, F_27f90(m, i, j))
    if flag:
        _aim_vec(m, i, 0, m.vec(VEC_TMP))
    if m.w(DIST) < 175:
        if cos1 > 90:                    # en place : axes et speed de j
            F_27bc4(m, j, i)
            F_2d1c9(m, i)
            F_2d124(m, i, m.l(SETPOINT + 4 * j))
            return
        _aim_vec(m, i, 0, t1)
    if m.w(DIST) < 600:
        F_4522e(m, i, 10)


def F_440ed(m, i, p, j):
    _formation(m, i, m.vec(p), j)


def F_459ae(m, j, k, out):               # point a k ahead j
    m.svec(out, [s32(a + fmul(c, s32((k & 0xFFFF) << 8)))
                 for a, c in zip(m.vec(pv(j)), m.vec(FRONT + 12 * j))])


def F_45299(m, case):
    """Un ami (equipe 1) en flight : 0 whole ami ; 1 ami step en order 5 a moins de 16 000 du player ;
    2 ami en mode 4 ou 6."""
    for s in range(10):
        if m.o(TYPE, s) < 12 or m.o(STATE, s) == 9 or m.o(TEAM, s) != 1:
            continue
        if case == 0:
            return 1
        if case == 1 and m.o(0xAE4C, s) != 5 and F_27e1d(m, 0, s) < 16000:
            return 1
        if case == 2 and m.o(0xCDE2, s) in (4, 6):
            return 1
    if case == 1:
        F_2e008(m)
    return 0


def F_4573c(m, i, o):                    # nouvel order
    if o == 5 and m.o(TEAM, i) == 1:
        F_45299(m, 1)
    F_457a6(m, i, -1)
    m.so(0xAE4C, i, o)


def F_453a9(m, i):
    """Fuite (order 5) sauf si l'option 3077 est mise ou qu'un type 13 de l'equipe est la
    (agressivite 0, over de la manoeuvre) ; rend 1 si elle est ordonnee."""
    found = m.w(0x3077) != 0 or any(
        m.o(TYPE, s) == 13 and m.o(STATE, s) != 9 and m.o(TEAM, s) == m.o(TEAM, i)
        for s in range(10))
    if found:
        m.sb(AGGRESSION + i, 0)
        F_465fb(m, i)
        return 0
    F_4573c(m, i, 5)
    if i == m.w(0x662C):
        F_24410(m, i, 9)
    return 1


def F_4680a(m, i, j):                    # manoeuvre 4 : speed maximale, C34E step
    F_4596c(m, i)
    n = m.o(0xC34E, i)
    m.so(0xC34E, i, n - 1)
    if n < 1:
        F_465fb(m, i)


def F_468c3(m, i, j):                    # manoeuvre 5 : speed de croisiere un step
    F_4593e(m, i)
    if m.o(0xC34E, i) == 0:
        m.so(0xC34E, i, 2)
    m.so(0xC34E, i, m.o(0xC34E, i) - 1)
    if m.o(0xC34E, i) <= 1:
        F_465fb(m, i)


def F_47238(m, i, j):                    # manoeuvre 6 : aim, leurre si j est ahead et near
    F_4596c(m, i)
    if F_45440(m, i):
        F_281ac(m, i, j)
    if m.w(COS_I) > 75 and m.w(DIST) < 6000:
        F_2f67e(m, i)
        F_465fb(m, i)


def F_46d45(m, i, j):                    # manoeuvres 7, 20 : big virage puis afterburner
    n = m.b(0xBEA8 + i)
    if n == 0:
        F_43ed8(m, i, 90)
        F_46709(m, i)
    elif n == 1:
        if F_45440(m, i):
            F_2f80d(m, i, 10)
            F_46709(m, i)
        else:
            F_4596c(m, i)
    elif n == 2 and m.o(STATE, i) == -1:
        F_465fb(m, i)


def F_46988(m, i, j):                    # manoeuvre 9 : states 5 puis 3
    di = 1
    n = m.b(0xBEA8 + i)
    if n == 0:
        F_4588f(m, i, 5)
    elif n in (1, 3):
        m.so(0xC34E, i, m.o(0xC34E, i) + 1)
        di = 1 if m.o(0xC34E, i) > 3 else 0
        if di and n == 1:
            m.so(0xC34E, i, 0)
        elif di:
            F_465fb(m, i)
    elif n == 2:
        F_2f87d(m, i)
    if di:
        F_46709(m, i)


def F_46a25(m, i, j):
    """Manoeuvre 10 (11 stages) : se placer ahead j (point a 2 x distance sur sound axis), a sa
    speed ; manoeuvre 43 si far ; tirs ; finit en manoeuvre 14."""
    di = 1
    n = m.b(0xBEA8 + i)
    if n == 0:
        m.so(0xC34E, i, m.o(0xC34E, i) + 1)
        if m.o(0xC34E, i) < 4:
            F_2d124(m, i, m.l(SETPOINT + 4 * j))
            k = s32(m16(m.w(DIST) << 1))
            _aim_point(m, i, [s32(a + fmul(c, k))
                                for a, c in zip(m.vec(pv(j)), m.vec(FRONT + 12 * j))])
            di = 0
        else:
            m.so(0xC34E, i, 0)
    elif n == 1:
        F_2d1c9(m, i)
        if not F_45a3b(m, 1000):
            F_45841(m, i, 0x2B)
            m.sb(0xBEA8 + i, 10)
            di = 0
    elif n == 3:
        d = s32(m.l(SETPOINT + 4 * i) - m.l(SETPOINT + 4 * j))
        if s32(abs(d)) < 0x200:
            F_2d124(m, i, m.l(SETPOINT + 4 * j))
            di = 0
    elif n == 4:
        F_4588f(m, i, 5)
    elif n == 5:
        F_2d1c9(m, i)
        F_281ac(m, i, j)
    elif n in (6, 9):
        di = F_45440(m, i)
    elif n == 7:
        if m.w(COS_I) > 85:
            F_2ea1d(m, i, j)
        m.so(0xC34E, i, m.o(0xC34E, i) + 1)
        if m.o(0xC34E, i) <= 5:
            di = 0
    elif n == 8:
        F_43ed8(m, i, 35)
    elif n == 10:
        F_4588f(m, i, -1)
        F_45841(m, i, 0xE)
    if di:
        F_46709(m, i)


def F_46bfe(m, i, j):                    # manoeuvre 11 : virage, waiting, aim si j me tourne
    di = 1                               # le dos (state 5)
    n = m.b(0xBEA8 + i)
    if n == 0:
        F_43ed8(m, i, 90)
    elif n == 1:
        m.so(0xC34E, i, m.o(0xC34E, i) + 1)
        di = 1 if m.o(0xC34E, i) > 2 else 0
    elif n == 2:
        di = 1 if m.w(COS_J) <= 80 else 0
        if not di:
            F_465fb(m, i)
        else:
            F_4588f(m, i, 5)
            F_281ac(m, i, j)
    elif n == 3:
        if F_45440(m, i):
            F_465fb(m, i)
    if di:
        F_46709(m, i)


def F_4666f(m, i, j):                    # manoeuvre 13 : 20 step d'gaps au random
    m.so(0xC34E, i, m.o(0xC34E, i) + 1)
    if m.o(0xC34E, i) > 20:
        F_465fb(m, i)
        return
    F_4596c(m, i)
    if F_45440(m, i):
        r = random(m, 2)
        if r == 0:
            m.so(AIMED_YAW, i, m16(F_44de3(m, 6) * 5))
        elif r == 1:
            m.so(AIMED_PITCH, i, m16(F_44de3(m, 6) * 5))
        else:
            m.so(AIMED_ROLL, i, m16(F_44de3(m, 10) * 5))


def F_46db4(m, i, j):                    # manoeuvre 14 : demi-tonneau
    if m.b(0xBEA8 + i) == 0:
        F_46709(m, i)
        m.so(AIMED_ROLL, i, m16((random(m, 2) * 2 - 1) * 180))
    elif m.o(AIMED_ROLL, i) == 0:
        F_465fb(m, i)
    else:
        F_4596c(m, i)


def F_46e55(m, i, j):                    # manoeuvre 16 : virages et postcombustions (6 stages)
    di = 1
    n = m.b(0xBEA8 + i)
    if n == 0:
        m.so(AIMED_YAW, i, m16((random(m, 2) * 2 - 1) * 120))
        F_2f80d(m, i, 5)
    elif n == 1:
        di = F_45440(m, i)
        F_4596c(m, i)
    elif n == 2:
        F_2f87d(m, i)
        m.so(AIMED_YAW, i, m16((random(m, 2) * 2 - 1) * 45))
    elif n == 3:
        di = 1 if F_2d1ed(m, i) <= m.w(_class(m.o(CLASS, i)) + 0x16) else 0
    elif n == 4:
        di = F_45440(m, i)
    elif n == 5:
        F_2f80d(m, i, 10)
    elif F_44ee4(m, i):
        F_465fb(m, i)
    if di:
        F_46709(m, i)


def F_477c6(m, i, j):                    # manoeuvre 21
    F_453a9(m, i)


def F_46884(m, i, j):                    # manoeuvre 22 : missile au-dela de 1 500
    k = F_46513(m, i) if m.w(DIST) > 1500 else -1
    if k != -1:
        F_2f228(m, i, k)
    F_4596c(m, i)
    F_465fb(m, i)


def F_47021(m, i, j):                    # manoeuvre 25 : state 5, pitch 15 puis -30
    n = m.b(0xBEA8 + i)
    if n == 0:
        F_4588f(m, i, 5)
        F_46709(m, i)
    elif n == 1:
        m.so(AIMED_PITCH, i, 15)
        if percent(m) < 50:
            F_46709(m, i)
    else:
        m.so(AIMED_PITCH, i, -30)
        if percent(m) < 50:
            m.so(0xC34E, i, m.o(0xC34E, i) + 1)
            if m.o(0xC34E, i) < 10:
                m.sb(0xBEA8 + i, 1)
            else:
                F_465fb(m, i)


def F_471a4(m, i, j):                    # manoeuvre 28 : poursuite, leurre au random
    if F_45440(m, i):
        F_281ac(m, i, j)
    F_4593e(m, i)
    for s in range(10):
        if m.b(0xC30E + s) == i and m.o(TYPE, s) == 11:
            F_45841(m, i, 0x1D)
            return
    cj = m.w(COS_J)
    if m.w(COS_I) > 85 and m.w(DIST) < 6000 and (cj > 80 or cj < -80) and random(m, 5) == 0:
        F_2f67e(m, i)
        F_465fb(m, i)


def F_47420(m, i, j):                    # manoeuvre 32 : riposte a un type 11 qui me aimed
    if not F_45589(m, i):
        F_465fb(m, i)
        return
    c = m.w(0xCA4A)
    F_27ead(m, i, c)
    if m.w(COS_I) < 0:
        F_45841(m, i, 16)
        F_46e55(m, i, j)
    elif m.w(COS_I) < 80:
        F_45841(m, i, 12)
        F_46ca9(m, i, j)
    else:
        F_281ac(m, i, c)
        if m.w(DIST) < 8000:
            F_2ea1d(m, i, m.b(TARGET + i))


def F_474ac(m, i, j):                    # manoeuvre 33 : aim j a speed maximale
    F_4596c(m, i)
    if F_45440(m, i):
        F_281ac(m, i, j)


def F_47617(m, i, j):                    # manoeuvre 34
    F_4754c(m, i, j, 35)


def F_46722(m, i, j):                    # manoeuvre 35 (4 stages)
    n = m.b(0xBEA8 + i)
    if n == 0:
        if m.w(DIST) >= 750:
            m.so(0xC34E, i, m.o(0xC34E, i) + 1)
            if m.o(0xC34E, i) <= 10:
                return
        F_46709(m, i)
        m.so(0xC34E, i, 0)
    elif n == 1:
        F_43ed8(m, i, 45)
        F_46709(m, i)
    elif n == 2:
        m.so(0xC34E, i, m.o(0xC34E, i) + 1)
        if m.o(0xC34E, i) > 5:
            m.sb(0xBEA8 + i, 0)
            m.so(0xC34E, i, 0)
        if m.w(COS_J) < 75:
            F_46709(m, i)
    elif n == 3:
        _aim_vec(m, i, 0, m.vec(VEC_TMP))
        F_2d124(m, i, 0x500)
        if m.w(COS_I) > 10:
            F_45841(m, i, 0x1A)
        if m.w(DIST) > 1500 or m.w(COS_J) > 80:
            F_465fb(m, i)


def F_4762d(m, i, j):                    # manoeuvre 38 : zigzags de 20 degres, 8 stages
    F_4596c(m, i)
    if F_45440(m, i):
        m.so(0xC34E, i, m.o(0xC34E, i) - 1)
        if m.o(0xC34E, i) <= 0:
            n = m.b(0xBEA8 + i)
            r = n - int(n / 4) * 4
            if r == 0:
                m.so(AIMED_YAW, i, -20)
            elif r == 2:
                m.so(AIMED_YAW, i, 20)
            elif r in (1, 3):
                m.so(AIMED_ROLL, i, 20)
            m.so(0xC34E, i, 4)
            F_46709(m, i)
    if m.b(0xBEA8 + i) > 8:
        F_465fb(m, i)


def F_4661e(m, i, j):
    """Manoeuvre 42 : aim j et tonneau complet ; la over (state de j == 9) ne vient jamais :
    le code compare (state == 0) a 9."""
    if F_45440(m, i):
        _aim_point(m, i, m.vec(pv(j)))
        m.so(AIMED_ROLL, i, 360)


def F_46834(m, i, j):                    # manoeuvre 43 : en formation a 900 ahead j
    p = [s32(a + fmul(c, 900 << 8)) for a, c in zip(m.vec(pv(j)), m.vec(FRONT + 12 * j))]
    _formation(m, i, p, j)
    if F_45a3b(m, 1000):
        F_45841(m, i, m.b(0xBEA8 + i))   # (sic : le number de l'stage)


def _nothing(m, i, j):                      # manoeuvres 0, 1
    pass


def _finish(m, i, j):                     # manoeuvres 3, 46
    F_465fb(m, i)


def F_4779e(m, i, j):                    # manoeuvre 44
    m.sb(AGGRESSION + i, 0)
    F_465fb(m, i)


# manoeuvre -> function (table de pointeurs DGROUP:38BB, 47 entrees)
MANOEUVRES = {0: _nothing, 1: _nothing, 2: F_476b7, 3: _finish, 4: F_4680a, 5: F_468c3, 6: F_47238,
              7: F_46d45, 8: F_46902, 9: F_46988, 10: F_46a25, 11: F_46bfe, 12: F_46ca9,
              13: F_4666f, 14: F_46db4, 15: F_46e03, 16: F_46e55, 17: F_46fab, 18: F_47397,
              19: F_46d0a, 20: F_46d45, 21: F_477c6, 22: F_46884, 23: F_46fe6, 24: F_47602,
              25: F_47021, 26: F_470dc, 27: F_47372, 28: F_471a4, 29: F_47304, 30: F_47372,
              31: F_473f4, 32: F_47420, 33: F_474ac, 34: F_47617, 35: F_46722, 36: F_47372,
              37: F_474d6, 38: F_4762d, 39: F_46f4d, 40: F_4712d, 41: F_47280, 42: F_4661e,
              43: F_46834, 44: F_4779e, 45: F_47372, 46: _finish}


def F_477e8(m, i):
    """Execution de la manoeuvre en cours vis-a-vis de la target ; trop near (distance de securite
    9E46, rayons) -> manoeuvre 2 ; sinon over au random (octet 388C + manoeuvre, en %)."""
    c = m.b(TARGET + i)
    old = m.o(MANOEUVRE, i)
    m.sb(0x9E44, m.b(0x388C + old))
    F_27ead(m, i, c)
    d = m.w(DIST)
    r = m16(m.o(RADIUS, i) << 2) if m.w(COS_J) < 0 else m16(m.o(RADIUS, i) * 6)
    F_465f0(m, m16(r + m.o(RADIUS, c)) >> 1)
    man = m.o(MANOEUVRE, i)
    if F_451dd(m, c):
        if man == 2:
            F_476b7(m, i, c)
        elif man in (0x19, 0x2A):
            MANOEUVRES[man](m, i, c)
        else:
            F_465fb(m, i)
    elif 0 <= man < 0x2F:
        MANOEUVRES[man](m, i, c)
    else:
        F_465fb(m, i)
    if d < m.w(0x9E46):
        F_45865(m, i, 2)
    elif m.o(MANOEUVRE, i) == old and random(m, 100) < (m.b(0x9E44) & 0xFF):
        F_465fb(m, i)


# --- shot (1135, 110B) ---------------------------------------------------------------------------
def _weapon(i, k):                         # emplacement k de i : +1 type, +3 point de departure, +5 ready
    return 0xC472 + 0x33 * i + 5 * k


def _class(typ):                        # fiche de la ship_class (DGROUP:49DC, 0x6F raw)
    return 0x49DC + 0x6F * typ


def F_2e92d(m, a, t):                    # first objet (< 0x40) tire par a, de type t
    for s in range(0x40):
        if m.b(0xC30E + s) == a and m.o(TYPE, s) == t:
            return s
    return -1


def F_2e960(m, a, t, c):                 # idem parmi 0-9, de target c (-1 : toute)
    for s in range(10):
        if m.b(0xC30E + s) == a and m.o(TYPE, s) == t and (c == -1 or m.b(TARGET + s) == c):
            return s
    return -1


def _project(m, a, b):                  # 0x27613 : b x (|a| . cos(a, b))
    r = fmul(s32(m.t.length(a)), flight.dot(b, flight.normalise(m.t, a)))
    return [fmul(c, r) for c in b]


def F_27613(m, a, b, out):
    m.svec(out, _project(m, m.vec(a), m.vec(b)))


def F_27c33(m, i):
    d, h, a = flight.reorthonormalise(m.t, *[m.vec(x + 12 * i) for x in (RIGHT, TOP, FRONT)])
    for x, v in zip((RIGHT, TOP, FRONT), (d, h, a)):
        m.svec(x + 12 * i, v)


def _orient(m, s, p):                  # 0x26c3a : nez de s to le point p
    v = [s32(a - b) for a, b in zip(p, m.vec(pv(s)))]
    while True:                          # 0x8fd6 : moities jusqu'a |c| <= 0xF00
        v = [c >> 1 for c in v]
        if all(-0xF00 <= c <= 0xF00 for c in v):
            break
    m.svec(FRONT + 12 * s, v)
    F_27c33(m, s)


def F_27ae2(m, i):                       # axes du world, rotations nulles
    m.svec(RIGHT + 12 * i, [256, 0, 0])
    m.svec(TOP + 12 * i, [0, 256, 0])
    m.svec(FRONT + 12 * i, [0, 0, 256])
    for a in (0xD1AC, 0xBD9A, 0xBF42):
        m.so(a, i, 0)


def F_27bc4(m, i, s):                    # axes de s = axes de i
    for a in (RIGHT, TOP, FRONT):
        m.svec(a + 12 * s, m.vec(a + 12 * i))


def F_284c7(m, i, n, p):
    """Point de departure n (DGROUP:6302, 3 words) inside le repere de i -> p (produits entiers)."""
    o = [m.w(0x6302 + 6 * n + 2 * k) for k in range(3)]
    ax = [m.vec(a + 12 * i) for a in (RIGHT, TOP, FRONT)]
    m.svec(p, [s32(c + sum(lmul(o[k], ax[k][x]) for k in range(3)))
               for x, c in enumerate(m.vec(pv(i)))])


def F_28668(m, n, s, i):
    F_284c7(m, i, n, pv(s))
    m.sb(0xC30E + s, i)                  # shooter


def F_26ad0(m, s):                       # speed de la ship_class (+1/3 si octet D1A2 > 8)
    v = m.w(_class(m.o(CLASS, s)) + 0x14)
    if s < 10 and m.b(0xD1A2 + s) > 8:
        v = m16(v + cdiv(v, 3))
    return v


REPLACEMENTS = {0x23: 0x22, 0x25: 0x24, 0x27: 0x26, 0x2B: 0x29, 0x2C: 0x2F, 0x31: 0x30,
                0x32: 0x30}


def F_2cacc(m, s, typ, shooter):
    """Fiche de l'objet s d'after la ship_class typ (projectiles : types 8 et 11)."""
    if typ == 0x3B:
        m.so(CLASS, s, 0x3B)
        m.so(TYPE, s, 4)
        return
    if m.l(_class(typ) + 0x67) == 0:   # (word long +0x67 nul : ship_class voisine)
        typ = REPLACEMENTS.get(typ, typ)
    rec = _class(typ)
    m.so(CLASS, s, typ)
    m.so(TYPE, s, m.w(rec + 2))
    m.sl(0xC754 + 4 * s, m.l(0x5901) if typ == 0x28 else m.l(rec + 0x67))
    F_27ae2(m, s)
    m.so(RADIUS, s, m.w(rec + 4))
    m.so(0xC0BA, s, m.w(rec + 6))
    m.so(0xC6D2, s, m.w(rec + 8))
    m.so(0xC9BA, s, m.w(rec + 0x26))
    for a in (0xC17A, 0xB7CA, 0xBEB2):
        m.so(a, s, 0)
    m.sb(0xC30E + s, shooter)
    m.sb(0xC078 + s, -1)
    if m.o(TYPE, s) >= 11:
        m.so(0xBB02, s, 0)
        m.sb(TARGET + s, -1)
        if m.o(TYPE, s) >= 12:
            _record_ship(m, s, rec)
        return
    if m.w(rec + 0x18) == 0:
        m.so(0xBB02, s, m.w(rec + 0x22))
    else:
        m.so(0xC28E, s, 1)
        m.so(0xB976, s, 0)
        F_2b534(m, s)


def F_286e6(m, s):
    """Fin de l'objet s : retire de l'scrn et des lists (DGROUP:7A6, ailier 662C, table 6610
    de 20 raw) ; un ship (0-9) est aussi remis a zero (equipe 2, pilote, manoeuvre,
    flags) ; type 0."""
    if s == -1:
        return
    m.so(SCREEN_X, s, -0x7FFF)
    m.so(0xB862, s, 0)
    for a in (0x7A6, 0x662C):
        if m.w(a) == s:
            m.sw(a, -1)
    for k in range(20):
        if m.b(0x6610 + k) == s:
            m.sb(0x6610 + k, -1)
            break
    if s < 10:
        if m.o(TYPE, s) == 13:           # (images du type 13 rendues, pointeur nul ou non)
            m.display(0x70C4, 0xC754 + 4 * s)
        m.so(TEAM, s, 2)
        m.sb(0xD1A2 + s, -1)
        m.sb(0xD236 + s, -1)
        m.so(MANOEUVRE, s, -1)
        F_44e3f(m, s)
        m.so(0xBFE0, s, -1)
    m.so(TYPE, s, 0)
    m.sl(0xC754 + 4 * s, 0)


def F_2b534(m, s):
    """Pas du script d'animation de s (word +0x18 de la ship_class ; un step every les +0x22, compteur
    C28E, indice B976) : 0x9xxx skip (bruitage 0xD pour les classes 0x2B / 0x2C a l'scrn),
    0xAxxx over de l'objet (0x286e6) ; sinon bits 10-11 : size C6D2 +- size / 64 x (bits 0-5), sinon
    image BB02 = bits 0-5 ; flags B7CA = bits 6-7 / 4."""
    cl = m.o(CLASS, s)
    script = m.w(_class(cl) + 0x18) & 0xFFFF
    if script == 0:
        return
    m.so(0xC28E, s, m.o(0xC28E, s) - 1)
    if m.o(0xC28E, s) > 0:
        return
    m.so(0xC28E, s, m.w(_class(cl) + 0x22))
    word = m.w(script + 2 * m.o(0xB976, s)) & 0xFFFF
    if word & 0xF000 == 0x9000:
        m.so(0xB976, s, word & 0xFFF)
        word = m.w(script + 2 * m.o(0xB976, s)) & 0xFFFF
        if m.o(SCREEN_X, s) != -0x7FFF and m.o(CLASS, s) in (0x2C, 0x2B):
            F_84b2(m, 0xD, s, -1)
    elif word & 0xF000 == 0xA000:
        F_286e6(m, s)
        return
    if word & 0xC00 == 0x400:
        m.so(0xC6D2, s, m.o(0xC6D2, s) + m16(((m.o(0xC6D2, s) & 0xFFFF) >> 6) * (word & 0x3F)))
    elif word & 0xC00 == 0x800:
        m.so(0xC6D2, s, m.o(0xC6D2, s) - m16(((m.o(0xC6D2, s) & 0xFFFF) >> 6) * (word & 0x3F)))
    else:
        word &= 0x3F
        m.so(0xBB02, s, word)
    m.so(0xB7CA, s, (word & 0xC0) >> 2)
    m.so(0xB976, s, m.o(0xB976, s) + 1)


def F_2c8b0(m, s, typ, shooter):
    if s != -1:
        F_2cacc(m, s, typ, shooter)
        m.svec(pv(s), [0, 0, 0])
        m.svec(SPEED + 12 * s, [0, 0, 0])
    return s


def F_2c945(m, typ, shooter):             # objet de type 11 : place free parmi 1-9, equipe 2
    s = next((s for s in range(1, 10) if m.o(TYPE, s) == 0), -1)
    m.sw(0x6607, s)
    if s != -1:
        F_2c8b0(m, s, typ, shooter)
        m.so(TEAM, s, 2)
    return s


def F_2c918(m, typ, shooter):             # projectile : place free parmi 10-60
    s = -1
    for k in range(10, 61):
        if m.o(TYPE, k) == 0:
            m.so(SCREEN_X, k, -0x7FFF)
            s = k
            break
    if s == -1 and shooter == 0:
        s = next((k for k in range(0x22, 0x2A) if m.o(TYPE, k) == 4), -1)
    return F_2c8b0(m, s, typ, shooter)


def F_2c972(m, b, cat):                  # une weapon prete de la categorie cat ?
    for k in range(max(m.b(b), 0)):
        if m.w(_class(m.w(b + 1 + 5 * k)) + 2) == cat and m.b(b + 5 + 5 * k) == 0:
            return 1
    return 0


def F_2c9c0(m, i, k):
    """Retire l'weapon k de la lst de i ; player : si plus aucune weapon de cette categorie n'est
    prete, nouvelle selection (0x24f77 canons : outside model ; 0x24fad missiles, leurres)."""
    b = _weapon(i, 0)
    typ = m.w(b + 1 + 5 * k)
    cat = m.w(_class(typ) + 2)
    n = m.b(b)
    if n - 1 > k:
        for d in range(k, n - 1):
            m.sw(b + 1 + 5 * d, m.w(b + 6 + 5 * d))
            m.sw(b + 3 + 5 * d, m.w(b + 8 + 5 * d))
            m.sb(b + 5 + 5 * d, m.b(b + 10 + 5 * d))
        m.sb(b + 5 * n + 5, 1)
    m.sb(b, n - 1)
    if i == 0:
        if not F_2c972(m, b, cat):
            if cat == 8:
                m.display(0x24F77)
            else:
                m.sw(0x6632, -1)
                F_24fad(m, typ)
        if F_22029(m, 0) == 1:
            m.display(0x221A9)


def F_24fad(m, t):
    """Arme choisie du player (6632) : without choice, la premiere de type t (t = -1 : aucun), sinon
    la premiere qui n'est step un canon ; avec un choice, la suivante (en loop) qui n'est ni un
    canon ni du meme type (octet +5 : 1 l'ancienne, 0 la nouvelle) ; display (0x221a9) si
    l'scrn est en mode 1."""
    n = m.b(_weapon(0, 0))
    j = _octet(m.b(0x6632) + 1)
    if j >= n:
        j = 0
    if m.w(0x6632) == -1:
        if t != -1:
            j = 0
            while j < n:
                if m.w(_weapon(0, j) + 1) == t:
                    m.sb(_weapon(0, j) + 5, 0)
                    m.sw(0x6632, j)
                    break
                j += 1
        if m.w(0x6632) == -1:
            j = 0
            while j < n:
                if m.w(_class(m.w(_weapon(0, j) + 1)) + 2) != 8:
                    m.sb(_weapon(0, j) + 5, 0)
                    m.sw(0x6632, j)
                    break
                j += 1
    else:
        begin = j
        while j != m.w(0x6632):
            typ = m.w(_weapon(0, j) + 1)
            if m.w(_class(typ) + 2) != 8 and m.w(_weapon(0, m.w(0x6632)) + 1) != typ:
                m.sb(_weapon(0, m.w(0x6632)) + 5, 1)
                m.sb(_weapon(0, j) + 5, 0)
                m.sw(0x6632, j)
                break
            j = _octet(j + 1)
            if j >= n:
                j = 0
            if j == begin:
                break
    if F_22029(m, 0) == 1:
        m.display(0x221A9)


def F_2244c(m, k):
    """Arme k du player lancee : departure de l'weapon au cockpit (8D9E type, 76D image (-1 without
    cockpit : 769 | 76B = 0), 8CC2 / 8CC4 position : point d'accroche 6452 + 4 x accroche, + 8DE6
    / 8DE8 ; 76E = 3, 76F = 0), weapon retiree (0x2c9c0), plus d'weapon choisie (6632 = -1)."""
    a = _weapon(0, k)
    typ = m.w(a + 1)
    m.sw(0x8D9E, typ)
    m.sb(0x76D, ((typ & 0xFF) + 0xE8) * 2 + 1)
    h = m.w(a + 3)
    m.sw(0x8CC2, m.w(0x8DE6) + m.w(0x6452 + 4 * h))
    m.sw(0x8CC4, m.w(0x8DE8) + m.w(0x6454 + 4 * h))
    m.sb(0x76E, 3)
    m.sb(0x76F, 0)
    if m.w(0x769) | m.w(0x76B) == 0:
        m.sb(0x76D, 0xFF)
    F_2c9c0(m, 0, k)
    m.sw(0x6632, -1)
    F_24fad(m, typ)


def F_84b2(m, sound, s, prio):
    """Bruitage sound pour l'objet s : volume selon la distance a la camera (DGROUP:AC9E ; rien
    sub 10), panoramique selon l'axis B192 (pour le pilote) ; le pilote (0xb343, outside model) rend une handle, rangee en
    8A8C + 4 s (m.sound)."""
    if m.w(0x772C) == 0 or m.w(0x654) == 0:
        return
    rel = [s32(a - b) for a, b in zip(m.vec(pv(s)), m.vec(0xAC9E))]
    v = maxi(0, m16(0x7F - (ldiv(s32(m.t.length(rel)), 500) >> 8)))
    if v < 10:
        return
    if sound == 8:                         # canons : deux voies (0x40 + compteur & 1)
        m.sw(0x8A82, m.w(0x8A82) + 1)
    m.sl(0x8A8C + 4 * s, m.sound())


def F_2f782(m, i, k, typ, delay):
    """Lancement du missile k de i : objet free (10-60) de la ship_class typ, axes du shooter, au
    point de departure de l'weapon, speed nulle ; delay (BB8E, octet AE75 ; -1 : 20 step) ; l'weapon est
    retiree de la lst. Rend le number du missile ou -1."""
    k = _octet(k)
    s = F_2c918(m, typ, i)
    if s == -1:
        return -1
    F_27bc4(m, i, s)
    F_28668(m, m.w(_weapon(i, k) + 3), s, i)
    if delay == -1:
        delay = 0x14
    m.sb(0xAE75 + s, delay)
    m.so(0xBB8E, s, _octet(delay))
    if i == 0:
        raise NonModelise("missile du player (0x2244c)")
    F_2c9c0(m, i, k)
    return s


def F_2f228(m, i, k):
    """Tir de l'weapon k de i : projectile cree (type 8 : canon, 11 : leurres, mines...) au point de
    departure de l'weapon, speed du shooter projetee sur sound axis + speed propre ; rend sound number."""
    a = _weapon(i, k)
    typ = m.w(a + 1)
    cat = m.w(_class(typ) + 2)
    speed = 10
    if typ == 0x1B:
        typ, cat = 0x18, 8
    if cat == 10:
        return F_2f782(m, i, k, typ, -1)
    s = F_2c945(m, typ, i) if cat == 11 else F_2c918(m, typ, i)
    if s == -1:
        return -1
    rec = _class(typ)
    F_27bc4(m, i, s)
    if cat == 8:
        m.so(0xC17A, s, m.w(rec + 0x10))
        speed = m.w(_class(m.o(CLASS, s)) + 0x14)
        m.so(0xBE3A, i, m.o(0xBE3A, i) - m.w(rec + 0xA))      # energie
    F_28668(m, m.w(a + 3), s, i)
    m.so(0xBB8E, s, m.w(rec + 0xC))
    m.svec(SPEED + 12 * s, _project(m, m.vec(SPEED + 12 * i), m.vec(FRONT + 12 * s)))
    if cat == 8:                         # nez to le point a portee ahead le shooter
        d = m16(lmul(s32(m.l(rec + 0xC) + 5), m.w(rec + 0x14)))
        _orient(m, s, [s32(p + fmul(c, s32(d << 8)))
                         for p, c in zip(m.vec(pv(i)), m.vec(FRONT + 12 * i))])
    v = [fmul(c, s32(speed << 8)) for c in m.vec(FRONT + 12 * s)]
    m.svec(SPEED + 12 * s, [s32(x + y) for x, y in zip(v, m.vec(SPEED + 12 * s))])
    if cat == 11:
        v = [fmul(c, 0xA00) for c in m.vec(TOP + 12 * i)]
        m.svec(SPEED + 12 * s, [s32(x + y) for x, y in zip(v, m.vec(SPEED + 12 * s))])
        if i == 0:
            F_2244c(m, k)
        else:
            F_2c9c0(m, i, k)
        m.so(STATE, s, -1)
        m.so(MANOEUVRE, s, -1)
        m.so(0xC364, s, 1)
        m.so(0xBB8E, s, 5)
        m.sb(0xAE75 + s, 0x14)
        if typ == 0x1C:                  # guide : aimed la position predite de la target
            F_2d1c9(m, s)
            m.sb(TARGET + s, m.b(TARGET + i))
            m.so(0xBB8E, s, 1)
            m.sl(SETPOINT + 4 * s, s32(F_26ad0(m, s) << 8))
            c = m.b(TARGET + s)
            if c != -1:
                rel = [s32(b - a) for a, b in zip(m.vec(pv(i)), m.vec(pv(c)))]
                q = ldiv(s32(m.t.length(rel)), F_26ad0(m, s))
                _orient(m, s, [s32(p + fmul(w, q))
                                 for p, w in zip(m.vec(pv(c)), m.vec(SPEED + 12 * c))])
        elif typ in (0x1D, 0x1F):
            m.sb(TARGET + s, m.b(TARGET + i))
        elif typ == 0x1E:
            m.so(0xBB8E, s, 0xF)
            m.sb(TARGET + s, -1)
    if i != 0:
        m.so(0xBB8E, i, 0xC)             # delay before le shot following
    elif cat == 8:
        m.so(0xBB8E, 0, m.b(0xD42 + typ))
    if 0x18 <= typ <= 0x1F:
        F_84b2(m, 8 if typ < 0x1A else (5 if typ < 0x1C else 1), s, 9)
    return s


def _push(m, i, s, v, k):             # 0x2e9a6 : speed de s le long de v (+ k)
    v = flight.normalise(m.t, v)
    w = _project(m, m.vec(SPEED + 12 * i), v)
    m.svec(SPEED + 12 * s, [s32(fmul(c, s32(m16(k) << 8)) + x) for c, x in zip(v, w)])


THRESHOLDS_CANNON = {0x18: 70, 0x19: 80, 0x1A: 85, 0x1B: 10}    # cosine mini (x 100)


def F_2ea1d(m, i, t):
    """Tirs de i sur t : chaque weapon a portee (portee de la ship_class, reduite si t s'eloigne) ;
    canons si le delay BB8E est ecoule et le nez sur t ; type 11 (leurres...) une fois sur 19 et
    au random selon la distance. Missiles : conditions contradictoires (cos_i >= -50 puis
    < -50), jamais lances ici."""
    ready = m.o(0xBB8E, i) <= 0
    F_27ead(m, i, t)
    dist = m.w(DIST)
    rel = m16(ldiv(lmul(m.w(COS_J), m.l(SETPOINT + 4 * t)), 100) >> 8)
    other = 1 if random(m, 19) == 0 and random(m, 7000) > dist else 0
    if other and F_2e960(m, i, 11, t) != -1:
        other = 0
    k = 0
    while k < m.b(_weapon(i, 0)):
        a = _weapon(i, k)
        typ = m.w(a + 1)
        rec = _class(typ)
        port = m.w(rec + 0x14)
        if rel < 0:
            port = m16(port + cdiv(rel, 100))
        a_range = dist < m16(lmul(port, m.l(rec + 0xC)))
        cat = m.w(rec + 2)
        ci, cj = m.w(COS_I), m.w(COS_J)
        if cat == 8:
            fire = 0
            if ready and a_range and typ in THRESHOLDS_CANNON:
                fire = 1 if ci > THRESHOLDS_CANNON[typ] else 0
            m.sb(a + 5, 0 if fire else 1)
            if fire:
                s = F_2f228(m, i, k)
                if typ == 0x1B:
                    v = [s32(q - p) for p, q in zip(m.vec(pv(s)), m.vec(pv(t)))]
                    _push(m, i, s, v, F_2d1ed(m, s))
        elif cat == 11:
            fire = 0
            if other and a_range and 0x1C <= typ <= 0x1F:
                fire = {0x1C: ci > 97, 0x1D: ci > 40 and cj < -60, 0x1E: True,
                       0x1F: ci > 40}[typ]
            if fire:
                F_2f228(m, i, k)
                other = 0
        k += 1


def F_45c3f(m, i, f):
    """Tir sur la target ; l'ailier designe (DGROUP:662C, pilote != 11) ne tire step when le
    player est inside sound axis (cos > 80)."""
    if i == m.w(0x662C) and m.o(PILOT, i) != 11:
        F_27ead(m, i, 0)
        if m.w(COS_I) > 80:
            return
    F_2ea1d(m, i, m.b(TARGET + i))


# --- racines (11CA) ------------------------------------------------------------------------------
def F_421ac(m, i, c):                    # nouvelle target, situation, manoeuvre
    m.sb(TARGET + i, c)
    F_449d4(m, i)
    F_477e8(m, i)


def F_42c7c(m, i):
    """Chef perdu : order 5 (fuite) si sound group (D3E6 + 2 i) a fui ou ete detruit, sinon
    order 0."""
    F_4573c(m, i, 5 if F_45f97(m, m.o(0xD3E6, i)) else 0)


def F_41f68(m, i):
    """Ordre 5, fuite : nez to le haut du world (le bas pour i impair), afterburner une fois
    sur deux ou s'il rest un enemy a moins de 16 000, sinon speed maximale ; disparait
    (0x286e6) au-dela de 16 000 du player."""
    c = m.o(0xC960, i)
    if not F_451dd(m, c) and m.o(0xAE4C, c) == 5:
        raise NonModelise("escorte en fuite (0x44473)")
    if m.o(TEAM, i) == 0:
        raise NonModelise("navigation (0x41ea8)")
    _aim_vec(m, i, 0, [0, -256 if i & 1 else 256, 0])
    if F_44ee4(m, i) and (percent(m) < 50 or F_45afa(m, i, 16000)):
        F_2f80d(m, i, 40)
    else:
        F_4596c(m, i)
    if F_27e1d(m, i, 0) > 16000:
        F_286e6(m, i)


def F_42df7(m, i):
    """Ordre 2 (combat) : leader perdu -> 0x42c7c ; puis selon le mode tactique (CDE2 + 2 i) : -1
    -> mode 1 ; 4 et 6 -> target (0x420b3) puis 0x421ac ; les others : NonModelise."""
    di = F_45353(m, m.o(0xD3E6, i))
    if di == -1 and m.o(TYPE, -1) != 1:
        F_42c7c(m, i)
    mode = m.o(0xCDE2, i)
    if mode == -1:
        F_457a6(m, i, 1)
    elif mode in (4, 6):
        F_421ac(m, i, F_420b3(m, i))
    elif mode in (1, 8):
        F_42d29(m, i, di)
    else:
        raise NonModelise("mode tactique %d" % mode)


def F_4260f(m, i, dmax, e):
    """Ennemi le plus near a moins de dmax (0x45a56) -> target ; s'il y en a un : stage e (C364)."""
    m.sb(TARGET + i, F_45a56(m, i, dmax))
    if m.b(TARGET + i) != -1:
        m.so(0xC364, i, e)
    return 1 if m.b(TARGET + i) != -1 else 0


def F_425f3(m, i):                       # distance au point de l'order (ADC4 + 0xC i)
    return F_27de1(m, i, 0xADC4 + 0xC * i)


def F_45821(m, i, e):                    # manoeuvre done, stage e
    F_45841(m, i, -1)
    m.so(0xC364, i, e)


GROUP = 0xAE3C                          # lst du leader et de ses ailiers (raw, over -1)


def F_455ef(m, i):                       # group de i : i, puis les ships dont il est le leader
    k = 0
    m.sb(GROUP, i)
    k += 1
    m.sb(GROUP + k, -1)
    for s in range(10):
        if m.o(0xC960, s) == i:
            m.sb(GROUP + k, s)
            k += 1
            m.sb(GROUP + k, -1)


def F_4567e(m, i):
    """Le group de i s'egaille (order 0, target a moins de 10 000) : pour chacun, point de fuite
    CA6A + 0xC s = position + 10 x (position - centre du group), mode tactique 9."""
    F_455ef(m, i)
    n = 0
    while m.b(GROUP + n) != -1:
        n += 1
    total = [0, 0, 0]                    # (0x45629 : centre, inside la stack)
    for k in range(n):
        total = [s32(a + b) for a, b in zip(total, m.vec(pv(m.b(GROUP + k))))]
    c = [fdiv(x, s32(n << 8)) for x in total] if n else total
    for k in range(n):
        s_ = m.b(GROUP + k)
        p = pv(s_)
        d = [s32(b - a) for a, b in zip(c, m.vec(p))]
        d = [fmul(x, 0xA00) for x in d]
        m.svec(0xCA6A + 0xC * s_, [s32(a + b) for a, b in zip(d, m.vec(p))])
        F_2d1c9(m, s_)
        F_457a6(m, s_, 9)


def F_4264a(m, i):
    """Ordre 0, modes 5 et 8 (patrouille, puis attaque), selon l'stage (C364 + 2 i) : 10 croisiere
    to le point de l'order (ADC4 + 0xC i), enemy a moins de 14 000 -> stage 11, a plus de 8 000 du
    point -> 8 ; 8 retour au point (a moins de 3 000 -> 10) ; 11 attaque de la target (perdue :
    nouvelle, sinon 10 ; a moins de 10 000 : 0x4567e) ; -1 -> 11 ; others : mode -1 (0x41e94)."""
    di = m.b(TARGET + i)
    e = m.o(0xC364, i)
    p = 0xADC4 + 0xC * i
    if e == 10:
        F_4593e(m, i)
        if F_4260f(m, i, 0x36B0, 0xB):
            return
        if F_425f3(m, i) > 0x1F40:
            F_457fa(m, i, 8)
    elif e == 8:
        F_4593e(m, i)
        if F_4260f(m, i, 0x36B0, 0xB):
            return
        F_27e41(m, i, p)
        if m.w(DIST) < 0xBB8:
            F_457fa(m, i, 0xA)
        else:
            F_28177(m, i, p)
            F_4522e(m, i, 7)
    elif e == 11:
        F_4596c(m, i)
        if F_451dd(m, di):
            if not F_4260f(m, i, 0x36B0, 0xB):
                F_45821(m, i, 0xA)
        else:
            F_27ead(m, i, di)
            if m.w(DIST) < 0x2710:
                F_4567e(m, i)
            elif F_45440(m, i) & 0xFF:
                F_281ac(m, i, di)
    elif e == -1:
        F_457fa(m, i, 0xB)
    else:
        F_457a6(m, i, -1)                # (0x41e94)


def F_421cd(m, i):
    """Mode 9 (le group s'egaille) : speed maximale, cap sur le point de fuite (CA6A + 0xC i)
    when les angles vises sont atteints ; after 10 step (C34E), retour au combat (mode 4 si
    order 2, sinon 6)."""
    F_4596c(m, i)
    if F_45440(m, i) & 0xFF:
        F_28149(m, i, 0, 0xCA6A + 0xC * i)
    m.so(0xC34E, i, m.o(0xC34E, i) + 1)
    if m.o(0xC34E, i) > 9:
        F_46337(m, i, m.b(TARGET + i), 4 if m.o(0xAE4C, i) == 2 else 6)


def F_427bb(m, i):
    """Ordre 0 (attaque), selon le mode tactique (CDE2 + 2 i) : -1 -> mode 5, C364 = 0xB ; 6 ->
    target (0x42069) puis 0x421ac ; 5, 8 (0x4264a) ; 9 (0x421cd) ; others : mode -1 (0x41e94)."""
    mode = m.o(0xCDE2, i)
    if mode == -1:
        m.so(0xCDE2, i, 5)
        m.so(0xC364, i, 0xB)
    elif mode == 6:
        F_421ac(m, i, F_42069(m, i))
    elif mode in (5, 8):
        F_4264a(m, i)
    elif mode == 9:
        F_421cd(m, i)
    else:
        F_457a6(m, i, -1)                # (0x41e94)


def F_4310f(m, i):
    """Decision d'un ship a chaque step : sequenceur (0x43e01), puis l'order (AE4C + 2 i) ;
    decompte de l'octet C942 + i."""
    if F_43e01(m, i):
        return
    o = m.o(0xAE4C, i)
    if o == 0:
        F_427bb(m, i)
    elif o == 2:
        F_42df7(m, i)
    elif o == 3:
        F_42ee7(m, i)
    elif o == 4:
        F_425d0(m, i)
    elif o == 5:
        F_41f68(m, i)
    else:
        raise NonModelise("order %d" % o)
    if m.b(0xC942 + i) > 0:
        m.sb(0xC942 + i, m.b(0xC942 + i) - 1)


# --- collisions et degats (110B, 112A, 1135) ---------------------------------------------------
COLLISION = 0xC6B2                       # vector de l'objet to celui qu'il touche
CAMERA = 0xCE9A                          # 3 words longs par objet, inside le repere de la camera


def F_8ee0(m, v, r):
    """Le vector v (address) est-il plus court que r (entier) ? Rayon x 256 range en 4170 ;
    tests rapides sur |x| et |y| (z n'est step teste : l'original compare deux fois y), puis
    length approchee (0x8e41) <= r x 256."""
    R = (r & 0xFFFF) << 8
    m.sw(0x4170, R)
    m.sw(0x4172, R >> 16)
    x, y, z = m.vec(v) if isinstance(v, int) else v        # (address, ou vector)
    if abs(x) & 0xFFFFFFFF > R or abs(y) & 0xFFFFFFFF > R:
        return 0
    return 1 if m.t.length([x, y, z]) <= R else 0


def F_2840a(m, a, b, r):                 # point b a moins de r (entier) du point a ?
    return F_8ee0(m, [s32(y - x) for x, y in zip(m.vec(a), m.vec(b))], r)


def F_28434(m, i):
    """Premier objet (0-60, type >= 8, other que i) a moins de la total des rayons (moitie between
    deux types 12) ; vector en C6B2 ; -1 sinon."""
    for s in range(61):
        if s == i or m.o(TYPE, s) < 8:
            continue
        m.svec(COLLISION, [s32(b - a) for a, b in zip(m.vec(pv(i)), m.vec(pv(s)))])
        r = m16(m.o(RADIUS, s) + m.o(RADIUS, i))
        if m.o(TYPE, s) == 12 and m.o(TYPE, i) == 12:
            r = r >> 1
        if F_8ee0(m, COLLISION, r):
            return s
    return -1


# --- duration de vie, explosions (112A, 1135) -------------------------------------------------------
def F_ae06(m):
    """Troisieme generateur (DGROUP:7728 bas, 772A haut) : e = 3 e + (bas << 16) ; rend le haut."""
    e = ((m.w(0x772A) & 0xFFFF) << 16) | (m.w(0x7728) & 0xFFFF)
    e = (3 * e + ((e & 0xFFFF) << 16)) & 0xFFFFFFFF
    m.sw(0x7728, e)
    m.sw(0x772A, e >> 16)
    return e >> 16


def F_ae23(m, a, b):                     # entier au random between a et b (bornes comprises)
    h = F_ae06(m)
    a, b = a & 0xFFFF, b & 0xFFFF
    hi, lo = max(a, b), min(a, b)
    n = (hi - lo + 1) & 0xFFFF
    return m16((h % n if n else 0) + lo)


def _random_sign(m, a, b):              # 0x27135 (sign au random)
    r = F_ae23(m, a, b)
    if F_ae23(m, 1, 0):
        r = m16(-r)
    return r


def _vector_random(m, n):               # 0x271cc : composantes au random inside +-n (entiers)
    return [s32(_random_sign(m, 0, n) << 8) for _ in range(3)]


def F_2acd2(m, s):                       # timer BB8E : decompte jusqu'a -1
    if m.o(0xBB8E, s) != -1:
        m.so(0xBB8E, s, m.o(0xBB8E, s) - 1)
    return m.o(0xBB8E, s)


def F_286b8(m):                          # first objet free parmi 10-60 (outside scrn)
    for k in range(10, 61):
        if m.o(TYPE, k) == 0:
            m.so(SCREEN_X, k, -0x7FFF)
            return k
    return -1


def F_2e647(m, s):                       # shooter d'origin (en remontant C30E)
    while True:
        if s == -1:
            return -1
        c = m.b(0xC30E + s)
        if c == s or c == -1:
            return s
        s = c


def F_2e008(m):                         # plus d'ami en flight : vague suivante
    if m.w(0x660B) != -1:
        if not any(m.o(TYPE, s) == 12 and m.o(TEAM, s) == 1 for s in range(10)):
            F_312dd(m)


def F_2e67f(m, s, power):
    """Souffle de l'explosion s sur les ships 0-9 : degats = power / k^2 (k = 40 au-dela
    de 750, 30 au-dela de 500, sinon 8 a 25 selon la distance ; aucun au-dela de 1 000) ; au-dela
    de 1 : poussee (force / mass) et degats (au plus 100) du shooter d'origin."""
    for v in range(10):
        if v == s or m.o(TYPE, v) < 12:
            continue
        d = [s32(b - a) for a, b in zip(m.vec(pv(s)), m.vec(pv(v)))]
        di = maxi(0, m16(en_word(s32(m.t.length(d))) - m.o(RADIUS, v)))
        if di > 1000:
            continue
        if di > 750:
            k = 40
        elif di > 500:
            k = 30
        else:
            k = F_46435(m, 0, 500, di, 8, 25)
        deg = cdiv(cdiv(power, k), k)
        if v == 0:
            deg = maxi(1, m16(deg * 3) >> 2)
        if deg > 1:                      # poussee (0x287b1 : / mass) et degats
            d = flight.normalise(m.t, d)
            f = [fmul(c, s32(deg << 8)) for c in d]
            mass = s32((m.o(0xC0BA, v) & 0xFFFF) << 8)
            m.svec(SPEED + 12 * v, [s32(fdiv(c, mass) + w)
                                  for c, w in zip(f, m.vec(SPEED + 12 * v))])
            _damage(m, F_2e647(m, s), v, mini(100, deg), d)


def F_2e449(m, s):
    """Debut de l'explosion de s (projectile) : ship_class 0x30 (shot 0x1B, type 9) ou 0x32, souffle,
    bruitage 4 a l'scrn ; rend s."""
    if m.o(TYPE, s) >= 12:
        return _explosion_ship(m, s)
    cl = 0x30 if m.o(CLASS, s) == 0x1B or m.o(TYPE, s) == 9 else 0x32
    F_2cacc(m, s, cl, m.b(0xC30E + s))
    if m.o(TYPE, s) == 9:
        m.so(0xC6D2, s, 0x380)
    F_2e67f(m, s, m.w(_class(m.o(CLASS, s)) + 0x12))
    if m.o(SCREEN_X, s) != -0x7FFF:
        F_84b2(m, 4, s, 10)
    return s


def F_2e7c5(m, src, s):
    """Destruction de s par src : pilote named (ejection, une fois sur deux), player (over du
    combat : 9E2C = 1, AE = 4), credit au shooter d'origin (ships), explosion ; rend 1 si
    detruit."""
    if s < 10 and m.b(0xD1A2 + s) not in (-1, 8):
        p = m.b(0xD1A2 + s)
        if p > 8 and F_44d10(m, p - 9, 0x20):      # pilote named : il s'echappe (une fois)
            F_44d2b(m, p - 9, 0x20)
            m.sb(AGGRESSION + s, -25)
            F_45841(m, s, 0x15)
            m.sb(0xD22C + s, cdiv(m.b(0xD22C + s), 2))
            F_24410(m, s, 6)
            return 0
        if random(m, 1) == 0:
            return 0
    if m.o(STATE, s) == 9 and m.o(TYPE, s) >= 12:
        return 0
    if s == 0:
        if m.w(0xBA) == 0:
            return 0
        m.sw(0x9E2C, 1)
        m.sw(0xAE, 4)
        return 1
    if s == m.w(0x6626):
        m.sw(0x6626, -1)
    t = F_2e647(m, src)
    if t != -1 and m.o(TYPE, s) >= 12:
        F_2e30a(m, t, s)
    F_2e449(m, s)
    return 1


def F_2e03b(m, s):
    """Mort du ship s : 7 debris animes (classes DGROUP:D1C, une series sur 4 au random) et 8
    eclats (type 4, ship_class 0x3C), autour de lui, speed au random + la sienne / 2, 40 step."""
    F_286e6(m, s)
    F_2e008(m)
    series = random(m, 3)
    for n in range(7):                   # debris
        k = F_286b8(m)
        if k == -1:
            break
        F_2cacc(m, k, m.w(0xD1C + series * 0xE + 2 * n), -1)
        m.so(0xBB8E, k, 0x28)
        _project_debris(m, s, k)
    for n in range(8):                   # eclats
        k = F_286b8(m)
        if k == -1:
            break
        _project_debris(m, s, k)
        m.so(0xBEB2, k, random(m, 3) + 16)
        m.so(TYPE, k, 4)
        m.so(CLASS, k, 0x3C)
        m.so(0xBB8E, k, 0x28)


def _project_debris(m, s, k):           # autour de s, speed au random + celle de s / 2
    m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(s)), _vector_random(m, 50))])
    m.svec(SPEED + 12 * k, _vector_random(m, 25))
    m.svec(SPEED + 12 * k, [s32(fdiv(a, 0x200) + b)
                          for a, b in zip(m.vec(SPEED + 12 * s), m.vec(SPEED + 12 * k))])


def F_2acf9(m):
    """Duree de vie, a chaque step, des objects 0-60 selon leur type (timer BB8E)."""
    for s in range(61):
        t = m.o(TYPE, s)
        if t == 4:
            if m.o(CLASS, s) == 0x3C and F_2acd2(m, s) == -1 and m.o(SCREEN_X, s) == -0x7FFF:
                F_286e6(m, s)
        elif t == 6:
            if F_2acd2(m, s) == -1 and m.o(SCREEN_X, s) == -0x7FFF:
                F_286e6(m, s)
        elif t == 7:
            if m.o(CLASS, s) in (0x1B, 0x37):
                F_286e6(m, s)
        elif t == 8:                     # shot
            if F_2acd2(m, s) == 0:
                if m.o(CLASS, s) == 0x1B:
                    F_2e7c5(m, m.b(0xC30E + s), s)
                else:
                    F_286e6(m, s)
        elif t == 10:                    # missile
            if m.b(0xAE75 + s) > 0:
                m.sb(0xAE75 + s, m.b(0xAE75 + s) - 1)
            if F_2acd2(m, s) == 0:
                F_2e7c5(m, s, s)
        elif t == 11:                    # leurres, mines...
            m.sb(0xC458 + s, 0)
            if m.b(0xAE75 + s) > 0:
                m.sb(0xAE75 + s, m.b(0xAE75 + s) - 1)
            if m.o(0xC364, s) == 1:
                if F_2acd2(m, s) <= 0:
                    m.so(0xC364, s, 4)
                    m.so(0xBB8E, s, m.w(_class(m.o(CLASS, s)) + 0xC))
                    if m.o(CLASS, s) == 0x1C:
                        m.svec(SPEED + 12 * s, _project(m, m.vec(SPEED + 12 * s),
                                                       m.vec(FRONT + 12 * s)))
            elif F_2acd2(m, s) <= 0:
                F_2e7c5(m, s, s)
        elif t in (12, 13):              # ships
            m.sb(0xC458 + s, 0)
            if F_2acd2(m, s) > 0:
                if m.o(MANOEUVRE, s) == 1:
                    m.so(0xC6D2, s, (m.o(0xC6D2, s) & 0xFFFF) >> 1)
                if m.o(STATE, s) == 9 and m.o(TYPE, s) == 13:
                    raise NonModelise("agonie d'un type 13 (0x2e36e)")
            elif m.o(0xBB8E, s) == 0:
                if m.o(STATE, s) == 9:
                    if m.w(0x662C) != -1 and m.b(0xCA3C + s) == 0 and m.o(TEAM, s) == 1 \
                            and random(m, 100) < 10:
                        F_24410(m, m.w(0x662C), 6)
                    F_2e03b(m, s)
                    continue
                man = m.o(MANOEUVRE, s)
                if man == 0:
                    if m.o(0xC364, s) != 7:
                        if m.b(0xC30E + s) != s:
                            F_286e6(m, s)
                        else:
                            F_2cacc(m, s, m.b(0xC8AE + s), -1)
                            F_45841(m, s, -1)
                elif man == 1 and m.o(TEAM, s) != 2:
                    m.sb(0x6EA6 + 0x2A * m.o(0xC974, s), 2)
                    F_286e6(m, s)
            if m.o(CLASS, s) == 8 and m.w(0xB8) and m.b(0xC9C) and F_44ee4(m, 0):
                F_27ead(m, 0, s)
                if m.w(DIST) < 700 and m.w(COS_I) > 75 and m.w(COS_J) > 70:
                    m.sw(0x662E, s)
                    m.sw(0xAE, 1)


# --- shot qui touche : poussee, couple, degats jusqu'au blindage ----------------------------------
def _in_frame(m, v, j):               # 0x27cc0 sur un vector : composantes sur les axes de j
    return [flight.dot(v, m.vec(a + 12 * j)) for a in (RIGHT, TOP, FRONT)]


def F_28cc1(m, a):                       # speed de rotation bornee a +-30
    m.sw(a, maxi(mini(m.w(a), 30), -30))


def F_45fcd(m, i):                       # hold du pilote face aux chocs
    p = m.o(PILOT, i)
    if p <= 4:
        return maxi(2, p)
    if p == 13:
        return 5
    if p < 14:
        return m16(((p - 5) >> 1) + 4)
    return m16(p - 10)


def F_46036(m, i, x):
    return 1 if F_45fcd(m, i) > random(m, mini(8, x)) else 0


def F_2cfd7(m, i):
    """Choc : rotation acquise (total des |vitesses|) / (ship_class +0x20 +0x22 +0x24) ; si le pilote
    ne tient step (0x46036), state 8 (ebranle) pour 5 a 11 step."""
    if i == 0 or m.o(STATE, i) == 9:
        return
    rec = _class(m.o(CLASS, i))
    d = m16(m.w(rec + 0x20) + m.w(rec + 0x22) + m.w(rec + 0x24))
    s = 0
    for a in (0xBF42, 0xBD9A, 0xD1AC):
        s = m16(s + m16(abs(m.o(a, i))))
    if not F_46036(m, i, cdiv(s, d)):
        F_4588f(m, i, 8)
        m.so(0xBB8E, i, random(m, 6) + 5)


def _rotate(m, a, b, j, k):
    """Vitesses de rotation de j += (b x a) / k (point b, force a inside le repere de j), bornees."""
    for addr, (u, v, w, x) in ((0xD1AC, (0, 1, 1, 0)), (0xBD9A, (0, 2, 2, 0)),
                              (0xBF42, (2, 1, 1, 2))):  # roll, yaw, pitch
        t = s32(fmul(b[u], a[v]) - fmul(b[w], a[x]))
        m.so(addr, j, m.o(addr, j) + m16(fdiv(t, k) >> 8))
    for addr in (0xBF42, 0xBD9A, 0xD1AC):
        F_28cc1(m, addr + 2 * j)


def _push_rotate(m, p, f, j):
    """0x28802 : impact au point p (to le centre de j) de force f : vitesses de rotation +=
    (p x f) / inertie (C9BA / rayon), bornees ; speed += f x (0x16a - |p| outside axis) / (mass
    C0BA x 0x16a) (composantes du repere de j ajoutees telles quelles a la speed)."""
    a, b = _in_frame(m, f, j), _in_frame(m, p, j)
    _rotate(m, a, b, j, fdiv(s32((m.o(0xC9BA, j) & 0xFFFF) << 8), s32(m.o(RADIUS, j) << 8)))
    r1 = fmul(0x16A, s32((m.o(0xC0BA, j) & 0xFFFF) << 8))
    c = [fdiv(fmul(s32(0x16A - F_8cd1(m, b[1], b[2])), a[0]), r1),
         fdiv(fmul(s32(0x16A - F_8cd1(m, b[0], b[2])), a[1]), r1),
         fdiv(fmul(s32(0x16A - F_8cd1(m, b[0], b[1])), a[2]), r1)]
    m.svec(SPEED + 12 * j, [s32(x + y) for x, y in zip(m.vec(SPEED + 12 * j), c)])
    if m.o(TYPE, j) == 12:
        F_2cfd7(m, j)


def F_28802(m, p, f, j):
    _push_rotate(m, m.vec(p), m.vec(f), j)


def F_5537(m):                           # secousse de l'scrn du player
    if m.w(0x6624) <= 3:
        m.sw(0x9EFC, 0x30)


def _damage(m, src, tgt, deg, d):
    """0x2d349 : degats deg de src sur tgt, direction d (vector unitaire, de tgt to src) :
    type 11 : compteur C17A ; ships : bouclier before / arriere (C430 + 4 tgt), puis blindage
    before / arriere / gauche / droite (C85E + 8 tgt) ; au-dela : systemes (non modelise)."""
    if m.w(0xBA) == 0 and tgt == 0:
        return 0
    if deg == 0 or m.o(STATE, tgt) == 9 or m.o(TYPE, tgt) < 11:
        return 0
    if m.o(TYPE, tgt) < 12:
        m.so(0xC17A, tgt, m.o(0xC17A, tgt) + deg)
        lim = m.w(_class(m.o(CLASS, tgt)) + 0x10)
        if lim == -1:
            return 0
        if m.o(0xC17A, tgt) >= lim:
            return F_2e7c5(m, src, tgt)
        return m.o(0xC17A, tgt)
    if tgt == 0:
        F_5537(m)
    if src != -1 and tgt == m.w(0x662C) and m.b(0xC30E + src) == 0:
        F_24410(m, tgt, 10)              # l'ailier touche par le player
    shot = src != -1 and m.o(TYPE, src) == 8
    k = 1 if flight.dot(d, m.vec(FRONT + 12 * tgt)) > 0 else 0
    a = 0xC430 + 4 * tgt + 2 * k
    deg = m16(deg - m.w(a))
    if deg <= 0:
        m.sw(a, -deg)
        if shot:
            F_84b2(m, 0xA, tgt, 10 if tgt == 0 else 1)
        return 0
    m.sw(a, 0)
    if shot:
        F_84b2(m, 9, tgt, 10 if tgt == 0 else 2)
    s = flight.dot(d, m.vec(RIGHT + 12 * tgt))
    if s > 0xB5:
        k = 3
    elif s < -0xB5:
        k = 2
    a = 0xC85E + 8 * tgt + 2 * k
    deg = m16(deg - m.w(a))
    if deg <= 0:
        m.sw(a, -deg)
        return 0
    m.sw(a, 0)
    if m.o(SCREEN_X, tgt) != -0x7FFF and m.o(TYPE, tgt) != 13 and random(m, 1) == 0:
        F_2df6d(m, src, 1)
    if random(m, 0x63) == 0:             # 1 fois sur 100
        if src == 0 or src == m.w(0x662C) or m.o(TYPE, src) != 12:
            if src != -1 and m.o(TYPE, src) >= 12 and m.w(0x662C) != -1:
                raise NonModelise("variable non initialisee (0x2d349)")
            return 0                     # (value non initialisee : without effet without ailier)
        if m.o(TEAM, src) == 1:
            F_24410(m, src, 6)
        r = F_2e7c5(m, src, tgt)
    else:
        r = F_2d78b(m, src, tgt, deg, k)
    if r == 1:
        F_2d2b8(m, src, tgt)
    return r


def F_2d349(m, src, tgt, deg, d):
    return _damage(m, src, tgt, deg, m.vec(d))


def _lights(m, i):                      # cote du player touche par i (voyants A868-A886)
    L, az, el = _spherical(m, m.vec(CAMERA + 12 * i))
    if L == 0:                           # (0x27262 n'written step azimut et elevation : variables
        raise NonModelise("voyants : vector nul (0x27262)")   # non initialisees de l'original)
    if m16(abs(el)) < 45:
        if m16(abs(az)) < 45:
            m.sw(0xA86E, 0x38)
        elif m16(abs(az)) > 135:
            m.sw(0xA868, 0x38)
        elif az < 0:
            m.sw(0xA87A, 0x38)
        else:
            m.sw(0xA886, 0x38)
    elif el < 0:
        m.sw(0xA874, 0x38)
    else:
        m.sw(0xA880, 0x38)


def F_2b89d(m, i):
    """Collisions de i (type >= 8) : first objet touche (0x28434) ; shot (type 8) sur un
    ship : voyants du player, last attaquant (CA3C), compteur C942 + 4, poussee et couple,
    degats (C17A - timer / 2) ; le shot devient un impact (ship_class 0x33, size x 2, speed de
    l'objet touche). Missile, leurre, ships : see plus bas ; type 9 (asteroide) : contre un
    other, il eclate (asteroids.F_2b816)."""
    j = F_28434(m, i)
    if j == -1:
        m.sb(0xC078 + i, -1)
        return
    if m.w(0xBC) == 0 and (j == 0 or i == 0):
        return
    v_norm(m, COLLISION)
    rel = flight.normalise(m.t, [s32(a - b) for a, b in zip(m.vec(SPEED + 12 * i),
                                                          m.vec(SPEED + 12 * j))])
    t = m.o(TYPE, i)
    if not 8 <= t <= 13:
        return
    if t == 9:                           # (0x2bbb6) asteroide contre asteroide
        if m.o(TYPE, j) == 9:
            import asteroids
            if m.o(SCREEN_X, i) == -0x7FFF:
                F_286e6(m, i)
            else:
                asteroids.F_2b816(m, i, 0)
        return
    if t == 10:
        _collision_missile(m, i, j)
        return
    if t == 11:
        _collision_decoy(m, i, j)
        return
    if t >= 12:
        _collision_ship(m, i, j, rel)
        return
    if m.b(0xC30E + i) == j:
        return
    if m.o(TYPE, j) >= 11:
        if j == 0:
            _lights(m, i)
        m.sb(0xCA3C + j, m.b(0xC30E + i))
        m.sb(0xC942 + j, m.b(0xC942 + j) + 4)
        deg = m16(m.o(0xC17A, i) - cdiv(m.o(0xBB8E, i), 2))
        f = [fmul(c, s32(deg << 8)) for c in flight.normalise(m.t, m.vec(SPEED + 12 * i))]
        v_neg(m, COLLISION)
        _push_rotate(m, m.vec(COLLISION), f, j)
        _damage(m, i, j, deg, rel)
    size = m.o(0xC6D2, i)
    F_2cacc(m, i, 0x33, m.b(0xC30E + i))
    m.so(0xC6D2, i, m16(size << 1))
    m.svec(SPEED + 12 * i, m.vec(SPEED + 12 * j))
    if m.o(TYPE, j) == 9:                # (asteroide touche)
        import asteroids
        asteroids.F_2b816(m, j, 3)


# --- degats aux systemes (1135), cockpit (10C8) --------------------------------------------------
FAILURES = 0xD24C                          # raw : niveau de panne des systemes du player


def F_2df6d(m, src, n):                  # n debris autour de src (classes DGROUP:D54)
    for _ in range(n):
        k = F_286b8(m)
        if k == -1:
            return
        F_2cacc(m, k, m.w(0xD54 + 2 * random(m, 2)), -1)
        m.so(0xBB8E, k, 0x28)
        m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(src)), _vector_random(m, 10))])
        m.svec(SPEED + 12 * k, _vector_random(m, 6))


def F_2d2b8(m, src, tgt):                # messages radio d'une victoire (ailier)
    if m.o(TYPE, src) < 12:
        return
    a = m.w(0x662C)
    if a != -1 and m.b(0xC30E + src) == a and src != a and m.o(TEAM, tgt) == 1:
        if random(m, 100) < 50 and m.o(STATE, src) != 9:
            F_24410(m, a, 5)
        return
    if m.o(TEAM, m.b(0xC30E + src)) == 1 and tgt == a:
        F_24410(m, m.b(0xC30E + src), 5)


def F_26b0d(m, i):                       # speed maximale selon l'energie et les degats moteur
    v0 = m.o(0xAE60, i)
    if m.l(0xBE6C + 4 * i) <= 0:
        m.so(0xAE60, i, 5)
    else:
        m.so(0xAE60, i, m16(F_26ad0(m, i) * (4 - m.b(0xC3A0 + i))) >> 2)
    if m.o(0xAE60, i) != v0:
        F_2d09b(m, i, 0)


def F_26b7d(m, i, v):                    # energie (word long BE6C) - v
    m.sl(0xBE6C + 4 * i, s32(m.l(0xBE6C + 4 * i) - v))


def F_26ba5(m, i, a, b):                 # degats moteur (octet C3A0) + a, borne a [0, b]
    m.sb(0xC3A0 + i, maxi(0, mini(m.b(0xC3A0 + i) + a, b)))
    F_26b0d(m, i)


def F_2d5f5(m, i):
    """Pilot blesse (octet C8B8) : -1 ; a 0, player : over du combat (AE = 4) ; sinon le pilote
    peut etre ebranle (state 8, 30 a 50 step)."""
    if m.b(0xC8B8 + i) > 0:
        m.sb(0xC8B8 + i, m.b(0xC8B8 + i) - 1)
        if m.b(0xC8B8 + i) == 0:
            if i == 0:
                if m.w(0xBA):
                    m.sw(0xAE, 4)
                return -1
        elif not F_46036(m, i, 9) and i != 0:
            m.so(0xBB8E, i, random(m, 20) + 30)
            F_4588f(m, i, 8)
    return m.b(0xC8B8 + i)


def F_2d78b(m, src, tgt, deg, k):
    """Degats aux systemes d'un ship (k : cote du blindage perce). Coups = degats / 6 (pilote
    named : / 40, 3 ou 4 au plus) ; chacun au random (sur 9) : pilote blesse, moteur, destruction
    (arriere), boucliers vides, structure (D22C, au-dela de la ship_class +0x10 : destruction),
    weapon perdue, BD0E, energie, BFD6."""
    if tgt == 0:
        return F_2db23(m, src, deg, k)
    lim = m.w(_class(m.o(CLASS, tgt)) + 0x10)
    if m.o(TYPE, tgt) == 13:
        raise NonModelise("degats d'un type 13 (0x2d78b)")
    named = m.b(0xD1A2 + tgt) != -1
    if named:
        x = maxi(1, cdiv(deg, 40))
        di = mini(F_ae23(m, 4, 3), x)
    else:
        di = maxi(1, cdiv(deg, 6))
    m.so(0xC17A, tgt, m.o(0xC17A, tgt) + di)
    while di > 0:
        r = 4 if di == 1 and named else random(m, 9)
        if r == 0:
            F_2d5f5(m, tgt)
            di -= 1
        elif r == 1:
            if k == 1:
                di -= 1
                F_26ba5(m, tgt, 1, 3)
        elif r == 2:
            if k == 1:
                return F_2e7c5(m, src, tgt)
        elif r == 3:
            for a in (0xC988, 0xC98A, 0xC430, 0xC432):
                m.sw(a + 4 * tgt, 0)
        elif r == 4:
            di -= 1
            m.sb(0xD22C + tgt, m.b(0xD22C + tgt) + 1)
            if m.b(0xD22C + tgt) > lim:
                return F_2e7c5(m, src, tgt)
        elif r == 5:
            if k == 0 and m.b(_weapon(tgt, 0)) > 0:
                F_2c9c0(m, tgt, _octet(random(m, m.b(_weapon(tgt, 0)) - 1)))
                di -= 1
        elif r == 6:
            if k == 0 and m.b(0xBD0E + tgt) < 5:
                di -= 1
                m.sb(0xBD0E + tgt, m.b(0xBD0E + tgt) + 1)
        elif r == 7:
            if k == 1:
                di -= 1
                F_26b7d(m, tgt, m16(ldiv(m.l(_class(m.o(CLASS, tgt)) + 0xC), 4)))
                if random(m, 1) or m.l(0xBE6C + 4 * tgt) < 0:
                    return F_2e7c5(m, src, tgt)
        elif r == 8:
            if k == 0 and m.b(0xBFD6 + tgt) != -1:
                di -= 1
                m.sb(0xBFD6 + tgt, -1)
    return 0


def F_22029(m, i):                       # mode de l'scrn de i (BF32 + 8 i + 2 x octet D1A0)
    return m.w(0xBF32 + 8 * i + 2 * m.b(0xD1A0 + i))


def F_222c0(m, sys):                     # panne visible : random(0..15) < niveau^2
    h = F_ae23(m, 0, 15) & 0xFFFF
    n = m.b(FAILURES + sys)
    return 1 if h < (m16(n * n) & 0xFFFF) else 0


def F_2238c(m, sys, plus, maxi_):
    """Panne du systeme sys du player : niveau (octet D24C + sys) + plus, borne a maxi_ ;
    display (voyants, message selon le mode de l'scrn : outside model) ; rend le niveau."""
    sys, plus, maxi_ = _octet(sys), _octet(plus), _octet(maxi_)   # (raw empiles en words)
    m.sb(FAILURES + sys, mini(m.b(FAILURES + sys) + plus, maxi_))
    if F_222c0(m, sys) and sys == 3:
        m.display(0x222FA)
        m.display(0x222FA)
    if F_22029(m, 0) == 2 or F_22029(m, 0) == 1:
        m.display(0x2232D)
    return m.b(FAILURES + sys)


def F_2daa3(m, i):                       # boucliers maximaux (C988 / C98A) diminues
    rec = _class(m.o(CLASS, i))
    m.sw(0xC988 + 4 * i, maxi(0, m16(m.w(0xC988 + 4 * i) - (m.w(rec + 0x5B) >> 2))))
    m.sw(0xC98A + 4 * i, maxi(0, m16(m.w(0xC988 + 4 * i) - (m.w(rec + 0x5D) >> 2))))


def F_2db23(m, src, deg, k):
    """Degats aux systemes du player : table de 9 systemes par zone (DGROUP:CB8, zone selon le
    projectile et le cote), coups = degats / 16, 32 ou 128 ; pannes du cockpit (0x2238c),
    pilote blesse, moteur, boucliers, structure, energie, armes."""
    ts = m.o(TYPE, src)
    if ts == 8:
        zone, v = (2 if k == 1 else 0), deg >> 4
    elif ts == 9 or ts >= 12:
        zone, v = 4, deg >> 7
    else:
        zone, v = (3 if k == 1 else 1), deg >> 5
    si = maxi(1, v)
    cl = m.w(0xBFF8)
    pick = _octet(random(m, 10))
    m.so(0xC17A, 0, m.o(0xC17A, 0) + si)
    if si > 1:
        random(m, 3)                     # (choice de la voix)
        m.display(0x247FE)
    while si > 0:
        si -= 1
        r = m.b(0xCB8 + zone * 0x14 + 2 * random(m, 9))
        if r == 0:
            if pick < 4:
                F_2d5f5(m, 0)
            elif pick < 7:
                F_2238c(m, 7, 2, 4)
            else:
                F_2238c(m, 6, 4, 4)
        elif r == 1:
            if k != 1:
                si += 1
            else:
                F_2238c(m, 0, 1, 3)
                F_26ba5(m, 0, 1, 3)
        elif r == 2:
            if k != 1:
                si += 1
            elif random(m, 3) == 0:
                return F_2e7c5(m, src, 0)
            elif F_2238c(m, 1, 1, 4) == 4:
                return F_2e7c5(m, src, 0)
        elif r == 3:
            if pick < 9:
                F_2238c(m, 2, 1, 4)
                F_2daa3(m, 0)
            else:
                F_2238c(m, 8, 2, 4)
        elif r == 4:
            m.sb(0xD22C, m.b(0xD22C) + 1)
            if m.b(0xD22C) == 1:
                F_2d5f5(m, 0)
                si -= 1
            elif m.w(_class(cl) + 0x10) < m.b(0xD22C):
                return F_2e7c5(m, src, 0)
        elif r == 5:
            if k != 0:
                si += 1
            elif m.b(0xC472) > 0:       # weapon perdue
                F_2c9c0(m, 0, _octet(random(m, m.b(0xC472) - 1)))
                m.display(0x2232D)
        elif r == 6:
            if k != 0:
                si += 1
            elif m.b(0xBD0E) < 5:
                m.sb(0xBD0E, m.b(0xBD0E) + 1)
                F_2238c(m, 3, 1, 3)
        elif r == 7:
            F_26b7d(m, 0, m16(ldiv(m.l(_class(cl) + 0xC), 4)))
            if random(m, 1) or m.l(0xBE6C) < 0:
                return F_2e7c5(m, src, 0)
            m.display(0x2232D)
        elif r == 8:
            if k != 0:
                si += 1
            elif pick < 7:
                F_2238c(m, 4, 2, 3)
                if m.b(0xD250) >= 4:
                    m.sb(0xBFD6, -1)
            else:
                F_2238c(m, 5, 4, 4)
    return 0


# --- destruction d'un ship, victoire, radio (1135, 10C8, 114B) --------------------------------
def F_24410(m, i, msg):
    """Message radio msg de i (octet D236 + i, dit plus tard par le cockpit) : ships 0-9 a
    pilote named, de ship_class 8, du group du player ou de l'equipe 1 ; ailier mute (ADE) : -1."""
    if m.w(0x3077) or m.o(TYPE, i) == 0 or m.w(0xAC):
        return
    a = m.w(0x662C)
    if a != -1 and i == a and m.b(0xADE) != 0:
        m.sb(0xD236 + i, -1)
        return
    if not 0 <= i < 10 or m.o(TYPE, i) < 12:
        return
    if m.b(0xD1A2 + i) != -1 or m.o(CLASS, i) == 8 or m.o(0xC974, i) == m.w(0xD3E6) \
            or m.o(TEAM, i) == 1:
        m.sb(0xD236 + i, msg)


def F_44d10(m, k, bits):                 # flags du pilote named k (octet C270 + k)
    return 1 if m.b(0xC270 + k) & _octet(bits) == _octet(bits) else 0


def F_44d2b(m, k, bits):
    m.sb(0xC270 + k, m.b(0xC270 + k) & ~_octet(bits))


def F_44d44(m, k, bits):
    m.sb(0xC270 + k, m.b(0xC270 + k) | _octet(bits))


def F_44d53(m, k):                       # pilote named k tue
    if F_44d10(m, k, 1):
        F_44d2b(m, k, 1)
        F_44d44(m, k, 2)


def F_30447(m, p):
    """Pilot p tue : equipier (p < 8 : C260 + 2 p = octet C256 x 4 + octet C255 ; C27C - 1) ;
    pilote named (flags, C27C + 1, C27E + 25)."""
    if p < 8:
        m.sw(0xC260 + 2 * p, m16(m.b(0xC256) * 4 + m.b(0xC255)))
        m.sw(0xC27C, maxi(0, m16(m.w(0xC27C) - 1)))
    else:
        F_44d53(m, p - 9)
        m.sw(0xC27C, m.w(0xC27C) + 1)
        m.sw(0xC27E, m.w(0xC27E) + 25)


POINTS = {1: 7, 2: 10, 3: 15, 4: 15, 5: 25, 6: 25, 7: 50, 8: 75, 9: 25, 10: 25, 11: 25}


def F_2e213(m, t, k, v):                 # points de la victoire (C27E ; player : 9D94, 9D98)
    if k == 12:
        pts = m16(v * 2)
    else:
        pts = POINTS.get(k, v)
    m.sw(0xC27E, m.w(0xC27E) + pts)
    if t == 0:
        m.sw(0x9D94, m.w(0x9D94) + pts)
        m.sl(0x9D98, s32(m.l(0x9D98) + m16(pts * 10)))


ROW_CLASS = [1, 2, 2, 3, 3, 6, 4, 4, 6, 7, 7, 8, 8]      # classes 9 a 21


def F_2e295(m, t, s):
    if m.o(TEAM, s) != 1:
        return
    c = m.o(CLASS, s) - 9
    k = ROW_CLASS[c] if 0 <= c <= 12 else t   # (others classes : registre si = t)
    F_2e213(m, t, k, -1)


def F_7fff(m, t, s):                     # music de la victoire (0x7eeb : outside model)
    if m.w(0x65A) == 0 or m.w(0x3077):
        return
    if m.o(TEAM, s) == 1:
        if not F_45299(m, 1):
            m.display(0x7EEB)
        elif t != 0:
            return
        elif m.b(0xD1A2 + s) != -1 or F_ae23(m, 3, 0) == 0:
            m.display(0x7EEB)
        else:
            m.display(0x7EEB)
    elif s == m.w(0x662C):
        m.display(0x7EEB)
    elif m.o(TEAM, s) == 0:
        m.display(0x7EEB)


def F_2e30a(m, t, s):
    """Victoire de t sur s : music ; adversaires : radio, points, compteurs (9E12 player,
    9E16 ailier)."""
    enemies = m.o(TEAM, t) != m.o(TEAM, s)
    F_7fff(m, t, s)
    if enemies:
        F_24410(m, t, 5)
        F_2e295(m, t, s)
        if t == 0:
            m.sw(0x9E12, m.w(0x9E12) + 1)
        elif t == m.w(0x662C):
            m.sw(0x9E16, m.w(0x9E16) + 1)


def F_2e36e(m, s):
    """Boule de fire (ship_class 0x31) a la place de s, size de s x la sienne / 256 ; rend sound number."""
    t = m.o(0xC6D2, s) & 0xFFFF
    k = F_286b8(m)
    if k == -1:
        if m.o(TYPE, s) == 13:
            raise NonModelise("memoire d'un type 13 rendue (0x70c4)")
        m.so(0xBFE0, s, -1)
        k = s
    else:
        F_27bc4(m, s, k)
        m.svec(pv(k), m.vec(pv(s)))
        m.svec(SPEED + 12 * k, m.vec(SPEED + 12 * s))
        m.sb(0xC30E + k, s)
    F_2cacc(m, k, 0x31, m.b(0xC30E + k))
    m.so(0xC6D2, k, m16(s32((m.o(0xC6D2, k) & 0xFFFF) * t) >> 8))
    return k


def _explosion_ship(m, s):           # 0x2e449, types 12 et 13
    group = F_45353(m, s) if m.o(TYPE, s) == 13 else -1
    if s < 10:
        if m.b(0xD1A2 + s) != -1 or (group != -1 and m.o(0xD3E6, s) == group):
            F_24410(m, s, 7)
        elif percent(m) < 3:
            F_24410(m, s, 7)
    p = m.b(0xD1A2 + s)
    if p not in (-1, 8):
        F_30447(m, p)
    if s == m.w(0x662C):
        m.sw(0x9E42, 1)
        for d in range(10):
            if m.b(0xD1A2 + d) > 8:
                F_24410(m, d, 5)
                break
        m.sw(0x662C, -1)
    F_4588f(m, s, 9)
    m.so(0xBB8E, s, 8)
    m.sb(0x6EA6 + 0x2A * m.o(0xC974, s), 3)
    if m.o(TYPE, s) == 13:
        raise NonModelise("explosion d'un type 13 (0x2d666)")
    r = F_2e36e(m, s)
    F_2e67f(m, s, m.w(_class(m.o(CLASS, s)) + 0x12))
    if m.o(SCREEN_X, s) != -0x7FFF:
        F_84b2(m, 4, s, 10)
    return r



# --- collisions des missiles, leurres et ships (112A, 110B) ------------------------------------
def F_28ae9(m, p, f, j):
    _rotate(m, _in_frame(m, m.vec(f), j), _in_frame(m, m.vec(p), j), j,
             _inertia_impact(m, j))
    if m.o(TYPE, j) == 12:
        F_2cfd7(m, j)


def _inertia_impact(m, j):                 # 0x28ae9 : C9BA / (rayon x 0x123c)
    return fdiv(s32((m.o(0xC9BA, j) & 0xFFFF) << 8), fmul(s32(m.o(RADIUS, j) << 8), 0x123C))


def _torque_impact(m, p, f, j):            # 0x28ae9 sur des vecteurs
    _rotate(m, _in_frame(m, f, j), _in_frame(m, p, j), j, _inertia_impact(m, j))
    if m.o(TYPE, j) == 12:
        F_2cfd7(m, j)


def _collision_missile(m, i, j):         # 0x2bade
    if m.b(0xC30E + i) == j or m.b(0xAE75 + i) > 0:
        return
    if not m.display(0x48610) and (m.w(0x6624) == 0 or j != 0):
        F_286e6(m, i)                    # (test sur l'image du pilote graphique : outside model)
    else:
        F_2e7c5(m, i, i)


def _collision_decoy(m, i, j):          # 0x2bb31 : poussee (speed x mass), puis explosion
    if m.b(0xC30E + i) == j and m.b(0xAE75 + i) > 0:
        return
    f = [fmul(c, s32((m.o(0xC0BA, i) & 0xFFFF) << 8)) for c in m.vec(SPEED + 12 * i)]
    v_neg(m, COLLISION)
    _push_rotate(m, m.vec(COLLISION), f, j)
    F_2e7c5(m, i, i)
    m.svec(SPEED + 12 * i, [0, 0, 0])


def _bound_ratio(m, num, den):         # (num << 8) / den, borne a [0x40, 0x400]
    return mini(maxi(0x40, ldiv(s32(num << 8), den)), 0x400)


def _collision_ship(m, i, j, rel):
    """0x2bbef : ship i contre j. Type 9 ou missile without shooter : over de j (test sur
    l'image) ; ships : une fois par contact (C078), j repousse outside des rayons, vitesses le
    long du impact echangees selon les masses (rapports bornes a [1/4, 4]), couples (0x28ae9) et
    degats (speed relative^2 / 2) des deux cotes ; type 13 : i recule et prend sa speed."""
    tj = m.o(TYPE, j)
    if tj == 9 or (tj == 10 and m.b(0xC30E + j) == -1):
        if not m.display(0x48610) and (m.w(0x6624) == 0 or i != 0):
            F_286e6(m, j)
    if m.o(TYPE, j) not in (9, 12, 13):
        return
    if m.b(0xC078 + i) == j:
        return
    F_84b2(m, 0x1C, i, 10)
    m.sb(0xC078 + j, i)
    m.sb(0xC078 + i, j)
    c = m.vec(COLLISION)
    L = s32(m.t.length(c))
    R = s32(m16(m.o(RADIUS, i) + m.o(RADIUS, j)) << 8)
    q = mini(fdiv(R, L), 0x7D000)
    m.svec(pv(j), [s32(a + fmul(x, q)) for a, x in zip(m.vec(pv(i)), c)])
    vi, vj = m.vec(SPEED + 12 * i), m.vec(SPEED + 12 * j)
    A = _project(m, vi, c)              # composantes le long du impact
    B = [s32(x - y) for x, y in zip(vi, A)]
    Cj = _project(m, vj, c)
    D = [s32(x - y) for x, y in zip(A, Cj)]
    deg = m16(m16(s32(m.t.length(D)) >> 8) ** 2) >> 1
    mi, mj = m.o(0xC0BA, i) & 0xFFFF, m.o(0xC0BA, j) & 0xFFFF
    M = s32(mi + mj)
    q1 = _bound_ratio(m, s32(mi - mj), M)
    t = [s32(fmul(x, q1) + y) for x, y in zip(D, Cj)]
    e = s32(fmul(s32(m.t.length(t)), lmul(mi, 0x600)) + 0xA00)
    m.svec(SPEED + 12 * i, [s32(x + y) for x, y in zip(t, m.vec(SPEED + 12 * i))])
    if m.o(TYPE, i) == 12:
        f = [fmul(s32(-x), e) for x in flight.normalise(m.t, B)]
        _torque_impact(m, c, f, i)
        _damage(m, j, i, deg, [s32(-x) for x in rel])
    B2 = [s32(x - y) for x, y in zip(m.vec(SPEED + 12 * j), Cj)]
    q2 = _bound_ratio(m, s32(mi + mi), M)
    t = [s32(fmul(x, q2) + y) for x, y in zip(D, Cj)]
    m.svec(SPEED + 12 * j, [s32(x + y) for x, y in zip(t, m.vec(SPEED + 12 * j))])
    if m.o(TYPE, j) == 12:
        f = [fmul(s32(-x), e) for x in flight.normalise(m.t, B2)]
        v_neg(m, COLLISION)
        _torque_impact(m, m.vec(COLLISION), f, j)
        _damage(m, i, j, deg, rel)
    if m.o(TYPE, j) == 13:
        m.svec(pv(i), [s32(a - b) for a, b in zip(m.vec(pv(i)), m.vec(SPEED + 12 * i))])
        m.sl(SETPOINT + 4 * i, 0)
        m.svec(SPEED + 12 * i, m.vec(SPEED + 12 * j))



# --- creation d'un ship, nouvelle vague (1135, 1150), order 4, modes 1 et 8 (11CA, 11DF) ---------
def _record_ship(m, s, rec):
    """Fin de 0x2cacc pour un ship (types >= 12) : boucliers (actuels et maximaux), blindage,
    energie, degats a 0, speed maximale (0x26b0d), pilote (C8B8 = 4), armes de la ship_class ;
    player : armes selectionnees (6630 canon, 6632 other)."""
    for a in (0xC430, 0xC988):
        m.sw(a + 4 * s, m.w(rec + 0x5B))
        m.sw(a + 2 + 4 * s, m.w(rec + 0x5D))
    for k, c in enumerate((0x5F, 0x61, 0x63, 0x65)):
        m.sw(0xC85E + 8 * s + 2 * k, m.w(rec + c))
    m.sl(0xBE6C + 4 * s, m.l(rec + 0xC))
    m.sb(0xC3A0 + s, 0)
    m.sb(0xD22C + s, 0)
    F_26b0d(m, s)
    m.sb(0xC8B8 + s, 4)
    b = _weapon(s, 0)
    src = bytes(m.d[(rec + 0x28 + k) & 0xFFFF] for k in range(0x33))   # (16 bits, comme l'original)
    for k in range(0x33):
        m.d[(b + k) & 0xFFFF] = src[k]
    if s == 0:
        m.sw(0x6632, -1)
        m.sw(0x6630, -1)
        for k in range(m.b(b) - 1, -1, -1):
            if m.b(b + 5 + 5 * k) == 0:
                if m.w(_class(m.w(b + 1 + 5 * k)) + 2) == 8:
                    m.sw(0x6630, m.w(b + 1 + 5 * k))
                else:
                    m.sw(0x6632, k)
    m.so(0xBE3A, s, 100)
    m.sb(0xCA3C + s, -1)


def _rotate_object(m, k, angle, axis):    # 0x27d1f / 0x27d50 / 0x27d81 : puis 0x27c33
    d, h, a = (m.vec(x + 12 * k) for x in (RIGHT, TOP, FRONT))
    if axis == "pitch":
        h, a = flight.rotate(m.t, angle, h, a)
    elif axis == "yaw":
        d, a = flight.rotate(m.t, angle, d, a, yaw=True)
    else:
        d, h = flight.rotate(m.t, angle, d, h)
    for x, v in zip((RIGHT, TOP, FRONT), (d, h, a)):
        m.svec(x + 12 * k, v)
    F_27c33(m, k)


def _point(n):                           # point de navigation n de la mission (DGROUP:689B)
    return 0x689B + 0x4D * n


def F_3e769(m, k):
    """Commande suivante du script du ship k (address C670 + 2 k, avancee) -> B7B6 : 0 word
    BFC2 ; 1 angles vises (yaw, pitch, roll) et setpoint (word << 8) ; 2 destruction ; 3 shot
    (0x2f726) ; 4 state 1 ; other : rien."""
    si = m.o(0xC670, k) & 0xFFFF
    c = m.w(si)
    m.so(0xB7B6, k, c)
    si += 2
    if c == 0:
        m.so(0xBFC2, k, m.w(si))
        si += 2
    elif c == 1:
        m.so(AIMED_YAW, k, m.w(si))
        m.so(AIMED_PITCH, k, m.w(si + 2))
        m.so(AIMED_ROLL, k, m.w(si + 4))
        m.sl(SETPOINT + 4 * k, s32(m.w(si + 6) << 8))
        si += 8
    elif c == 2:
        F_2e7c5(m, -1, k)
    elif c == 3:
        F_2f726(m, k)
    elif c == 4:
        m.so(STATE, k, 1)
    m.so(0xC670, k, si)


def F_31763(m, k):
    """Ordre de departure du ship k : point de navigation (ADC4), selon l'order (AE4C) ; pilote
    named (octet D1A2) d'after le niveau, agressivite 0."""
    m.sb(0xC236 + k, 0)
    F_44e3f(m, k)
    m.so(STATE, k, -1)
    di = m.o(0xD3E6, k)
    m.svec(0xADC4 + 12 * k, m.vec(_point(m.w(0xC178))))
    o = m.o(0xAE4C, k)
    if 1 <= o <= 4:
        m.so(0xD3E6, k, di)
    elif o == 6:
        m.svec(0xADC4 + 12 * k, m.vec(_point(di)))
    elif o == 7:                         # (stage 7, manoeuvre 0 ; outside equipe 1 : comme 10)
        m.so(0xC364, k, 7)
        m.so(MANOEUVRE, k, 0)
        if m.o(TEAM, k) != 1:
            import mission
            mission.F_460dc(m, m.w(0x955E), 0xADC4 + 12 * k)
    elif o == 10:                        # point de l'order : celui du ship [955E] (0x460dc)
        import mission
        mission.F_460dc(m, m.w(0x955E), 0xADC4 + 12 * k)
    elif o == 8:                         # ship scripte : script a l'address du "pilote"
        m.so(0xC670, k, m.o(PILOT, k))
        m.so(PILOT, k, 2)
        F_3e769(m, k)
    p = m.o(PILOT, k)
    m.sb(0xD1A2 + k, p - 5 if p > 4 else -1)
    m.sb(AGGRESSION + k, 0)


def F_314aa(m, k, p, n):
    """Vaisseau k d'after la fiche de pilote p (DGROUP:6E80 + 0x2A p) : state remis a zero,
    position au point de navigation n + decalage, orientation (yaw, pitch, roll), equipe,
    speed, niveau, order, group, leader."""
    for a in (0xD236, 0xCA3C):
        m.sb(a + k, -1)
    m.so(0xBFE0, k, -1)
    m.sb(0xC458 + k, 0)
    m.so(0xBFC2, k, 0)
    for a in (0xD22C, 0xC3A0, 0xBD0E, 0xBFD6):
        m.sb(a + k, 0)
    m.so(0xC17A, k, 0)
    m.so(0xC670, k, 0)
    m.so(0xB7B6, k, 0)
    m.sb(0xB84A + k, 1)
    m.so(0xC974, k, p)
    m.sb(0xC16E + k, n)
    f = 0x6E80 + 0x2A * p
    m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(_point(m.b(f + 8))), m.vec(f + 9))])
    _rotate_object(m, k, m16(-m.w(f + 0x15)), "yaw")
    _rotate_object(m, k, m16(-m.w(f + 0x17)), "pitch")
    _rotate_object(m, k, m.w(f + 0x19), "roll")
    m.so(TEAM, k, m.w(f + 2))
    m.sl(SETPOINT + 4 * k, s32(m.w(f + 0x1C) << 8))
    m.so(PILOT, k, m.w(f + 0x20))
    F_4573c(m, k, m.w(f + 6))
    m.so(0xD3E6, k, m.b(f + 0x29))
    m.so(0xC960, k, F_45353(m, m.b(f + 0x27)))
    F_313b8(m, k, f)
    m.svec(SPEED + 12 * k, [0, 0, 0])
    F_31763(m, k)


def F_3160b(m, k):                       # duration des decisions (CA4C) et decalage (C9B0)
    m.sb(0xCA4C + k, m.b(0x10D4 + 2 * m.o(PILOT, k)))
    m.sb(0xC9B0 + k, 1)
    di = 1
    while di <= 9:
        if m.o(TYPE, di) == 12 and di != k and m.b(0xC9B0 + di) == m.b(0xC9B0 + k) \
                and m.b(0xCA4C + di) == m.b(0xCA4C + k):
            m.sb(0xC9B0 + k, m.b(0xC9B0 + k) + 1)
            di = 1
            if m.b(0xC9B0 + k) > m.b(0xCA4C + k):
                break
        di += 1


def F_30598(m, k):                       # order 7 : ship en waiting (type 1)
    if m.o(0xAE4C, k) == 7:
        m.so(0xBB8E, k, m.o(TYPE, k))
        m.so(TYPE, k, 1)


def F_315db(m, p):
    return 1 if p == m.w(0x9560) or any(m.w(0x9562 + 2 * k) == p for k in range(8)) else 0


def F_30538(m, x):                       # le pilote x est-il disponible ?
    if x <= 4:
        return 1
    if x == 13:
        return 1 if m.w(0xAE) != 4 else 0
    if 5 <= x <= 12:
        return 1 if m.w(0xC256 + 2 * x) == 0 else 0
    if 14 <= x <= 17:
        return F_44d10(m, x - 14, 1)
    return 0


def F_3166d(m, p, n, di=None):
    """Vaisseau de la fiche p (une place parmi 1-9) au point n ; rend sound number ou -1. Fiche de
    type 0x16 (asteroids) ou 0x17 (mines) : zone (0x49150) au point n + decalage de la fiche,
    rayon +0x1C + 3000, number +0x20 ; rend alors di, le registre de l'appelant (0x312dd : le
    number de la fiche inside la vague, comme l'original)."""
    if p == -1:
        return -1
    f = 0x6E80 + 0x2A * p
    typ = m.w(f)
    if typ in (0x16, 0x17):
        import asteroids
        v = [s32(a + b) for a, b in zip(m.vec(0x689B + 0x4D * n), m.vec(f + 9))]
        asteroids.F_49150(m, typ, v, m16(m.w(f + 0x1C) + 0xBB8), m.w(f + 0x20))
        return di
    if F_45353(m, p) != -1 or m.b(f + 0x26) != 0:
        return -1
    if m.w(f + 6) != 8 and not F_30538(m, m.w(f + 0x20)):
        if m.w(f + 0x20) <= 8:
            return -1
        m.sw(f + 0x20, 3)
    m.sb(f + 8, n)
    if F_315db(m, p):
        n = -1
    k = F_2c945(m, typ, -1)
    if k != -1:
        F_314aa(m, k, p, n)
        F_3160b(m, k)
        F_30598(m, k)
    return k


def F_3121b(m, k, dmin):                 # place free : assez far du player, rien a 2 rayons
    if F_27e1d(m, k, 0) < dmin:
        return 0
    for s in range(0x40):
        if s == k or m.o(TYPE, s) < 8:
            continue
        m.svec(COLLISION, [s32(b - a) for a, b in zip(m.vec(pv(k)), m.vec(pv(s)))])
        if F_8ee0(m, COLLISION, m16(m16(m.o(RADIUS, s) + m.o(RADIUS, k)) << 1)):
            return 0
    return 1


def F_312a4(m, k, dmin, dmax):           # placement au random autour du player
    if k == -1:
        return
    while not F_3121b(m, k, dmin):
        m.svec(pv(k), [s32(a + b) for a, b in
                       zip(m.vec(pv(0)), _vector_random(m, random(m, dmax)))])


def F_30dfc(m, f):
    """Debut d'une vague (fiche de vague f) : images des types 13 rendues (0x30771), classes des
    escortes (places 1-2 de C13A, 0xD raw) : celles que la vague n'emploie plus dechargees
    (0x30afb), les siennes (f + 0x35, 2) chargees a la premiere place free (0x307f9). Memoire et
    images : outside model."""
    m.display(0x5363)
    for s in range(10):                  # 0x30771
        if m.o(TYPE, s) == 13:
            m.display(0x70C4, 0xC754 + 4 * s)
            m.so(0xBFE0, s, -1)
    for si in (1, 2):
        b = m.b(0xC13A + 0xD * si)
        if b != -1 and not any(m.w(f + 0x35 + 2 * k) == b for k in range(2)):
            m.display(0x30AFB, si)
            m.sb(0xC13A + 0xD * si, -1)
    for d in range(2):
        w = m.w(f + 0x35 + 2 * d)
        if w != -1 and not any(m.b(0xC13A + 0xD * k) == w for k in range(4)):
            free = [k for k in range(4) if m.b(0xC13A + 0xD * k) == -1]
            if free:
                m.display(0x307F9, w, free[0])
    m.display(0x5386)


def F_6b50(m):                           # bonus de time (word long 9D9C)
    a = lmul(m.w(0x307B) + 1, 1000)
    b = lmul(m.w(0x3079), 100)
    c = s32(m16((m.w(0x3079) + 1) * m.w(0x9D96)) * 2)
    m.sl(0x9D9C, s32(a + b + c))


def F_6b9b(m):                           # time de la vague (9D96)
    m.sw(0x9D96, m16(m.w(0x307B) * 400 + 0x960))


def F_312dd(m):
    """Vague suivante : TrainSim (3077) : music, time ; fiche de vague (DGROUP:682F + 0x4D x
    (660B + C178)) : ships crees (0x3166d) et places between 5 000 et 10 000 du player."""
    if m.w(0x3077):
        m.display(0x7EEB)
        m.sw(0xC4, 0x3C if m.w(0x660B) == -1 else 0x1E)
        F_6b50(m)
        F_6b9b(m)
    if m.w(0x660B) != -1 and m.w(0xAC) == 0:
        f = 0x682F + 0x4D * m16(m.w(0x660B) + m.w(0xC178))
        b = m.b(f + 0x1E)
        v = m.w(0x660B)
        m.sw(0x660B, v + 1)
        if b == v:
            F_30dfc(m, f)
            m.sb(f + 0x1E, -1)
            for d in range(10):
                F_312a4(m, F_3166d(m, m.w(f + 0x39 + 2 * d), m.w(0xC178), d), 5000, 10000)
        else:
            m.sw(0x660B, -1)


def F_45779(m, i, o):
    if m.o(0xCDE2, i) == 6:
        m.so(0xAE4C, i, o)
    else:
        F_4573c(m, i, o)


def F_45eaa(m, i):                       # prend l'order, le group et le point du leader
    c = m.o(0xC960, i)
    if c != -1 and m.o(TYPE, i) >= 12:
        m.so(0xAE4C, i, m.o(0xAE4C, c))
        m.so(0xD3E6, i, m.o(0xD3E6, c))
        m.svec(0xADC4 + 12 * i, m.vec(0xADC4 + 12 * c))
        m.so(0xC960, i, -1)


def F_45f18(m, i):                       # le leader est perdu : i le remplace
    c = m.o(0xC960, i)
    if c != -1 and m.o(TYPE, i) >= 12:
        F_45eaa(m, i)
        m.so(0xC960, i, m.o(0xC960, c))
        for s in range(10):
            if m.o(0xC960, s) == c:
                m.so(0xC960, s, i)


def F_44d82(m, i):
    x = m16(m.o(PILOT, i) - 14)
    F_24410(m, i, F_44d10(m, x, 4))
    F_44d44(m, x, 8)


def F_46337(m, i, c, mode):
    if m.o(0xCDE2, i) != mode:
        F_457a6(m, i, mode)
        if m.b(0xD1A2 + i) > 8 and not F_44d10(m, m16(m.o(PILOT, i) - 14), 8):
            F_44d82(m, i)
    m.sb(TARGET + i, c)


def _place_formation(m, c, off):         # 0x43fbe : place du leader + decalage + 3 x sa speed
    p = m.vec(pv(c))
    for k, axis in ((2, FRONT), (1, TOP), (0, RIGHT)):
        p = _shift(m, p, m.vec(axis + 12 * c), m.w(off + 2 * k))
    v = m.vec(SPEED + 12 * c)
    return [s32(a + 3 * b) for a, b in zip(p, v)]


def F_4432e(m, i, p, c):
    _join(m, i, m.vec(p), c)


def _join(m, i, p, c):
    """0x4432e : rejoindre la place p inside la formation du leader c : rattraper (speed maximale, au-dela de
    3 000 afterburner), regler la speed (0x44018), ou celle du leader ; en place (< 200) :
    axes du leader ; virages bornes a 10 et roll aligne a moins de 700."""
    F_27e41(m, i, [s32(a + b) for a, b in zip(m.vec(pv(i)), m.vec(FRONT + 12 * c))])
    cos1 = m.w(COS_I)
    F_27e41(m, i, p)
    if m.w(COS_I) < 40:
        F_2d124(m, i, 0x500)
    elif m.w(DIST) > 2000:
        F_4596c(m, i)
        if m.w(DIST) > 3000 and m.w(COS_I) > 70 and F_44ee4(m, i):
            F_2f80d(m, i, 5)
    elif m.w(DIST) > 200:
        F_44018(m, i, m.w(DIST), m.l(SETPOINT + 4 * c))
    else:
        F_2d124(m, i, m.l(SETPOINT + 4 * c))
    if m.w(DIST) < 200:
        F_2d1c9(m, i)
        if cos1 > 90:
            F_27bc4(m, c, i)
            return
        if c != -1:
            _aim_vec(m, i, 0, m.vec(FRONT + 12 * c))
    elif F_45440(m, i):
        _aim_vec(m, i, 0, m.vec(VEC_TMP))
    if m.w(DIST) < 700:
        F_4522e(m, i, 10)
        if cos1 > 90:
            m.so(AIMED_ROLL, i, F_27f90(m, i, c))


def F_44473(m, i):                       # mode 8 : tenir sa place inside la formation
    c = m.o(0xC960, i)
    p = _place_formation(m, c, 0xC1FA + 6 * i)
    m.svec(0xCA6A + 12 * i, p)
    _join(m, i, p, c)


def F_424f2(m, i):
    """Ordre 4 (escorte du leader C960) : without leader, order 0 ; leader perdu, i le remplace ; mode
    du leader (4, 6) repris ; puis selon le mode : -1 -> 8, 4 / 6 combat, 8 formation."""
    c = m.o(0xC960, i)
    if c == -1:
        F_45779(m, i, 0)
        return
    if F_451dd(m, c):
        F_45f18(m, i)
        return
    if m.o(0xCDE2, c) in (6, 4) and m.o(0xCDE2, i) != m.o(0xCDE2, c):
        F_46337(m, i, m.b(TARGET + i), m.o(0xCDE2, c))
    mode = m.o(0xCDE2, i)
    if mode == -1:
        F_457a6(m, i, 8)
    elif mode in (4, 6):
        F_421ac(m, i, F_42069(m, i))
    elif mode == 8:
        F_44473(m, i)
    elif mode == 9:
        F_421cd(m, i)
    else:
        F_457a6(m, i, -1)                # (0x41e94)


def F_425d0(m, i):
    if m.o(TEAM, i) == 0:
        F_42466(m, i)
        return
    F_424f2(m, i)


def F_42250(m):                          # l'ailier rompt la formation (6645) : plus de compte
    m.sw(0x6645, 1)
    m.sw(0x6647, -1)


def F_42245(m):                          # the wingman keeps the formation (6645 = 0)
    m.sw(0x6645, 0)


def F_457d0(m, i, mode):                 # tactical mode changed (manoeuvre ended: 0x45821)
    F_2d1c9(m, i)
    F_45821(m, i, -1)
    m.so(0xCDE2, i, mode)


def F_4549b(m, j):
    """An enemy fighter (not in state 9, another team) targeting j from behind (0x4546b) -> CA4A =
    it, 1 ; else CA4A = -1, 0."""
    for s in range(10):
        if m.o(TYPE, s) < 0xC or m.o(STATE, s) == 9 or m.o(TEAM, s) == m.o(TEAM, j):
            continue
        if m.b(TARGET + s) == j and F_4546b(m, j, s):
            m.sw(0xCA4A, s)
            return 1
    m.sw(0xCA4A, -1)
    return 0


def F_42261(m, k):
    """Fin du compte de l'ailier (6647) selon sound pilote k : il rompt la formation, ou attend
    encore (-40) ; pilote 5 : une chance sur deux."""
    if k <= 4 or k in (8, 0xB, 6) or (k == 5 and random(m, 100) < 50):
        F_42250(m)
    else:
        m.sw(0x6647, -40)


def F_221c4(m):                          # message de la radio en cours (8D96)
    return 1 if m.w(0x8D96) > 0 else 0


def F_27f36(m, i, p):
    """Cosinus (x 100) between l'before de i et la direction de i to le point p (B854)."""
    v = [s32(b - a) for a, b in zip(m.vec(pv(i)), m.vec(p))]
    n = s32(m.t.length(v))
    if n != 0:
        v = [fdiv(c, n) for c in v]
    c = m16(m16(flight.dot(v, m.vec(FRONT + 12 * i))) * 100) >> 8
    m.sw(COS_I, c)
    return c


def F_4598f(m, i, j):                    # speed de j
    F_2d124(m, i, m.l(SETPOINT + 4 * j))


def F_422ac(m, i):
    """Ailier, mode 8 : sa place inside la formation (0x44473) ; si un enemy aimed le leader de
    near, compte (6647) puis il rompt, ou le dit a la radio ; sinon, un enemy near : message ;
    far du leader, il le rejoint (afterburner s'il lui tourne le dos et va lentement)."""
    c = m.o(0xC960, i)
    if c == -1:
        c = i
    F_44473(m, i)
    a = m.w(0x662C)
    if F_45cb9(m, c, 0x2EE0):
        if i == a or a == -1:
            if m.w(0x6647) < -1:
                m.sw(0x6647, m.w(0x6647) + 1)
            elif m.w(0x6647) != -1:
                m.sw(0x6647, m.w(0x6647) - 1)
                if m.w(0x6647) == 0:
                    F_42261(m, m.o(PILOT, i))
        if m.w(0x6645):
            F_46337(m, i, m.w(0xCA4A), 6)
        elif i == a and m.w(0x6647) == -1:
            F_24410(m, i, 3)
            m.sw(0x6647, 0x28)
    elif i == a and m.w(0x31C2) != m.w(0x660B) and F_45afa(m, i, 0x3E80) \
            and not F_221c4(m) and m.w(0x6624) == 0:
        F_24410(m, i, 2)
        m.sw(0x31C2, m.w(0x660B))
    if m.o(STATE, i) == -1 and F_27e1d(m, i, c) > 0x2328:
        if F_27f36(m, i, pv(c)) > 0x55 and F_2d1ed(m, i) < 0x6E:
            F_2f80d(m, i, 0xA)
        else:
            F_281ac(m, i, c)
            F_4598f(m, i, c)


def F_423f4(m, i):
    """Ailier, mode 9 (stage BEA8) : 0 -> virage impose (angles vises), 1 -> done, combat de sa
    target ; ensuite remis a 0."""
    e = m.b(0xBEA8 + i)
    if e == 0:
        F_2d1c9(m, i)
        m.so(AIMED_YAW, i, -30)
        m.so(AIMED_ROLL, i, -45)
        m.so(AIMED_PITCH, i, -20)
        m.sb(0xBEA8 + i, e + 1)
    elif e == 1:
        if F_45440(m, i):
            F_46337(m, i, m.b(TARGET + i), 6)
    else:
        m.sb(0xBEA8 + i, 0)


def F_45d23(m, j):
    """Le ship (types 12-13, step en state 9, d'une other equipe que j) le plus near de ceux
    qui visent j (CA4A, distance CE96 ; non signee) ; true s'il y en a un."""
    m.sw(0xCA4A, -1)
    for s in range(10):
        if m.o(TYPE, s) < 12 or m.o(STATE, s) == 9 or m.o(TEAM, s) == m.o(TEAM, j) \
                or m.b(TARGET + s) != j:
            continue
        d = F_27e1d(m, s, j)
        if m.w(0xCA4A) == -1 or (d & 0xFFFF) < (m.w(DIST) & 0xFFFF):
            m.sw(0xCA4A, s)
            m.sw(DIST, d)
    return 1 if m.w(0xCA4A) != -1 else 0


def F_4590e(m, i):                       # demi-speed de sa ship_class
    F_2d124(m, i, s32((m.w(0x49F2 + 0x6F * m.o(CLASS, i)) >> 1) << 8))


def F_282c9(m, i, p):                    # aim le point p, puis yaw aimed retourne (+-90)
    F_28177(m, i, p)
    v = m.o(AIMED_YAW, i)
    m.so(AIMED_YAW, i, v + 0x5A if v < 0 else v - 0x5A)


def F_282fd(m, i, j):
    F_282c9(m, i, pv(j))


def F_42ea2(m, i, j):                    # rejoindre j ; a moins de 5000 : mode 5, se detourner
    d = F_27e1d(m, i, j)
    F_42caa(m, i, j, d)
    if d < 0x1388:
        F_457a6(m, i, 5)
        F_282fd(m, i, j)


def F_42ee7(m, i):
    """Ordre 3 (attaque du ship designe D3E6) : without lui, order 0 ; every les 10 step, un
    ship qui le aimed a moins de 6000 -> combat ; parfois far de lui -> mode 1 ; puis selon le
    mode : -1 -> 5, 1 rejoindre (0x42ea2), 5 enemy near ou demi-speed et detour, 6 combat."""
    j = F_45353(m, m.o(0xD3E6, i))
    if j == -1:
        F_45779(m, i, 0)
        return
    n = m.b(0xC236 + i)
    if int(n / 10) * 10 == n and F_45d23(m, j) and m.w(DIST) < 0x1770 and m.o(0xCDE2, i) != 6:
        F_46337(m, i, m.w(0xCA4A), 6)
    if m.o(0xCDE2, i) != 1 and m.b(0xC236 + i) & 7 == 4 and F_27e1d(m, i, j) > 0x2710:
        F_457a6(m, i, 1)
    mode = m.o(0xCDE2, i)
    if mode == -1:
        F_457a6(m, i, 5)
    elif mode == 1:
        F_42ea2(m, i, j)
    elif mode == 5:
        c = F_45a56(m, i, 0x1B58)
        m.sb(TARGET + i, c)
        if m.b(TARGET + i) != -1:
            F_46337(m, i, m.b(TARGET + i), 6)
        else:
            F_4590e(m, i)
            if F_45440(m, i):
                F_282fd(m, i, j)
    elif mode == 6:
        F_421ac(m, i, F_42069(m, i))
    else:
        F_457a6(m, i, -1)


def F_42466(m, i):
    """Ordre 4 d'un ship de l'equipe 0 (ailier du player) selon sound mode tactique : -1 -> 8,
    4 / 6 combat, 8 formation (0x422ac), 9 virage (0x423f4), les others -> -1."""
    mode = m.o(0xCDE2, i)
    if mode == -1:
        F_457a6(m, i, 8)
    elif mode == 4:
        F_421ac(m, i, F_420b3(m, i))
    elif mode == 6:
        F_421ac(m, i, F_42069(m, i))
    elif mode == 8:
        F_422ac(m, i)
    elif mode == 9:
        F_423f4(m, i)
    else:
        F_457a6(m, i, -1)


def F_42caa(m, i, j, d):                 # rejoindre j (aim, rarement virer ; afterburner)
    if F_45440(m, i):
        if percent(m) < 95:
            F_281ac(m, i, j)
        else:
            F_43ed8(m, i, 20)
    if d > 2000 and F_44ee4(m, i):
        F_2f80d(m, i, 10)
    else:
        F_4596c(m, i)


def F_42d29(m, i, j):
    """Modes 1 et 8 de l'order 2 : rejoindre le leader j ; enemy near -> le combattre (0x4567e,
    non modelise) ; a moins de 5 000 : mode 4 (combat)."""
    d = F_27e1d(m, i, j) & 0xFFFF
    if m.o(TYPE, j) != 1:
        threshold = m16(70 - 15 * maxi(0, mini(4, m.o(PILOT, i))))
        if F_4646e(m, i) > threshold and d > 5000:
            F_42caa(m, i, j, d)
            return
    e = F_45a56(m, i, 10000)
    if e != -1 and ((m16(m.w(DIST) * 3) & 0xFFFF) < d or m.o(TYPE, j) == 1):
        raise NonModelise("combat de group (0x4567e)")
    if d < 5000:
        F_46337(m, i, j, 4)
    else:
        F_42caa(m, i, j, d)



def F_313b8(m, k, f):
    """Formation predefinie (octet +0x28 de la fiche f) : place de k par rapport au leader de head
    (table DGROUP:FE4, 0x30 raw par formation, 6 par place) inside C1FA + 6 k ; sauf leader player
    (without D92) : axes du leader, position au point de navigation + decalage, speed du leader."""
    if m.b(f + 0x28) == -1:
        return
    si, leader = f, k
    while m.b(si + 0x27) != -1:
        leader = F_45353(m, m.b(si + 0x27))
        si = 0x6E80 + 0x2A * m.b(si + 0x27)
    a = 0xFE4 + m16(m.b(f + 0x28) * 0x30) + m.b(f + 0x1B) * 6
    b = 0xFE4 + m16(m.b(si + 0x28) * 0x30) + m.b(si + 0x1B) * 6
    for n in range(3):
        m.sw(0xC1FA + 6 * k + 2 * n, m.w(a + 2 * n) - m.w(b + 2 * n))
    if leader == 0 and m.w(0xD92) == 0:
        return
    F_27bc4(m, leader, k)
    m.svec(pv(k), [s32(x + y) for x, y in zip(m.vec(_point(m.b(si + 8))), m.vec(si + 9))])
    p = m.vec(pv(k))
    for n, axis in ((2, FRONT), (1, TOP), (0, RIGHT)):
        p = _shift(m, p, m.vec(axis + 12 * k), m.w(0xC1FA + 6 * k + 2 * n))
    m.svec(pv(k), p)
    m.sl(SETPOINT + 4 * k, s32(m.w(si + 0x1C) << 8))


# --- un step complet du flight (0x5515) ---------------------------------------------------------------
def _read_object(m, i):                   # (champs read par les modeles de flight.py)
    w = lambda a: m.o(a, i)
    return {"i": i, "type": w(TYPE), "state": w(STATE), "c364": w(0xC364), "ship_class": w(CLASS),
            "timer": w(TIMER), "aim_pitch": w(AIMED_PITCH), "aim_yaw": w(AIMED_YAW),
            "aim_roll": w(AIMED_ROLL), "carburant": m.l(0xBE6C + 4 * i),
            "pitch": w(0xBF42), "yaw": w(0xBD9A), "roll": w(0xD1AC),
            "d1a2": m.b(0xD1A2 + i), "drapeaux_c38c": w(FLAG_BITS),
            "setpoint": m.l(SETPOINT + 4 * i), "position": m.vec(pv(i)),
            "speed": m.vec(SPEED + 12 * i), "right": m.vec(RIGHT + 12 * i),
            "top": m.vec(TOP + 12 * i), "front": m.vec(FRONT + 12 * i)}


def _rotations(m, i):                    # 0x2b155 (flight.rotations)
    o = flight.rotations(m.t, _read_object(m, i))
    for a, n in ((RIGHT, "right"), (TOP, "top"), (FRONT, "front")):
        m.svec(a + 12 * i, o[n])
    for a, n in ((0xBF42, "pitch"), (0xBD9A, "yaw"), (0xD1AC, "roll")):
        m.so(a, i, o[n])


def _motion(m, i):                    # 0x2b1e0 (flight.motion)
    if m.o(TYPE, i) >= 11:
        e = m.o(STATE, i)
        if e == 5:                       # derive : over une fois sur 10
            m.sb(0xC458 + i, 0)
            if random(m, 100) < 10:
                F_4588f(m, i, -1)
        elif e == 6:                     # freinage : speed ramenee a la setpoint
            F_458e1(m, i)
            v = flight.normalise(m.t, m.vec(SPEED + 12 * i))
            m.svec(SPEED + 12 * i, [fmul(c, m.l(SETPOINT + 4 * i)) for c in v])
            if m.l(SETPOINT + 4 * i) == 0:
                F_4588f(m, i, -1)
    o = _read_object(m, i)
    r = flight.motion(m.t, o)
    if o["type"] >= 11 and o["state"] == 1 and o["c364"] != 1 and r["state"] == -1 \
            and m.l(0x9152) != 0:
        m.sl(0x9152, 0)                  # over de la afterburner : sound arrete (0x8494)
    m.svec(SPEED + 12 * i, r["speed"])
    m.svec(pv(i), r["position"])
    m.so(STATE, i, r["state"])
    m.so(TIMER, i, r["timer"])
    m.sl(0xBE6C + 4 * i, r["carburant"])
    if r["c458"] is not None:
        m.sb(0xC458 + i, r["c458"])
    if i == 0 and o["type"] >= 11 and o["state"] < 5 and o["c364"] != 1:
        m.svec(0xBB82, r["acc"])


def _actuator(m, i):                   # 0x2ceb6 (flight.actuator)
    if m.o(STATE, i) == 8:                # ebranle : reprend si flag 1, ou au random
        if F_44df8(m, i, 1):             # (timer ecoule et hold du pilote, 0x46036)
            F_4588f(m, i, -1)
        else:
            if m.o(0xBB8E, i) == -1 and F_46036(m, i, 7):
                m.so(STATE, i, -1)
            return
    o = _read_object(m, i)
    r = flight.actuator(m.t, o)
    for a, n in ((0xBF42, "pitch"), (0xBD9A, "yaw"), (0xD1AC, "roll"),
                 (AIMED_PITCH, "aim_pitch"), (AIMED_YAW, "aim_yaw"),
                 (AIMED_ROLL, "aim_roll")):
        m.so(a, i, r[n])


def F_6d95(m, i, f):
    """Distance de l'objet i au point de la vague f (+0x1f), entier sature (0x26d7c)."""
    v = [s32(b - a) for a, b in zip(m.vec(pv(i)), m.vec(f + 0x1F))]
    return en_word(m.t.length(v))


def F_6dd3(m, i):
    """Premiere des 16 vagues (687C, 0x4D chacune) en waiting (+0x1e = 1) dont le point est a
    moins de +0x2b de l'objet i ; sinon la vague current C178."""
    for v in range(16):
        f = 0x687C + 0x4D * v
        if m.b(f + 0x1E) == 1 and F_6d95(m, i, f) < m.w(f + 0x2B):
            return v
    return m.w(0xC178)


def F_6e09(m):
    """Entretien outside TrainSim (every les 32 step) : le player arrive a une vague -> begin de la
    vague (0x30e9f)."""
    v = F_6dd3(m, 0)
    if v != m.w(0xC178):
        import mission
        mission.F_30e9f(m, v)


def F_5549(m, p):                        # voyant du cockpit (A868 + 6 k) qui s'eteint
    if m.w(p) != 0:
        m.sw(p, m.w(p) - 4)
        m.sw(p + 2, 0)
        m.sw(p + 4, 0)
    else:
        m.sw(p + 2, 0)


def F_55be(m):
    """Entretien : outside TrainSim, every les 32 / 16 step (non modelise) ; view cockpit : voyants qui
    s'eteignent, couleurs envoyees au pilote graphique (outside model)."""
    if m.w(0xAC) == 0 and m.w(0x3077) == 0:
        if m.w(0xC0B8) & 0x1F == 0:
            F_6e09(m)
        if m.w(0xBFF6) and m.w(0xC0B8) & 0xF == 0:
            import asteroids
            asteroids.F_49196(m)
    if m.w(0x6624) == 0:
        for k in range(6):
            F_5549(m, 0xA868 + 6 * k)
            m.display(0x7A46)
    elif m.l(0x8D98) != 0:
        raise NonModelise("0x8494")


def F_450da(m):
    for k in range(10):
        m.so(THREAT, k, -1)


def _smoke(m, s):                        # 0x2b67b, type 12 : fumee d'un ship endommage
    if m.o(SCREEN_X, s) == -0x7FFF or m.w(0xC752) & 3:
        return
    if m.o(0xC17A, s) < m16((m.w(_class(m.o(CLASS, s)) + 0x10) >> 1) - 1):
        return
    k = F_286b8(m)
    if k == -1:
        return
    t = [fmul(c, s32(-(m.o(RADIUS, s) << 8))) for c in m.vec(FRONT + 12 * s)]
    m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(s)), t)])
    t = _vector_random(m, 20)
    m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), t)])
    m.svec(SPEED + 12 * k, [0, 0, 0])
    F_2cacc(m, k, F_ae23(m, 2, 0) + 0x34, s)
    m.so(0xC6D2, k, m.o(0xC6D2, s))
    if F_ae23(m, 3, 0) == 0:
        F_84b2(m, 7, s, -2)


def F_2b67b(m, s):
    t = m.o(TYPE, s)
    if t in (5, 6, 7, 9, 10):
        F_2b534(m, s)
    elif t == 12:
        _smoke(m, s)


def F_43536(m, i):                       # missile : explosion near d'un ship
    if m.o(0xBB8E, i) != -1:
        return
    for s in range(10):
        if s == i or m.o(TYPE, s) < 12:
            continue
        d = F_27e1d(m, i, s)
        if m.w(_class(m.o(CLASS, i)) + 4) > d or (d < 0x32 and random(m, 7) == 0):
            F_2e7c5(m, i, i)
            return


def F_2d245(m):                          # tri des candidats (D240) par distance (BE58)
    n = m.b(0x6649)
    for di in range(n - 1):
        for si in range(di + 1, n):
            if m.w(0xBE58 + 2 * si) < m.w(0xBE58 + 2 * di):
                c, dd = m.b(0xD240 + di), m.w(0xBE58 + 2 * di)
                m.sw(0xBE58 + 2 * di, m.w(0xBE58 + 2 * si))
                m.sb(0xD240 + di, m.b(0xD240 + si))
                m.sw(0xBE58 + 2 * si, dd)
                m.sb(0xD240 + si, c)


def _candidate(m, s):
    n = m.b(0x6649)
    m.sb(0xD240 + n, s)
    m.sw(0xBE58 + 2 * n, m.w(DIST))
    m.sb(0x6649, n + 1)


def _aim_and_rush(m, i):              # aim VEC_TMP, speed de la ship_class + 10
    _aim_vec(m, i, 0, m.vec(VEC_TMP))
    _rush(m, i)


def _rush(m, i):
    m.sl(SETPOINT + 4 * i, s32(s32(F_26ad0(m, i) + 10) << 8))


def F_435b0(m, i):
    """Leurre 0x1D : follow sa target tant qu'elle est ahead ; sinon cherche le ship le plus
    near (< 9 000) ahead et qui lui tourne le dos, de preference d'state de dessin 3, 2, 1 ;
    without target, explose."""
    if m.w(COS_I) >= 0 and m.b(TARGET + i) != -1:
        _aim_and_rush(m, i)
        return
    m.sb(TARGET + i, -1)
    m.sb(0x6649, 0)
    for s in range(10):
        if s == i or m.o(TYPE, s) < 12:
            continue
        F_27ead(m, i, s)
        if m.w(DIST) < 9000 and m.w(COS_I) > 0 and m.w(COS_J) < 0:
            _candidate(m, s)
    F_2d245(m)
    n = m.b(0x6649)
    if n > 0:
        pref = 3
        while pref > 0:
            for k in range(n):
                c = m.b(0xD240 + k)
                if m.o(TYPE, c) == 13 or m.b(0xC458 + c) == pref:
                    m.sb(TARGET + i, c)
                    pref = 0
                    break
            pref -= 1
    if m.b(TARGET + i) == -1:
        F_2e7c5(m, i, i)


def F_436e0(m, i):
    """Leurre 0x1E : active (C364 = 4), choisit le ship enemy (ou without octet BFD6) le plus
    near (< 9 000), puis le aimed a pleine speed."""
    if m.o(0xC364, i) != 4:
        return
    if m.b(TARGET + i) == -1:
        m.sb(0x6649, 0)
        for s in range(10):
            if s == i or m.o(TYPE, s) < 12:
                continue
            if m.o(TEAM, s) == m.o(TEAM, m.b(0xC30E + i)) and m.b(0xBFD6 + s) != -1:
                continue
            d = F_27e1d(m, i, s)
            m.sw(DIST, d)
            if d < 9000:
                _candidate(m, s)
        F_2d245(m)
        if m.b(0x6649) > 0:
            m.sb(TARGET + i, m.b(0xD240))
    else:
        _aim_and_rush(m, i)


def F_4334e(m, i):
    """Decision d'un big ship (type 13) : sequenceur, puis l'order ; without order (-1), rien
    sauf la ship_class 0x15 (non modelisee) ; les others : non modelises."""
    if F_43e01(m, i):
        return
    o = m.o(0xAE4C, i)
    if o == -1:
        if m.o(CLASS, i) == 0x15:
            raise NonModelise("type 13 de ship_class 0x15 (0x43323)")
    elif o == 5:
        F_41f68(m, i)
    else:
        raise NonModelise("order %d d'un type 13 (0x4334e)" % o)


def F_2c0d0(m, i):
    """Decision de l'objet i selon sound type : 12 chasseur (0x4310f), 10 missile, 11 leurre
    (every les 4 step) ; 1, 13 : non modelises."""
    if m.w(0xAC) == 4:
        return
    if m.w(0xAC) == 2 and m.o(TYPE, i) >= 12:
        raise NonModelise("0x3e81e")
    t = m.o(TYPE, i)
    if t == 12:
        F_4310f(m, i)
    elif t == 13:
        F_4334e(m, i)
    elif t == 1:
        raise NonModelise("decision du type %d" % t)
    elif t == 10:
        F_43536(m, i)
    elif t == 11:
        r = m.w(0xC0B8) - int(m.w(0xC0B8) / 4) * 4
        if r != 0 and i != m.w(0x6626):
            return
        c = m.b(TARGET + i)
        if c != -1:
            F_27ead(m, i, c)
        cl = m.o(CLASS, i)
        if cl == 0x1C:
            _rush(m, i)
        elif cl == 0x1D:
            F_435b0(m, i)
        elif cl == 0x1E:
            F_436e0(m, i)
        elif cl == 0x1F:
            _aim_and_rush(m, i)


def F_2fd92(m, i):                       # energie (BE3A) qui remonte to 100
    if i == 0 and m.b(0xD24D) != 0 and (F_ae23(m, 4, 0) & 0xFFFF) < (m.b(0xD24D) & 0xFFFF):
        return
    if m.o(0xBE3A, i) < 100:
        a = m16(m.w(0xC432 + 4 * i) + m.w(0xC430 + 4 * i))
        b = m16(m.w(0xC98A + 4 * i) + m.w(0xC988 + 4 * i))
        m.so(0xBE3A, i, mini(m.o(0xBE3A, i) + (1 if a < b else 2), 100))


def F_2fcbe(m, i):                       # boucliers qui se rechargent (ship_class +0xA step)
    if i == 0 and m.b(0xD24D) > 0:
        n = m.b(0xD24D) + 1
        if m.w(0xC0B8) - int(m.w(0xC0B8) / n) * n != 0:
            return
    for c in range(2):
        a, mx = 0xC430 + 4 * i + 2 * c, 0xC988 + 4 * i + 2 * c
        if m.w(a) > m.w(mx):
            m.sw(a, m.w(mx))
        if m.w(a) < m.w(mx):
            p = m.w(_class(m.o(CLASS, i)) + 0xA)
            if m.w(0xC0B8) - int(m.w(0xC0B8) / p) * p == 0:
                m.sw(a, m.w(a) + 1)


def F_2fc93(m, i):                       # energie -5 par step, si la setpoint est positive
    if m.l(SETPOINT + 4 * i) > 0:
        F_26b7d(m, i, 5)


def F_2b06b(m):
    """Les objects : premiere passe (animation, collisions, rotations, decision, actuator,
    energie), seconde passe (speed et position, boucliers)."""
    F_450da(m)
    for i in range(61):
        t = m.o(TYPE, i)
        if t == 1:
            raise NonModelise("objet de type 1 (0x434cf)")
        if t <= 3:
            continue
        F_2b67b(m, i)
        if m.o(TYPE, i) == 0 or m.o(TYPE, i) < 8:
            continue
        F_2b89d(m, i)
        _rotations(m, i)
        if i < 10 and m.o(STATE, i) == 9:
            continue
        if i != 0:
            F_2c0d0(m, i)
        if i >= 10 or m.o(TYPE, i) < 11:
            continue
        if i != 0:
            _actuator(m, i)
        if m.o(TYPE, i) == 12:
            F_2fd92(m, i)
    for i in range(61):
        if m.o(TYPE, i) > 3:
            _motion(m, i)
            if m.o(TYPE, i) >= 12:
                F_2fcbe(m, i)
                F_2fc93(m, i)


CAMERA_OBJECT = 0x3D


# --- camera scriptee (overlay 0x4a3b0 ; ejection : script DGROUP:2544) ---------------------------
def F_4a6e5(m, script):
    """Debut d'un script de camera (3BCE = 1, 9E9E : words du script) : camera immobile, axes du
    world, premieres commandes ; distance de coupure C42A = 100."""
    m.sw(0x3BCE, 1)
    m.svec(SPEED + 12 * CAMERA_OBJECT, [0, 0, 0])   # (0x26f4a)
    F_27ae2(m, CAMERA_OBJECT)
    m.sw(0x9E9E, script)
    F_4a3b0(m)
    m.sw(0xC42A, 0x64)


def F_4a3b0(m):
    """Commandes du script jusqu'a une waiting : -1 over (3BCC = -1, 3BCE = 0), 0xE n : attendre n
    step (BC08), 3 v : view v sur l'objet 3BCC ; 0xD : over du batch (waiting des rotations)."""
    import mission
    while True:
        p = m.w(0x9E9E) & 0xFFFF
        op = m.w(p)
        if op == -1:
            m.sw(0x3BCC, -1)
            m.sw(0x3BCE, 0)
            return
        if op == 0xE:
            m.sw(0xBC08, m.w(p + 2))
            return
        m.sw(0x9E9E, p + 2)
        k, t = CAMERA_OBJECT, m.w(0x3BCC)

        def arg():
            q = m.w(0x9E9E) & 0xFFFF
            m.sw(0x9E9E, q + 2)
            return m.w(q)

        def rotate(o):                  # yaw, pitch, roll (0x27d50, 0x27d1f, 0x27d81)
            for axis in ("yaw", "pitch", "roll"):
                _rotate_object(m, o, arg(), axis)
        if op == 0:                      # position de la camera (entiers)
            m.svec(pv(k), [s32(arg() << 8) for _ in range(3)])
        elif op == 1:
            rotate(k)
        elif op == 2:                    # speed = before x n
            v_times(m, FRONT + 12 * k, s32(arg() << 8), SPEED + 12 * k)
        elif op == 3:
            mission.F_2a1a4(m, arg(), t)
        elif op == 9:                    # objet 63 aux axes de la camera, tourne ; speed de la
            F_27bc4(m, k, 0x3F)          #  camera + sound before x n
            rotate(0x3F)
            n = s32(arg() << 8)
            u = [fmul(c, n) for c in m.vec(FRONT + 12 * 0x3F)]
            m.svec(SPEED + 12 * k, [s32(a + b) for a, b in zip(m.vec(SPEED + 12 * k), u)])
        elif op == 0xA:                  # speed de 3BCC
            m.svec(SPEED + 12 * k, m.vec(SPEED + 12 * t))
        elif op == 0xB:                  # axes de 3BCC
            F_27bc4(m, t, k)
        elif op == 0xC:                  # position de 3BCC
            m.svec(pv(k), m.vec(pv(t)))
        elif 0 <= op <= 0x10 and op != 0xD:
            raise NonModelise("commande %d de la camera scriptee (0x4a3b0)" % op)
        if m.w(m.w(0x9E9E) & 0xFFFF) == 0xD:
            return


def F_4a68d(m):                          # a chaque step (0x2988d, 3BCE = 1) : waiting du script
    p = m.w(0x9E9E) & 0xFFFF
    op = m.w(p)
    if op == 0xD:                        # (rotations de la camera finies)
        done = 1 if (1 if m.w(0xD24A) == m.w(0xCA3A) else 0) == m.w(0xCE98) else 0
        if not done:
            m.sw(0x9E9E, p + 2)
            F_4a3b0(m)
    elif op == 0xE:
        n = m.w(0xBC08)
        m.sw(0xBC08, n - 1)
        if n < 1:
            m.sw(0x9E9E, p + 4)
            F_4a3b0(m)


def F_2988d(m):                          # camera (objet 61) selon le mode de view (6624)
    if m.w(0x3BCE) == 1:
        F_4a68d(m)
    view = m.w(0x6624)
    if view == 0:                         # cockpit : la camera est le player
        F_27bc4(m, 0, CAMERA_OBJECT)
        m.svec(SPEED + 12 * CAMERA_OBJECT, m.vec(SPEED))
        m.svec(pv(CAMERA_OBJECT), m.vec(pv(0)))
    elif view == 4:
        _view_chase(m)
    elif view == 9:                       # mort du player : camera a sa place, to l'arriere
        k = CAMERA_OBJECT
        F_27bc4(m, 0, k)
        v_neg(m, RIGHT + 12 * k)
        v_neg(m, FRONT + 12 * k)
        m.svec(SPEED + 12 * k, m.vec(SPEED))
        m.svec(pv(k), m.vec(POS))
    elif view == 10:                      # (ejection) inside la capsule : camera = objet 6600
        t = m.b(0x6600)
        F_27bc4(m, t, CAMERA_OBJECT)
        m.svec(SPEED + 12 * CAMERA_OBJECT, m.vec(SPEED + 12 * t))
        m.svec(pv(CAMERA_OBJECT), m.vec(pv(t)))
    elif view == 11:                      # (ejection) to l'objet 6600, a 600 au moins
        k, t = CAMERA_OBJECT, m.b(0x6600)
        d = [s32(b - a) for a, b in zip(m.vec(pv(k)), m.vec(pv(t)))]
        if s32(m.t.length(d)) < 0x25800:
            n = s32(m.t.length(d))     # (0x2754f : normalise, sauf s'il est nul)
            u = [fdiv(c, n) for c in d] if n else list(d)
            u = [s32(a + fmul(c, -0x25800)) for a, c in zip(d, u)]
            m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), u)])
        m.svec(FRONT + 12 * k, d)
        F_27c33(m, k)
        m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), m.vec(SPEED + 12 * k))])
    elif view == 15:                      # (landing) la camera advance de sa speed, tourne
        k = CAMERA_OBJECT                 #  (rotations, 0x2b155), to ses consignes (0x29800)
        m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), m.vec(SPEED + 12 * k))])
        _rotations(m, k)
        _actuator_camera(m)
    elif view == 13:                      # (pilote perdu) la camera recule, nez sur le player
        k = CAMERA_OBJECT
        m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), m.vec(SPEED + 12 * k))])
        _orient(m, k, m.vec(POS))      # (0x26c90(0))
    elif view == 12:                      # pilote automatique : la camera glisse to sa gauche
        k = CAMERA_OBJECT                 #  (10 par step) et follow le player
        t = [fmul(c, -0xA00) for c in m.vec(RIGHT + 12 * k)]
        m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), t)])
        m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), m.vec(SPEED + 12 * k))])
        _orient(m, k, m.vec(POS))      # (0x26c90)
    else:
        raise NonModelise("view %d (0x2988d)" % view)


def _actuator_camera(m):               # 0x29800 (flight.servo sur les rotations de la camera)
    axes = ((0xBFBC, 0xD24A, 0x6601), (0xBE14, 0xCA3A, 0x6603), (0xD226, 0xCE98, 0x6605))
    effort = 0
    for v, c, _ in axes:
        effort = m16(effort + m16(abs(m16(m.w(v) - m.w(c)))))
    for v, c, mx in axes:
        a, b = flight.servo(m.w(v), m.w(c), effort, m.w(mx))
        m.sw(v, a)
        m.sw(c, b)


def _view_chase(m):
    """Vue 4 (after la mort du player) : la camera aimed l'objet 6600 et glisse to un point en
    arriere de lui (500 ou 700 le long de l'before du player), roll aligne sur le sien."""
    k = CAMERA_OBJECT
    t = m.b(0x6600)
    if m.o(TYPE, t) != 0:
        cam = m.vec(pv(k))
        to = [s32(b - a) for a, b in zip(cam, m.vec(pv(t)))]
        back = -500 if m.w(0xC9D) else -700
        p = [fmul(c, s32(back << 8)) for c in flight.normalise(m.t, m.vec(FRONT))]
        p = [s32(a + b) for a, b in zip(p, m.vec(pv(t)))]
        d = [s32(b - a) for a, b in zip(cam, p)]
        slow = s32((7 if m.w(0xC9D) else 25) << 8)
        m.svec(SPEED + 12 * k, [fdiv(c, slow) for c in d])
        while True:                      # 0x8fd6 : moities jusqu'a |c| <= 0xF00
            to = [c >> 1 for c in to]
            if all(-0xF00 <= c <= 0xF00 for c in to):
                break
        m.svec(FRONT + 12 * k, to)
        F_27c33(m, k)
        r = F_27f90(m, k, t)
        m.sw(0xCE98, r)
        if r != 0:
            if m16(abs(r)) > 4:
                m.sw(0x6605, 4)
                _actuator_camera(m)
                _rotations(m, k)
            else:
                m.sw(0xCE98, 0)
                m.svec(TOP + 12 * k, m.vec(TOP))
    m.svec(pv(k), [s32(a + b) for a, b in zip(m.vec(pv(k)), m.vec(SPEED + 12 * k))])


def F_5515(m):
    """Un step du flight : entretien, duration de vie, objects, camera, sound (outside model), compteur."""
    F_55be(m)
    F_2acf9(m)
    F_2b06b(m)
    F_2988d(m)
    m.display(0x8247)
    m.sw(0xC0B8, m.w(0xC0B8) + 1)


# --- commandes du player (03BE, 1135) -----------------------------------------------------------
# Evenement du module d'entrees (8 words) : ship_class (2 button, 3 touche, 5, 6 manette, 13 souris),
# code (button, touche ; souris : gap x), gap y, time (word long), buttons, x, y.
CLASS_PLAYER = 0xC242
STICK_T, STICK_L, STICK_R = 0xC3AA, 0xC3AC, 0xC3AE


def F_5725(m):
    """Manche au keyboard (flight.stick_keyboard) ; pave 5 : cursor recentre (0xb87:6)."""
    o = {"touche": m.b(0x6609), "precedente": m.b(0x660A), "maj": m.keyboard[2],
         "manche_tangage": m.w(STICK_T), "manche_lacet": m.w(STICK_L),
         "manche_roulis": m.w(STICK_R), "c6": m.w(0xC6)}
    if o["touche"] == 0x4C:
        m.entree("cursor")
    o = flight.stick_keyboard(o)
    m.sw(STICK_T, o["manche_tangage"])
    m.sw(STICK_L, o["manche_lacet"])
    m.sw(STICK_R, o["manche_roulis"])
    m.sw(0xC6, o["c6"])
    return o["render"]


def F_5a2e(m):
    """Vitesses de rotation du player depuis le manche (flight.rotations_player)."""
    o = {"ship_class": m.w(CLASS_PLAYER), "manche_tangage": m.w(STICK_T),
         "manche_lacet": m.w(STICK_L), "manche_roulis": m.w(STICK_R), "state": m.o(STATE, 0),
         "bb8e": m.o(0xBB8E, 0), "pitch": m.w(0xBF42), "yaw": m.w(0xBD9A),
         "roll": m.w(0xD1AC)}
    o = flight.rotations_player(m.t, o)
    m.so(STATE, 0, o["state"])
    m.sw(0xBF42, o["pitch"])
    m.sw(0xBD9A, o["yaw"])
    m.sw(0xD1AC, o["roll"])


def F_2f726(m, i):
    """Tir de toutes les armes pretes de categorie 8 (canons) de i ; -1 si un shot echoue."""
    k = 0
    while k < m.b(_weapon(i, 0)):
        if m.w(_class(m.w(_weapon(i, k) + 1)) + 2) == 8 and m.b(_weapon(i, k) + 5) == 0:
            if F_2f228(m, i, k) == -1:
                return -1
        k += 1
    return None


def F_59ea(m):
    """Tir du player : delay ecoule (BB8E = -1) et energie des canons ; display de la target."""
    if m.o(0xBB8E, 0) != -1 or m.o(0xBE3A, 0) <= 0:
        return
    F_2f726(m, 0)
    if m.b(TARGET) != -1 and F_22029(m, 1) == 5:
        m.display(0x24C6D)


def F_2fe2e(m, d):
    """Consigne du player + d x 256 (commande en panne : d - 2, et un sound un step sur trois)."""
    if F_222c0(m, 0):
        d = m16(d - 2)
        if m.w(0xC0B8) - int(m.w(0xC0B8) / 3) * 3 == 0:
            m.sound()
    F_2d09b(m, 0, s32(d << 8))


def F_2fe88(m):
    """Tab : afterburner du player s'il rest de l'energie (prolongee de 2 si le timer est
    a 2 ou moins) ; commande en panne : un sound ; sound de la afterburner (9152)."""
    if m.l(0xBE6C) <= 0:
        return
    if F_222c0(m, 0):
        m.sound()
        return
    if m.o(STATE, 0) != 1:
        n = 8
    elif m.o(TIMER, 0) == 0:
        n = 8
    elif m.o(TIMER, 0) <= 2:
        n = 2
    else:
        return
    F_2f80d(m, 0, n)
    if m.l(0x9152) != 0 and m.w(0xC0B8) != 0:
        return
    m.sl(0x9152, m.sound())


def _mouse(m, ev, buttons0):            # 0x5aed, ship_class 13 : cursor -> manche
    rl = 1 if buttons0 & 4 else 0
    if rl and m.o(STATE, 0) == 1:
        rl = 0
    if m.w(0xC6) == 0:
        m.entree("cursor")
        m.sw(0xC6, 1)
        m.sw(0x84FB, 2)
    x, y = ev[6], ev[7]
    rect = [m.w(0xA816 + 2 * k) for k in range(4)]
    m.sw(0x84EE, x)
    m.sw(0x84F0, y)
    sx, sy = flight.stick_mouse(m.t, x, y, rect)
    if rl:
        m.sw(0xCF, 1)
        m.sw(0xEF, sx)
        m.sw(STICK_R, sx)
        m.sw(0xF1, -sy)
        F_2fe2e(m, div16(m16(-sy), 2))
    elif m.w(0xCF) == 1:
        m.sw(0xCF, 0)
        m.sw(STICK_R, 0)
        m.sw(0xEF, 0)
        m.sw(STICK_L, 0)
        m.sw(0xF1, 0)
        m.sw(STICK_T, 0)
        m.entree("cursor")
    else:
        m.sw(STICK_R, 0)
        m.sw(0xEF, sx)
        m.sw(STICK_L, sx)
        m.sw(0xF1, sy)
        m.sw(STICK_T, sy)


def _joystick(m):                         # 0x5aed, ship_class 6 : manette (C9, CB axes ; CD buttons)
    m.sw(0xCF, 0)
    m.sw(0xC6, 0)
    cd = m.w(0xCD)
    if cd & 3 == 3:
        if m.o(STATE, 0) == 1:
            F_59ea(m)
        else:
            m.sb(0x6609, 0x1C)
    elif cd & 1:
        F_59ea(m)
    rl = 1 if m.w(0xCD) & 2 else 0
    if rl and m.o(STATE, 0) == 1:
        rl = 0
    if rl:
        m.sw(STICK_R, m.w(0xC9))
        F_2fe2e(m, div16(m16(-m.w(0xCB)), 2))
    else:
        if m.w(STICK_R) != 0 and m.b(0xED) == 0:
            m.sw(STICK_R, 0)
            m.sw(0x89B6, -1)
        if m.w(0xC9) != m.w(0x89B6) or m.w(0xCB) != m.w(0x89B8):
            m.sw(STICK_L, m.w(0xC9))
            m.sw(STICK_T, m16(-m.w(0xCB)))
    if m.w(0x80BC + 2 * m.w(0x76D6)) != 0:
        m.sb(0x6609, 0xF)
    if m.b(0x660A) == 0xF and m.w(0xCD) & 2:
        m.sb(0x6609, 0xF)


def _buttons(m, ev):                     # 0x5aed, ship_class 2 : buttons (1 shot, 3 Entree, 2 Tab au
    code = ev[1]                         # double clic)
    time = s32((ev[3] & 0xFFFF) | (ev[4] << 16))
    if code == 1:
        m.sb(0x6609, 0x39)
        if ev[5] & 4:
            if m.o(STATE, 0) == 1:
                F_59ea(m)
            else:
                m.sb(0x6609, 0x1C)
    if code == 3:
        m.sb(0x6609, 0x1C)
    if code == 2 and m.b(0xEE) == 0:
        if (s32(time - m.l(0xE9)) & 0xFFFFFFFF) <= (m.l(0x84C0) & 0xFFFFFFFF):
            m.sb(0x6609, 0xF)
        m.sb(0xEE, 1)
    if m.b(0x660A) == 0xF and code == 2:
        m.sb(0x6609, 0xF)
    m.sl(0xE9, time)


def F_5aed(m):
    """File d'evenements -> manche (C3AA pitch, C3AC yaw, C3AE roll), touche du step (6609 ;
    660A : celle du step precedent) : souris (cursor relatif au centre de la view ; button droit
    au begin du step : roll et setpoint), buttons, keys (0x5725), manette."""
    m.sb(0x660A, m.b(0x6609))
    m.sw(0xD19C, m.w(STICK_L))
    m.sw(0xD19A, m.w(STICK_T))
    m.sw(0xD19E, m.w(STICK_R))
    _, ev = m.entree("peek")
    m.sw(0x84DA, ev[5])
    buttons0 = ev[5]
    m.entree("d8d")
    e6 = m.entree("state")[0]
    ed = m.entree("state")[0]
    e35 = m16(m.entree("state")[0] | m.entree("state")[0])
    e2 = m.entree("state")[0]
    m.sw(0x89C4, e6)
    m.sw(0x89BC, ed)
    m.sw(0x89BE, e35)
    m.sw(0x89C0, e2)
    if ed == 0:
        m.sb(0x6609, m.b(0x6609) | 0x80)
    if e35 == 0:
        m.sb(0x6609, m.b(0x6609) | 0x80)
        if e6 == 0 and m.w(0xC6) == 0:
            m.sb(0xED, 0)
            for a in (STICK_R, STICK_T, STICK_L):
                m.sw(a, 0)
    if e2 == 0:
        m.sb(0xEE, 0)
    while True:
        ship_class, ev = m.entree("poll")
        if ship_class == 0:
            break
        if ship_class == 13:
            _mouse(m, ev, buttons0)
        elif ship_class == 6:
            _joystick(m)
        elif ship_class == 2:
            _buttons(m, ev)
        elif ship_class in (3, 5):
            m.sw(0xCF, 0)
            m.sb(0x6609, ev[1])
            F_5725(m)
    m.d[0x89B6:0x89BC] = m.d[0xC9:0xCF]


# touches propres a la campagne (0x6392, 3077 = 0 ; table de skip cs 0x3be) : 1-9 (0x6607 : reponses
# de la radio), E (ejection), A (pilote automatique), S, H, C (radio), V, B, N (navmap), M, F1-F9
# (views 0x112a:0x61), F12 ; toutes rejoignent ensuite la part commune (0x67a6)
KEYS_CAMPAIGN = set(range(2, 0xB)) | {0x12, 0x1E, 0x1F, 0x23, 0x2E, 0x2F, 0x30, 0x31, 0x32,
                                         0x58} | set(range(0x3B, 0x44))


def F_6347(m):
    """Commandes du step (TrainSim) : file d'evenements, manche, vitesses de rotation, puis la touche
    du step : Espace shot, Tab / pave * afterburner, + / - setpoint, Retour arriere setpoint 0,
    Entree missile ou leurre, Echap over (-1) ; W, G, T, D : displays du cockpit."""
    m.keyboard = m.entree("keyboard")[0]
    F_5aed(m)
    F_5a2e(m)
    si = 1 if m.b(0x660A) != m.b(0x6609) else 0
    ctrl = m.keyboard[0]
    if m.w(0x6624) == 8:
        raise NonModelise("view 8 (0x5fce)")
    if m.w(0x3077) == 0 and m.b(0x6609) in KEYS_CAMPAIGN:
        k = m.b(0x6609)                      # (without nouvel appui : rien, comme l'original)
        if k == 0x12:                        # Ctrl E : ejection (0x64c0), si le siege (systeme 7,
            if si and ctrl and m.b(0xD253) != 4:   # D253) n'est step detruit : draw, 0 -> AE = 2
                if F_ae23(m, m.b(0xD253), 0) == 0:
                    m.sw(0xAE, 2)
                else:
                    import instruments
                    instruments.F_2229e(m)   # (sound de l'echec)
        elif 2 <= k <= 0xA:                  # 1-9 : the radio's option (0x6607)
            import radio
            if si and F_22029(m, 1) == 4 and m.w(0x6624) == 0 and k <= m.w(0xAD8) + 2:
                radio.F_25ed8(m, k - 2)
        elif k == 0x2E:                      # C : the radio (0x647d)
            import cockpit
            import radio
            if si:
                if F_221c4(m):
                    cockpit.F_26004(m)
                elif F_22029(m, 1) != 4:
                    m.display(0x24C6D, 1, 4)
                else:
                    radio.close(m)
        elif (si and k != 0x1E) or k in (0x41, 0x58):
            raise NonModelise("touche %x de la campagne (0x6347)" % k)
    k = m.b(0x6609)
    if k in (0x11, 0x14, 0x20, 0x22):        # cockpit (0x24c6d)
        if si:
            m.display(0x24C6D)
    elif k == 1:                             # Echap : over du TrainSim
        return -1
    elif k in (0x0C, 0x4A, 0x0D, 0x4E):
        if ctrl:
            raise NonModelise("Ctrl + / - (cadence du render, 0x630f)")
        F_2fe2e(m, -1 if k in (0x0C, 0x4A) else 1)
    elif k == 0x0E:
        m.sl(SETPOINT, 0)
    elif k in (0x0F, 0x37):
        F_2fe88(m)
    elif k == 0x19:
        raise NonModelise("pause (0x62af)")
    elif k == 0x1C:
        if si and m.w(0x6632) != -1:
            if m.w(_weapon(0, m.w(0x6632)) + 1) == 0x21:
                raise NonModelise("missile du player (0x303cf)")
            if m.w(0x6626) == -1:
                s = F_2f67e(m, 0)            # leurre du player
                m.sw(0x6626, s)
                if m.w(0x6643) == 1 and s != -1:
                    raise NonModelise("camera sur le leurre (0x2a1bd)")
    elif k == 0x26:
        if si:
            raise NonModelise("sound (L, 0x6993)")
    elif k in (0x2F, 0x32):
        if si and ctrl:
            raise NonModelise("Ctrl %x" % k)
    elif k == 0x39:
        F_59ea(m)
    elif k == 0x1E and m.w(0x3077) == 0:     # A : pilote automatique (scrn de droite : navigation)
        if si:
            m.sw(0xC6, 0)
            if F_22029(m, 1) != 5:
                m.display(0x24C6D, 1, 5)
            F_210be(m)
    if m.w(0xB6) and k in (0x32, 0x24, 0x2C, 0x53):
        raise NonModelise("keys de mise au point (B6)")
    return 0


# --- pilote automatique (touche A ; overlay 10C4 : 0x210be) -------------------------------------------
def F_2d20f(m, s):                       # speed = before x setpoint
    m.svec(SPEED + 12 * s, [fmul(c, m.l(SETPOINT + 4 * s)) for c in m.vec(FRONT + 12 * s)])


def _players_wingman(m, s):             # 0x20f99
    return 1 if s != -1 and m.o(0xC960, s) == 0 else 0


def F_20fb7(m, s, v):                    # setpoint v (entier) et speed en consequence
    m.sl(SETPOINT + 4 * s, s32(v << 8))
    F_2d20f(m, s)


def F_26cfa(m, s_ref, x, y, z):
    """Point : position de s_ref + x droite + y haut + z before (0x26cb5 : axes normalises)."""
    p = m.vec(pv(s_ref))
    for axis, k in ((RIGHT, x), (TOP, y), (FRONT, z)):
        p = _shift(m, p, m.vec(axis + 12 * s_ref), k)
    return p


def F_20fe0(m, s, rank):
    """Place de s autour du player pendant le skip : un ailier du player a sa place inside la
    formation (C1FA + 6 s) ; les others en file derriere, alternes a +-650, decales to le haut
    s'ils gênent l'ailier (662C) -> rank (compteur des places)."""
    if _players_wingman(m, s):
        x, y, z = m.w(0xC1FA + 6 * s), m.w(0xC1FC + 6 * s), m.w(0xC1FE + 6 * s)
    else:
        rank += 1
        x = 0x28A if rank & 1 else -0x28A
        if rank == m.w(0x704):
            x = 0
        y = 0
        z = m16(maxi(1, rank >> 1) * -0x708)
        a = m.w(0x662C)
        if a != -1 and abs(m16(m.w(0xC1FE + 6 * a) - z)) < m16(m.o(RADIUS, s) + m.o(RADIUS, a)):
            y = 0x1F4
    m.svec(pv(s), F_26cfa(m, 0, x, y, z))
    return rank


def F_20f70(m, view, obj, n):             # view imposee, puis n step affiches (0x5515, 0x6ca0)
    import mission
    if hasattr(m, "skip"):             # (images de la cinematique toutes dessinees)
        m.skip = False
    mission.F_2a1a4(m, view, obj)
    for _ in range(n):
        F_5515(m)
        F_6ca0(m)
        m.image()


def F_210be(m):
    """Pilot automatique : refuse (message) near du point de navigation, d'un enemy ou inside un
    field d'asteroids ; sinon les ships de l'equipe 0 suivent le player (ceux qui sont near de
    lui, places en formation ou en file), les others attendent ; view exterieure 0xC (120 step),
    puis skip par bonds de 400 to le point choisi (D263 + 0x19 C462[C684]) jusqu'a 1 000 du
    point, un field, un enemy a moins de 4 000 ou une nouvelle vague (0x45299) ; speed de
    croisiere commune, view du cockpit."""
    import instruments
    import mission
    ac = m.w(0xAC)
    target = m.vec(0xD263 + 0x19 * m.b(0xC462 + m.b(0xC684)))
    if not instruments.F_21c4e(m, 1):
        return
    restore = 1
    d = en_word(m.t.length([s32(b - a) for a, b in zip(m.vec(0xD263 + 0x19 * m.b(0x660D)),
                                                         m.vec(0x689B + 0x4D * m.w(0xC178)))]))
    if d < m16(m.w(0x68A7 + 0x4D * m.w(0xC178)) + 0x19):
        restore = 0
    mission.F_304a9(m)
    m.display(0x83F6)
    m.sw(0x704, 0)
    follow = [0] * 10
    for si in range(10):
        m.sl(SETPOINT + 4 * si, 0)
        m.svec(SPEED + 12 * si, [0, 0, 0])
        if m.o(TYPE, si) < 12 or m.o(STATE, si) == 9 or m.o(TEAM, si) != 0:
            continue
        if F_315db(m, m.o(0xC974, si)):
            if instruments.F_21bfa(m, si, 0x2710):
                continue
            follow[si] = -1
            for a in (AIMED_ROLL, 0xD1AC, AIMED_PITCH, 0xBF42, AIMED_YAW, 0xBD9A):
                m.so(a, si, 0)
            m.so(STATE, si, -1)
            if si != 0 and si != m.w(0x662C):
                m.sw(0x704, m.w(0x704) + 1)
        elif restore:
            F_286e6(m, si)
    d0 = F_27de1(m, 0, target)
    _orient(m, 0, target)
    F_20fb7(m, 0, 0x3C)
    follow[0] = 1
    rank = 0
    for si in range(1, 10):
        if follow[si] != -1:
            continue
        if F_27e1d(m, si, 0) > 0x4E20:
            if _players_wingman(m, si):
                follow[si] = 1
            else:
                follow[si] = 2 if m.vec(0xCA6A + 12 * si) == target else 3
        else:
            if _players_wingman(m, si) or m.vec(0xCA6A + 12 * si) == target:
                follow[si] = 1
            else:
                follow[si] = 3
        if follow[si] == 1:
            rank = F_20fe0(m, si, rank)
            m.svec(SPEED + 12 * si, [fmul(c, 0x3C00) for c in m.vec(FRONT)])
            F_27bc4(m, 0, si)
            m.sl(SETPOINT + 4 * si, m.l(SETPOINT))
            m.svec(SPEED + 12 * si, m.vec(SPEED))
    m.sw(0xAC, 4)
    F_20f70(m, 0xC, 0, 0x78)
    step = [0, 0, 0]
    while m.w(0xAC) == 4:
        step = flight.normalise(m.t, [s32(b - a) for a, b in zip(m.vec(POS), target)])
        step = [fmul(c, 0x19000) for c in step]
        m.svec(POS, [s32(a + b) for a, b in zip(m.vec(POS), step)])
        F_6e09(m)
        import asteroids
        asteroids.F_49196(m)
        dj = F_27de1(m, 0, target)
        di = 0x7FFF
        for si in range(10):
            if m.o(TYPE, si) >= 12 and follow[si] == 0:
                di = mini(di, F_27e1d(m, si, 0))
        if (dj & 0xFFFF) < 0x3E8 or m.w(0xC362) or di < 0xFA0 or F_45299(m, 1):
            m.sw(0xAC, ac)
    m.svec(POS, [s32(a - b) for a, b in zip(m.vec(POS), step)])
    v = m.o(0xAE60, 0)
    for si in range(10):
        if follow[si]:
            v = mini(v, m.w(0x49DC + 0x6F * m.o(CLASS, si) + 0x16))
    rank = 0
    for si in range(10):
        if not follow[si]:
            continue
        F_20fb7(m, si, v)
        if si == 0:
            continue
        if follow[si] in (1, 2):
            rank = F_20fe0(m, si, rank)
        elif follow[si] == 3 and F_27de1(m, si, 0xCA6A + 12 * si) < d0:
            m.svec(pv(si), m.vec(0xCA6A + 12 * si))
    F_5515(m)
    mission.F_2a1a4(m, 0, 0)


# --- render minimal : projection (110B), time du TrainSim (03BE) ----------------------------------
CAMERA_TOP = TOP + 12 * CAMERA_OBJECT    # B492
OBJ63 = 0x3F                               # (objet de travail des views)


def _view_object(m, i, v):                 # 0x29178 (type 3) : angle de l'objet seen de la camera
    v = [s32(-c) for c in v]
    L, az, el = _spherical(m, v)
    if L == 0:
        raise NonModelise("view d'un objet sur la camera (0x29178)")
    F_27ae2(m, OBJ63)
    _rotate_object(m, OBJ63, m16(-az), "yaw")
    _rotate_object(m, OBJ63, m16(-el), "pitch")
    x = flight.normalise(m.t, [flight.dot(m.vec(CAMERA_TOP), m.vec(RIGHT + 12 * OBJ63)),
                             flight.dot(m.vec(CAMERA_TOP), m.vec(TOP + 12 * OBJ63)), 0])
    a = F_8bcb(m, x[1])
    r = a - int(a / 360) * 360
    if x[0] >= 0:
        r = m16(360 - r)
    m.so(0xBEB2, i, r)
    m.so(0xB8F6, i, 0xFF)


def _images_type13(m, i, img):
    """Grand ship (0x294c0) : when sound image change (BFE0), pointeur de la nouvelle (C754 +
    4 i) taken inside le cache de sa ship_class (D94 + 0x94 k, k : emplacement C13A + 0xD k de la ship_class,
    1 ou 2) ou lu inside le fname (0x72db, fname 0x16 + ship_class) ; memoire, scrn : outside model."""
    cl = m.o(CLASS, i)
    if m.o(0xBFE0, i) == img:
        return
    k = 1
    while k < 3 and m.b(0xC13A + 0xD * k) != cl:
        k += 1
    m.so(0xBB02, i, 0)
    m.so(0xBFE0, i, img)
    p = 0xC754 + 4 * i
    if m.w(0xA812) and (m.w(p + 2) >> 8) & 0xC0 != 0xC0:      # (0x9a66)
        m.display(0x5363)
    m.display(0x70C4, p)
    e = (0xD94 + m16(k * 0x94) + 4 * img) & 0xFFFF
    if m.l(e) != 0:
        m.sl(p, m.l(e))
    else:
        if m.w(0xA812):
            m.display(0x5363)
        m.sb(0x914A, cl + 0x16)
        m.sl(p, m.display_l(0x72DB, cl + 0x16, img, 0))
    m.display(0x5386)


def F_29246(m, i, v):
    """Vue d'un ship (types 11 a 13) : strip d'elevation (30 degres) et direction (12) views
    de la camera -> view logique (62) ; image BB02 = octet 4174 + view, flags B7CA = octet 422E +
    view << 4 (jeux +0x3E : type 11 ou ship_class 0x1B ; +0x7C : ship_class 0x15), angle BEB2 (roll seen
    de la camera, tables des views 9F5A / A242). Type 13 (images chargees) : non modelise."""
    A, B, C = m.vec(0xC74), m.vec(0xC80), m.vec(0xC8C)
    v = [s32(-c) for c in v]
    L, az, el = _spherical(m, v)
    if L == 0:
        raise NonModelise("ship sur la camera (0x29246)")
    A, C = flight.rotate(m.t, m16(-az), A, C, yaw=True)
    B, C = flight.rotate(m.t, m16(-el), B, C)
    B = flight.normalise(m.t, B)
    C = flight.normalise(m.t, C)
    w1 = _in_frame(m, C, i)
    w2 = _in_frame(m, m.vec(CAMERA_TOP), i)
    L, a2, e2 = _spherical(m, w1)
    if L == 0:
        raise NonModelise("view d'un ship (0x29246)")
    az, el = a2, e2
    strip = int(el / 30) + 3
    r = el - int(el / 30) * 30
    if r > 15:
        strip = mini(strip + 1, 6)
    elif r < -15:
        strip = maxi(strip - 1, 0)
    q = 12 - int(az / 30)
    direction = q - int(q / 12) * 12
    r = az - int(az / 30) * 30
    if r > 15:
        q = direction + 11
        direction = q - int(q / 12) * 12
    elif r < -15:
        q = direction + 1
        direction = q - int(q / 12) * 12
    if strip == 0:
        view = 0
    elif strip == 6:
        view = 0x3D
    else:
        view = m16((strip - 1) * 12 + direction + 1)
    x = flight.normalise(m.t, [flight.dot(w2, m.vec(0x9F5A + 12 * view)),
                             flight.dot(w2, m.vec(0xA242 + 12 * view)), 0])
    ang = F_8bcb(m, x[1])
    if x[0] >= 0:
        ang = m16(360 - ang)
    t = m.o(TYPE, i)
    if t == 11 or m.o(CLASS, i) == 0x1B:
        view += 0x3E
    elif m.o(CLASS, i) == 0x15:
        view += 0x7C
    img = m.b(0x4174 + view)
    if img == 0:
        ang = m16(ang + 0x5A)
    if img == 0x24 and t != 11:
        ang = m16(ang - 0x5A)
    m.so(0xB7CA, i, m16(m.b(0x422E + view) << 4))
    ang = ang - int(ang / 360) * 360
    if ang < 0:
        ang += 360
    m.so(0xBEB2, i, ang)
    if t == 13:
        _images_type13(m, i, img)
        return
    m.so(0xBB02, i, img)


def F_28d7b(m):
    """Projection des objects 0-60 (render) : vector inside le repere de la camera (CE9A + 12 i),
    position a l'scrn (ACC4 x, AD44 y ; 0x8001 : non dessine), profondeur (B862 ; precedente
    C8C2), scale (B8F6) ; types 3, 4, 11-13 : angle, image, flags. Debut : verrouillage de
    la target du cockpit (0x23aa2, outside model)."""
    m.sw(0x662A, -1)
    m.display(0x23AA2)
    l2 = m.w(0x3BE0) >> 1
    for i in range(0x3D):
        t = m.o(TYPE, i)
        if t == 0 or t == 7 or i == m.w(0x7A6):
            continue
        m.so(0xC8C2, i, m.o(0xB862, i))
        m.so(0xB862, i, 0)
        if t == 1:
            m.so(SCREEN_X, i, -0x7FFF)
            continue
        p = m.vec(pv(i))
        v = p if t in (2, 3) else [s32(a - b) for a, b in zip(p, m.vec(0xAC9E))]
        d = s32(m.t.length(v))
        lim = s32(m.w(0xC42A) << 8)
        cache = lim > d or (t == 4 and d > 0x57800)
        if not cache:
            c = _in_frame(m, v, CAMERA_OBJECT)
            m.svec(CAMERA + 12 * i, c)
            cache = lim > c[2] or fdiv(c[2], d) < 0x94
        if not cache:
            r = s32(m.o(RADIUS, i) << 8)
            if r >= d:
                d = s32(r + 1)
            if t >= 5:
                e = m16(fmul(fdiv(s32(l2 << 16), s32(d - r)), m.o(0xC6D2, i) & 0xFFFF) >> 8)
                e = maxi(mini(e, 0x2000), 0)
                m.so(0xB8F6, i, e)
                cache = e <= 4
        if cache:
            m.so(SCREEN_X, i, -0x7FFF)
            continue
        m.so(0xB862, i, m16(d >> 8))
        m.so(SCREEN_X, i, m16(fdiv(fmul(s32(l2 << 8), c[0]), c[2]) >> 8))
        m.so(0xAD44, i, m16(fdiv(fmul(s32(l2 << 8), c[1]), c[2]) >> 8))
        if t == 3:
            if m.o(0xB8F6, i) == 0xFF:
                _view_object(m, i, v)
        elif t == 4:
            e = m16(fmul(fdiv(s32(m.w(0xC42A) << 8), d), 0x900) >> 8)
            if e > 3:
                e = 3
            e = m16((m.o(0xBEB2, i) & 0x10) + (3 - e) * 4)
            m.so(0xBB02, i, m16(e + ((m.o(0xBB8E, i) + m.w(0xC0B8)) & 3)))
        elif 11 <= t <= 13:
            F_29246(m, i, v)


def F_556c(m):                           # secousse de l'scrn (view cockpit)
    if m.w(0x9EFC) == 0:
        return
    a = m.w(0x80F8)
    if a in (9, 0xD):
        m.display(0x7A5E)
        m.sw(0xB4, 1)
        m.sw(0x9EFC, 0)
    elif a == 0x13:
        m.sw(0x9EFC, m.w(0x9EFC) - 4)
        m.display(0x7A46)


def F_2a9a6(m):
    """Decor qui follow la camera (objects 0x22-0x30) : le first sorti de l'scrn (SCREEN_X 0x8001)
    est replace, un seul par call. Type 2 (au far) : direction au random du cote ou le player
    tourne (pitch BF42, yaw BD9A), image au random. Type 4 (poussiere) : ahead la camera, a
    une distance au random (plus far si elle advance to la camera), decalage au random ; deux
    chances sur huit seulement. Avant, un objet de type 0, 9 ou 0x21 redevient du scenery (0x3B) ; inside
    une zone d'asteroids (C362), la poussiere s'efface (0x48f22), puis le field follow (0x490b7)."""
    _scenery(m)
    if m.w(0xC362):
        import asteroids
        asteroids.F_490b7(m)


def _scenery(m):
    import asteroids
    zone = m.w(0xC362) != 0
    cam = CAMERA_OBJECT
    m.svec(0xB856, m.vec(0xBE1A))        # (point de reference de l'image precedente)
    base = [s32(a + b) for a, b in zip([fmul(c, 0xC800) for c in m.vec(FRONT + 12 * cam)],
                                       [fmul(c, 0x1400) for c in m.vec(SPEED + 12 * cam)])]
    m.svec(0xBE1A, base)
    rel = [s32(a - b) for a, b in zip(base, m.vec(0xB856))]
    for s in range(0x22, 0x31):
        if m.o(SCREEN_X, s) != -0x7FFF:
            continue
        di = F_ae23(m, 7, 0)
        if zone:
            if s < 0x2A:
                asteroids.F_48f22(m, s)
        elif m.o(TYPE, s) in (9, 0x21, 0):
            F_2cacc(m, s, 0x3B, -1)
            di = 0
        t = m.o(TYPE, s)
        if t == 2:
            if di != 0:
                continue
            if m.w(0xBF42) | m.w(0xBD9A) == 0:
                continue
            F_27bc4(m, 0x3D, 0x3F)
            if m.w(0xBF42):
                m.sw(0x914E, -45 if m.w(0xBF42) < 0 else 45)
                m.sw(0x914C, F_44de3(m, 45))
            if m.w(0xBD9A) and (m.w(0xBF42) == 0 or F_ae23(m, 1, 0)):
                m.sw(0x914C, -45 if m.w(0xBD9A) < 0 else 45)
                m.sw(0x914E, F_44de3(m, 45))
            h, a = flight.rotate(m.t, m.w(0x914E), m.vec(0xB4AA), m.vec(0xB7AA))
            m.svec(0xB4AA, h)
            m.svec(0xB7AA, a)
            d, a = flight.rotate(m.t, m.w(0x914C), m.vec(0xB1AA), m.vec(0xB7AA), yaw=True)
            m.svec(0xB1AA, d)
            m.svec(0xB7AA, a)
            m.svec(pv(s), [fmul(c, 0x3A9800) for c in m.vec(0xB7AA)])
            m.so(0xBB02, s, m16(F_ae23(m, 5, 0) + 0x20))
            return
        if t != 4 or di >= 2:
            continue
        v = [fmul(c, 0xA00) for c in _in_frame(m, m.vec(SPEED + 12 * cam), 0x3D)]
        z = v[2]
        if z >= 0:
            r = F_ae23(m, m16(z >> 8), 0)
            d = m16(2 * r + 2 * m.w(0xC42A))
            d = m16(d + F_ae23(m, 0x15E, 0))
        else:
            d = m16(m.w(0xC42A) + F_ae23(m, 0x28, 0))
        d &= 0xFFFF
        a = F_44de3(m, m16(d >> 1))
        b = F_44de3(m, m16(d >> 1))
        k = 8 if z > 0 else 9
        F_2a78b(m, s, rel, m16(d), s32((a << k) + v[0]), s32((b << k) + v[1]))
        return


def F_2a78b(m, s, p, d, r2, r1):
    """Objet de scenery s (ship_class 0x3B) : p + d x before + r2 x droite + r1 x haut de la camera
    (B792, B192, B492), + AC9E ; speed au random (+-2) ; angle au random."""
    F_2cacc(m, s, 0x3B, -1)
    for axis, k in ((0xB792, s32(d << 8)), (0xB192, r2), (0xB492, r1)):
        t = [fmul(c, k) for c in m.vec(axis)]
        p = [s32(a + b) for a, b in zip(p, t)] if axis == 0xB792 else [s32(b + a) for a, b in zip(p, t)]
    m.svec(pv(s), [s32(a + b) for a, b in zip(p, m.vec(0xAC9E))])
    m.svec(SPEED + 12 * s, _vector_random(m, 2))
    a = F_ae23(m, 3, 0)
    b = F_ae23(m, 3, 0)
    m.so(0xBEB2, s, m16(a + (maxi(m16(1 - b), 0) << 4)))



def F_6b06(m):
    """Rendu, une image sur [B2] : secousse, projection ; poussiere (0x2a9a6), flammes des
    moteurs (0x2f8ea, 0x2fab7), tri et dessin, cockpit : outside model (boundaries). Rend 1 si
    l'image est rendue."""
    F_556c(m)
    m.sw(0xB0, m.w(0xB0) - 1)
    if m.w(0xB0) > 0:
        return 0
    m.sw(0xB0, m.w(0xB2))
    m.sw(0xC752, m.w(0xC752) + 1)
    F_28d7b(m)
    F_2a9a6(m)
    for off in (0x2F8EA, 0x2FAB7, 0x8818, 0x8939):
        m.display(off)
    if m.w(0x6624) == 0:
        m.display(0x23C9E)
    return 1


def F_6bfa(m):
    """TrainSim, une fois par image rendue : time (9D96) - 1 et un point (9D98), over a 0 (AE =
    4) ; pendant la pause between les vagues (C4 > 0) : display seul (0xd820, 0x6bae, 0x2746,
    0xd83e, 0x109b2 : outside model)."""
    if m.w(0x3077) == 0:
        return
    m.display(0xD820)
    m.display(0x6BAE)
    if m.w(0xC4) > 0:
        for off in (0x2746, 0xD83E, 0x109B2):
            m.display(off)
        return
    m.sl(0x9D98, s32(m.l(0x9D98) + 1))
    m.sw(0x9D96, m.w(0x9D96) - 1)
    if m.w(0x9D96) <= 0:
        m.sw(0xAE, 4)


def F_6ca0(m):
    """Fin d'un turn de loop : render (0x6b06) ; TrainSim : time (0x6bfa), pause between les vagues
    (C4) : a sound terme, player ramene au centre s'il est trop far, bonus de time, vague
    suivante (307B) ou over (AE = 1). Dessin et cockpit : boundaries."""
    if not F_6b06(m):
        return
    m.display(0x221E2)
    F_6bfa(m)
    m.display(0x23DCC)
    m.display(0x53BB)
    if m.w(0x6624) == 0:
        m.display(0x23DE7)
    if m.w(0x3077):
        m.display(0x7A76)
        if m.w(0xC4) != 0:
            m.sw(0xC4, m.w(0xC4) - 1)
            if m.w(0xC4) == 0:
                if s32(m.t.length(m.vec(pv(0)))) > 0x271000:
                    m.svec(pv(0), [0, 0, 0])
                m.sl(0x9D98, s32(m.l(0x9D98) + m.l(0x9D9C)))
                if m.w(0x660B) == -1:
                    m.sw(0xAE, 1)
                else:
                    m.sw(0x307B, m.w(0x307B) + 1)
                m.display(0x7A5E)
    if m.w(0xB4):
        m.sw(0xB4, 0)
        m.display(0x7A5E)
    else:
        m.display(0x8897)


def loop_turn(m):
    """Un turn de la loop du flight (0x6ec3) : commandes, step, render ; cockpit (0x24bba, outside
    model). Rend 0, ou la nouvelle value de AE (over du flight)."""
    if F_6347(m) == -1:
        m.sw(0xAE, 5)
        return 5
    if m.w(0xAE) == 0:
        F_5515(m)
        F_6ca0(m)
        m.display(0x24BBA)
    return m.w(0xAE)
