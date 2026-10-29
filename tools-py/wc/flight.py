#!/usr/bin/env python3
# Modele du motion du flight de l'original (docs/analysis.md, "Logique du flight") : virgule fixe 24.8
# au bit near (fmul, fdiv, length), rotations, reorthonormalisation des axes, speed et position
# d'un objet. Reference pour le 68030 ; verifie contre le code original (tools-py/wc/test_flight.py).
# Tables (cosine, length, classes) lues inside le segment des payload : celui du bench (DGROUP
# vivant) ou celui de WC.EXE (payload initiales).
import struct

M = 0xFFFFFFFF


def s32(x):
    x &= M
    return x - (1 << 32) if x & 0x80000000 else x


def fmul(a, b):
    """(a x b) >> 8 sur les valeurs absolues (produit 64 bits, 32 bits gardes), sign remis :
    troncature to 0 (0x8a7a)."""
    r = ((abs(a) & M) * (abs(b) & M) >> 8) & M
    return s32(-r if (a < 0) != (b < 0) else r)


def fdiv(a, b):
    """(a x 256) / b sur les valeurs absolues, division longue de l'original (0x89ec) : 32 turns
    (zeros de head sautes), puis 8 turns ou le bit sortant du quotient n'between step inside le rest ;
    sign remis."""
    q, d, r = abs(a) & M, abs(b) & M, 0
    n = 32
    while True:                         # zeros de head
        c = q >> 31
        q = (q << 1) & M
        if c:
            break
        n -= 1
        if n == 0:
            q = 0
            break
    if n:
        while True:
            r = ((r << 1) | c) & M
            if r >= d:
                r -= d
                q |= 1
            n -= 1
            if n == 0:
                break
            c = q >> 31
            q = (q << 1) & M
        for _ in range(8):
            q = (q << 1) & M
            r = (r << 1) & M
            if r >= d:
                r -= d
                q |= 1
    return s32(-q if (a < 0) != (b < 0) else q)


class Tables:
    """Tables du segment des payload (raw de DGROUP)."""

    def __init__(self, dgroup):
        self.d = bytes(dgroup)

    @classmethod
    def from_exe(cls, exe):
        """Donnees initiales du segment des payload inside WC.EXE (fname 0x1200 + 0x12310) : les
        tables du motion y sont (identiques en cours de part ; classes : acceleration)."""
        d = exe[0x13510:0x13510 + 0x10000]
        return cls(d + bytes(0x10000 - len(d)))

    def word(self, a):
        return struct.unpack_from("<H", self.d, a)[0]

    def octet(self, a):
        return self.d[a]

    def cos(self, angle):
        """0x8b45 / 0x8ae9 : table de 91 cosine (DGROUP:3C92, 256 = 1), angle en degres."""
        a = angle % 360 if angle < 0 else angle
        t = lambda k: struct.unpack_from("<h", self.d, 0x3C92 + 2 * k)[0]
        if a < 90:
            return t(a)
        if a < 180:
            return -t(180 - a)
        if a < 270:
            return -t(a - 180)
        return t(360 - a)

    def sin(self, angle):
        a = angle + 360 if angle < 0 else angle
        t = lambda k: struct.unpack_from("<h", self.d, 0x3C92 + 2 * k)[0]
        if a < 90:
            return t(90 - a)
        if a < 180:
            return t(a - 90)
        if a < 270:
            return -t(270 - a)
        return -t(a - 270)

    def factor(self, A, B):
        """Hypotenuse : factor f (8.8) tel que hyp(A, B) ~ A x f >> 8 (0x8d72) : rapport B/A
        en 8.8 par une division 16 bits, puis le plus near des keys d'un tree binary
        (keys DGROUP:4008, liens 3F54 / 3F55, facteurs 40BC)."""
        cl = 8
        if A >> 16:
            while A >> 16:
                A >>= 1
                B >>= 1
            while B >> 16:
                A >>= 1
                B >>= 1
            A >>= cl
        elif A == 0:
            return self.word(0x416E)
        elif B >> 16:
            while B >> 16:
                A >>= 1
                B >>= 1
            A >>= cl
        else:
            while not (B & 0x8000) and cl:
                B = (B << 1) & 0xFFFF
                cl -= 1
            A >>= cl
        if A == 0:
            return self.word(0x416E)
        q = (B // A) & 0xFFFF
        best_node = 0x2A
        d = (q - self.word(0x4060)) & 0xFFFF
        if q < self.word(0x4060):
            c = self.octet(0x3F54 + 0x54)
            d = (-d) & 0xFFFF
        else:
            c = self.octet(0x3F55 + 0x54)
        best = d
        while c != 0xFF:
            k = self.word(0x4008 + 2 * c)
            e = (q - k) & 0xFFFF
            if q < k:
                next = self.octet(0x3F54 + 2 * c)
                e = (-e) & 0xFFFF
            else:
                next = self.octet(0x3F55 + 2 * c)
            if e < best:
                best = e
                best_node = c
            c = next
        return self.word(0x40BC + 2 * best_node)

    def length(self, v):
        """0x8e41 : length approchee, hypotenuses successives depuis la plus grande composante
        (x max : z puis y ; y max : x puis z ; z max : x puis y)."""
        x, y, z = (abs(c) & M for c in v)
        if x > y:
            order = (z, x, y) if z > x else (x, z, y)
        else:
            order = (z, x, y) if z > y else (y, x, z)
        m, b1, b2 = order
        h = (self.factor(m, b1) * m >> 8) & M
        return (self.factor(h, b2) * h >> 8) & M


# --- vecteurs (110B) ---------------------------------------------------------------------------
def dot(a, b):                     # 0x273f4
    return s32(fmul(a[0], b[0]) + fmul(a[1], b[1]) + fmul(a[2], b[2]))


def cross(a, b):                    # 0x2748e
    return [s32(fmul(a[1], b[2]) - fmul(a[2], b[1])), s32(fmul(a[2], b[0]) - fmul(a[0], b[2])),
            s32(fmul(a[0], b[1]) - fmul(a[1], b[0]))]


def normalise(t, v):                   # 0x2754f
    n = s32(t.length(v))
    if n == 0:
        return list(v)
    return [fdiv(c, n) for c in v]


def rotate(t, angle, a, b, yaw=False):
    """0x27641 (pitch : haut, before), 0x27957 (roll : droite, haut) ; 0x277cc (yaw :
    droite, before, signes inverses)."""
    c, s = t.cos(angle), t.sin(angle)
    a2, b2 = [], []
    for k in range(3):
        if yaw:
            a2.append(s32(fmul(a[k], c) + fmul(b[k], s)))
            b2.append(s32(fmul(b[k], c) - fmul(a[k], s)))
        else:
            a2.append(s32(fmul(a[k], c) - fmul(b[k], s)))
            b2.append(s32(fmul(a[k], s) + fmul(b[k], c)))
    return a2, b2


def reorthonormalise(t, droite, haut, before):      # 0x27c33
    droite = cross(haut, before)
    haut = cross(before, droite)
    return normalise(t, droite), normalise(t, haut), normalise(t, before)


# --- un objet --------------------------------------------------------------------------------
def rotations(t, o):
    """0x2b155 : o = dict(droite, haut, before, pitch, yaw, roll) ; chaque rotation non
    nulle est appliquee (puis reorthonormalisation) et sa speed ramenee de 1 to 0."""
    o = dict(o)
    for name in ("pitch", "yaw", "roll"):
        a = o[name]
        if a == 0:
            continue
        if name == "pitch":
            o["top"], o["front"] = rotate(t, a, o["top"], o["front"])
        elif name == "yaw":
            o["right"], o["front"] = rotate(t, a, o["right"], o["front"], yaw=True)
        else:
            o["right"], o["top"] = rotate(t, a, o["right"], o["top"])
        o["right"], o["top"], o["front"] = reorthonormalise(t, o["right"], o["top"], o["front"])
        o[name] = a + 1 if a < 0 else a - 1
    return o


def acceleration(t, i, ship_class, octet_d1a2):
    """0x26bda : acceleration de la ship_class (DGROUP:49DC + 0x6F x ship_class, +0x1C, word long), + un
    tiers (division entiere to 0) pour les objects 0-9 dont l'octet DGROUP:D1A2 + i exceeds 8."""
    a = struct.unpack_from("<i", t.d, 0x49DC + 0x6F * ship_class + 0x1C)[0]
    if i < 10 and octet_d1a2 > 8:
        a = s32(a + int(a / 3))
    return a


def motion(t, o):
    """0x2b1e0 : ship (type >= 11, state < 5, word C364 != 1) : speed aim (state 1,
    afterburner : before x speed de afterburner, -200 de carburant ; state 3 : nulle, -140 ;
    timer C68A decompte, a 0 l'state revient a -1 et la setpoint reprend ; sinon before x
    setpoint), step de speed borne par l'acceleration (doublee en states 1 et 3) ; puis, pour
    whole objet de type > 3, position += speed. o : dict(i, type, state, timer, carburant,
    position, speed, before, setpoint, ship_class, d1a2, drapeaux_c38c, c364) -> dict mis a jour
    (+ acc : step de speed ; c458 : octet d'state du dessin, 2 ou 3, None si inchange). Les
    states 5 et 6 (before la speed : tirages au random) ne sont step modelises."""
    o = dict(o)
    acc = [0, 0, 0]
    o["c458"] = None
    if o["type"] >= 11 and o["state"] < 5 and o["c364"] != 1:
        aim = None
        if o["state"] in (1, 3):
            o["timer"] = ((o["timer"] - 1 + 0x8000) & 0xFFFF) - 0x8000
            if o["timer"] == 0:
                o["state"] = -1
            elif o["state"] == 1:
                rec = 0x49DC + 0x6F * class_(o)
                v = struct.unpack_from("<h", t.d, rec + 0x14)[0]
                v = (((v * 2 + 0x28) + 0x8000) & 0xFFFF) - 0x8000
                aim = [fmul(c, s32(v << 8)) for c in o["front"]]
                o["carburant"] = s32(o["carburant"] - 200)
                o["c458"] = 3
            else:
                aim = [0, 0, 0]
                o["carburant"] = s32(o["carburant"] - 140)
        if aim is None:
            aim = [fmul(c, o["setpoint"]) for c in o["front"]]
        d = [s32(aim[k] - o["speed"][k]) for k in range(3)]
        n = s32(t.length(d))
        if n > 0:
            a = acceleration(t, o["i"], o["ship_class"], o["d1a2"])
            if (o["drapeaux_c38c"] & 1) and a < 0x500:
                a = 0x500
            if o["state"] in (1, 3):
                a = s32(a << 1)
            cosine = fdiv(dot(d, o["front"]), n)
            a = (fmul(a, s32(cosine + 0x200)) & M) >> 1
            r = fdiv(a, n)
            r = r if r <= 0x100 else 0x100
            acc = [fmul(c, r) for c in d]
            if o["state"] != 1:
                o["c458"] = 2
        o["speed"] = [s32(acc[k] + o["speed"][k]) for k in range(3)]
    if o["type"] > 3:
        o["position"] = [s32(o["position"][k] + o["speed"][k]) for k in range(3)]
    o["acc"] = acc
    return o


def class_(o):
    return o["ship_class"]


# --- commandes du player ---------------------------------------------------------------------
def m16(x):
    return ((x + 0x8000) & 0xFFFF) - 0x8000


def div16(a, b):
    """idiv : division to 0."""
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q


def rotations_player(t, o):
    """0x5a2e : vitesses de rotation du player depuis le manche (C3AA pitch, C3AC yaw,
    C3AE roll, -9..9) et les maximums de sa ship_class (DGROUP:C242 ; +0x20 yaw, +0x22 pitch,
    +0x24 roll, degres par step) : pitch = max x manche / 8, yaw et roll : - max x manche
    / 8 (produit tronque a 16 bits, division to 0). Etat 8 (vrille ?) : si BB8E = -1, output
    de l'state when les trois maximums depassent les vitesses, sinon le manche les freine.
    o : dict(ship_class, manche_tangage, manche_lacet, manche_roulis, state, bb8e, pitch, yaw,
    roll) -> dict mis a jour."""
    o = dict(o)
    rec = 0x49DC + 0x6F * o["ship_class"]
    mx = lambda k: struct.unpack_from("<h", t.d, rec + k)[0]
    if o["state"] == 8:
        if o["bb8e"] != -1:
            return o
        if mx(0x20) > o["yaw"] and mx(0x22) > o["pitch"] and mx(0x24) > o["roll"]:
            o["state"] = -1
            return o
        o["yaw"] = m16(o["yaw"] - o["manche_lacet"])
        o["pitch"] = m16(o["pitch"] - o["manche_tangage"])
        return o
    o["pitch"] = div16(m16(mx(0x22) * o["manche_tangage"]), 8)
    o["yaw"] = div16(m16(-m16(mx(0x20) * o["manche_lacet"])), 8)
    o["roll"] = div16(m16(-m16(mx(0x24) * o["manche_roulis"])), 8)
    return o


# touche (code du PC) -> axes du manche : (axis, +1 / -1) ; pave 7 9 1 3 : deux touches
_DIAG = {0x47: (0x48, 0x4B), 0x49: (0x48, 0x4D), 0x4F: (0x50, 0x4B), 0x51: (0x50, 0x4D)}
_AXES = {0x48: ("manche_tangage", 1), 0x50: ("manche_tangage", -1),
         0x4D: ("manche_lacet", 1), 0x4B: ("manche_lacet", -1),
         0x34: ("manche_roulis", 1), 0x53: ("manche_roulis", 1),
         0x33: ("manche_roulis", -1), 0x52: ("manche_roulis", -1)}


def stick_keyboard(o):
    """0x5725 : manche au keyboard. o : dict(touche (DGROUP:6609, octet sign), precedente
    (DGROUP:660A), maj (une touche Maj enfoncee), manche_*) -> dict (manche_*, c6 = 0 si un axis
    a bouge, render : 1 - number de keys inconnues). Un axis : direction oppose -> 0 ; Maj -> +-9 ;
    sub 9 : +1 ; a 9 : +1 si la touche precedente est relachee (bit 7), sinon -1 (de meme en
    negatif). Pave 5 : manche au centre (et cursor recentre)."""
    o = dict(o)
    k = o["touche"]
    lst = list(_DIAG.get(k, (k,)))
    render = 1
    for c in lst:
        if c == 0x4C:
            o["manche_tangage"] = o["manche_lacet"] = o["manche_roulis"] = 0
            continue
        if c not in _AXES:
            render -= 1
            continue
        axis, direction = _AXES[c]
        o["c6"] = 0
        v = o[axis] * direction
        if v < 0:
            v = 0
        else:
            if o["maj"]:
                v = 9
            if v < 9:
                v += 1
            elif o["precedente"] < 0:
                v += 1
            else:
                v -= 1
        o[axis] = v * direction
    o["render"] = render
    return o


def stick_mouse(t, x, y, rect, roll=False):
    """Branche souris de 0x5aed : position (x, y) du cursor -> crans du manche. Ecart au
    centre de la view (rect = x0, y0, x1, y1 : DGROUP:A816..A81C ; x : + 1), crans par les seuils
    DGROUP:00D1 (x) et 00DD (y) (first threshold plus big que l'gap), +-8 a 4 pixels des
    bords, bornes a +-8. Sans button : yaw = cran x, pitch = cran y, roll 0 ; button
    (roll) : roll = cran x (et la setpoint varie de -cran y / 2, par 0x2fe2e). Rend (cran x,
    cran y)."""
    x0, y0, x1, y1 = rect
    threshold = lambda a, k: struct.unpack_from("<h", t.d, a + 2 * k)[0]
    dx = m16(x - div16(m16(x1 - x0), 2) + 1)
    dy = m16(y - div16(m16(y1 - y0), 2))
    i = 0
    while threshold(0xD1, i) <= abs(dx):
        i += 1
    sx = -i if dx < 0 else i
    j = 0
    while threshold(0xDD, j) <= abs(dy):
        j += 1
    sy = -j if dy < 0 else j
    if m16(x - 4) <= x0:
        sx = -8
    if m16(x + 4) >= x1:
        sx = 8
    if m16(y - 4) <= y0:
        sy = -8
    if m16(y + 4) >= y1:
        sy = 8
    sx = max(-8, min(8, sx))
    sy = max(-8, min(8, sy))
    return sx, sy


def change_setpoint(setpoint, delta, vmax):
    """0x2d09b : setpoint += delta, bornee par la speed maximale (word DGROUP:AE60 + 2 i,
    << 8) puis par 0. Touches + / - (a chaque step tant qu'elles sont enfoncees) : delta = +-256
    (0x2fe2e : -2 si la commande de speed est en panne) ; Retour arriere : setpoint = 0."""
    c = s32(setpoint + delta)
    m = s32(vmax << 8)
    if c > m:
        c = m
    if c < 0:
        c = 0
    return c


def afterburner(t, o, n=8):
    """0x2f80d (Tab : 0x2fe88, s'il rest du carburant et que la commande n'est step en panne) :
    si |speed| < 5 x speed de la ship_class (0x26ad0, << 8), l'state passe a 1 (0x4588f : si
    l'state est sub 7 ou sub 1) et le timer (C68A) a n (8 ; 2 pour prolonger when il rest
    2 step ou moins), ou 0 si l'state n'est step devenu 1. o : dict(i, state, timer, speed,
    ship_class, d1a2, drapeaux_c38c) -> dict."""
    o = dict(o)
    lg = t.length(o["speed"])
    rec = 0x49DC + 0x6F * o["ship_class"]
    v = struct.unpack_from("<h", t.d, rec + 0x14)[0]
    if o["i"] < 10 and o["d1a2"] > 8:
        v = m16(v + div16(v, 3))
    threshold_ = (5 * (s32(v << 8) & M)) & M
    if lg < threshold_:
        if o["state"] < 7 or o["state"] < 1:
            o["state"] = 1
        if o["state"] == 8 and (o["drapeaux_c38c"] & 1):
            o["state"] = -1
        o["timer"] = n if o["state"] == 1 else 0
    return o


# --- IA des ships : actuator ---------------------------------------------------------
def servo(speed, aimed, effort, vmax):
    """0x2cdd0 : rapproche la speed de rotation de l'angle restant aimed (degres, ramene inside
    -180..180) d'au plus step = max(1, |speed - aimed| x vmax / effort) (produit tronque a 16
    bits, division to 0), puis l'angle restant diminue de la speed without changer de sign.
    Effort nul : seul l'angle restant change. Rend (speed, aimed)."""
    if effort != 0:
        if aimed > 180:
            aimed = m16(aimed - 360)
        if aimed < -180:
            aimed = m16(aimed + 360)
        step_ = max(div16(m16(m16(abs(m16(speed - aimed))) * vmax), effort), 1)
        if not (aimed == speed and abs(speed) <= step_):
            if aimed > 0:
                d = max(min(m16(min(aimed, step_) - speed), step_), -step_)
            else:
                d = min(max(m16(max(aimed, -step_) - speed), -step_), step_)
            speed = m16(speed + d)
    if aimed != 0:
        aimed = max(m16(aimed - speed), 0) if aimed > 0 else min(m16(aimed - speed), 0)
    return speed, aimed


def actuator(t, o):
    """0x2ceb6 (ships 1 a 9, type >= 11, after la decision) : effort = total des |speed
    - angle restant| des trois axes, puis asservissement de chaque axis (pitch : angle restant
    DGROUP:C6BE + 2 i, maximum +0x22 de la ship_class ; yaw : C378, +0x20 ; roll : B8E2, +0x24).
    Etat 8 non modelise. o : dict(ship_class, pitch, yaw, roll, aim_pitch, aim_yaw,
    aim_roll) -> dict."""
    o = dict(o)
    rec = 0x49DC + 0x6F * o["ship_class"]
    mx = lambda k: struct.unpack_from("<h", t.d, rec + k)[0]
    effort = m16(abs(m16(o["pitch"] - o["aim_pitch"])) + abs(m16(o["yaw"] - o["aim_yaw"]))
                 + abs(m16(o["roll"] - o["aim_roll"])))
    for axis, k in (("pitch", 0x22), ("yaw", 0x20), ("roll", 0x24)):
        o[axis], o["aim_" + axis] = servo(o[axis], o["aim_" + axis], effort, mx(k))
    return o


# --- random ------------------------------------------------------------------------------------
def random(state, n):
    """0x86b6 : number de 0 a n (n non sign sur 16 bits) ; state : 32 bits (DGROUP:3BD0 word
    haut, 3BD2 word bas), registre a decalage : autant de decalages a gauche que n a de bits,
    0xB400 sur le word bas a chaque bit sorti ; value = word haut & mask, draw refait tant
    qu'elle exceeds n. Rend (value, nouvel state). n = 0 : 0, state inchange."""
    if n == 0:
        return 0, state
    bits = n.bit_length()
    mask = (1 << bits) - 1
    while True:
        for _ in range(bits):
            c = state >> 31
            state = (state << 1) & M
            if c:
                state ^= 0xB400
        v = (state >> 16) & mask
        if v <= n:
            return v, state
