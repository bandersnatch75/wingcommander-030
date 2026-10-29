#!/usr/bin/env python3
# Model of the motion of the flight of the original (docs/analysis.md, "Flight logic") : 24.8 fixed point
# to the bit (fmul, fdiv, length), rotations, re-orthonormalisation of the axes, speed and position
# of an object. Reference for the 68030 ; checked against the original code (tools-py/wc/test_flight.py).
# Tables (cosine, length, classes) read in the data segment : that of the bench (live
# DGROUP) or that of WC.EXE (initial data).
import struct

M = 0xFFFFFFFF


def s32(x):
    x &= M
    return x - (1 << 32) if x & 0x80000000 else x


def fmul(a, b):
    """(a x b) >> 8 on the absolute values (64-bit product, 32 bits kept), sign put back :
    truncation towards 0 (0x8a7a)."""
    r = ((abs(a) & M) * (abs(b) & M) >> 8) & M
    return s32(-r if (a < 0) != (b < 0) else r)


def fdiv(a, b):
    """(a x 256) / b on the absolute values, long division of the original (0x89ec) : 32 turns
    (leading zeros skipped), then 8 turns where the bit leaving the quotient does not enter the remainder ;
    sign put back."""
    q, d, r = abs(a) & M, abs(b) & M, 0
    n = 32
    while True:                         # leading zeros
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
    """Tables of the data segment (bytes of the DGROUP)."""

    def __init__(self, dgroup):
        self.d = bytes(dgroup)

    @classmethod
    def from_exe(cls, exe):
        """Initial data of the data segment in WC.EXE (file 0x1200 + 0x12310) : the
        tables of the motion are there (identical during the game ; classes : acceleration)."""
        d = exe[0x13510:0x13510 + 0x10000]
        return cls(d + bytes(0x10000 - len(d)))

    def word(self, a):
        return struct.unpack_from("<H", self.d, a)[0]

    def octet(self, a):
        return self.d[a]

    def cos(self, angle):
        """0x8b45 / 0x8ae9 : table of 91 cosines (DGROUP:3C92, 256 = 1), angle in degrees."""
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
        """Hypotenuse : factor f (8.8) such that hyp(A, B) ~ A x f >> 8 (0x8d72) : ratio B/A
        in 8.8 by a 16-bit division, then the closest of the keys of a binary tree
        (keys DGROUP:4008, links 3F54 / 3F55, factors 40BC)."""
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
        """0x8e41 : approximate length, successive hypotenuses from the largest component
        (x max : z then y ; y max : x then z ; z max : x then y)."""
        x, y, z = (abs(c) & M for c in v)
        if x > y:
            order = (z, x, y) if z > x else (x, z, y)
        else:
            order = (z, x, y) if z > y else (y, x, z)
        m, b1, b2 = order
        h = (self.factor(m, b1) * m >> 8) & M
        return (self.factor(h, b2) * h >> 8) & M


# --- vectors (110B) -----------------------------------------------------------------------------------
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
    """0x27641 (pitch : top, front), 0x27957 (roll : right, top) ; 0x277cc (yaw :
    right, front, signs reversed)."""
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


# --- an object ----------------------------------------------------------------------------------------
def rotations(t, o):
    """0x2b155 : o = dict(right, top, front, pitch, yaw, roll) ; each non-zero rotation
    is applied (then re-orthonormalisation) and its speed brought from 1 towards 0."""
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
    """0x26bda : acceleration of the ship_class (DGROUP:49DC + 0x6F x ship_class, +0x1C, long), + a
    third (integer division towards 0) for the objects 0-9 whose byte DGROUP:D1A2 + i exceeds 8."""
    a = struct.unpack_from("<i", t.d, 0x49DC + 0x6F * ship_class + 0x1C)[0]
    if i < 10 and octet_d1a2 > 8:
        a = s32(a + int(a / 3))
    return a


def motion(t, o):
    """0x2b1e0 : ship (type >= 11, state < 5, word C364 != 1) : aimed speed (state 1,
    afterburner : front x afterburner speed, -200 of fuel ; state 3 : zero, -140 ;
    timer C68A counts down, at 0 the state goes back to -1 and the set point takes over again ; else front x
    set point), speed step bounded by the acceleration (doubled in states 1 and 3) ; then, for
    every object of type > 3, position += speed. o : dict(i, type, state, timer, fuel,
    position, speed, front, setpoint, ship_class, d1a2, flags_c38c, c364) -> updated dict
    (+ acc : speed step ; c458 : drawing state byte, 2 or 3, None if unchanged). The
    states 5 and 6 (before the speed : random draws) are not modelled."""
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
                o["fuel"] = s32(o["fuel"] - 200)
                o["c458"] = 3
            else:
                aim = [0, 0, 0]
                o["fuel"] = s32(o["fuel"] - 140)
        if aim is None:
            aim = [fmul(c, o["setpoint"]) for c in o["front"]]
        d = [s32(aim[k] - o["speed"][k]) for k in range(3)]
        n = s32(t.length(d))
        if n > 0:
            a = acceleration(t, o["i"], o["ship_class"], o["d1a2"])
            if (o["flags_c38c"] & 1) and a < 0x500:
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


# --- commands of the player ---------------------------------------------------------------------------
def m16(x):
    return ((x + 0x8000) & 0xFFFF) - 0x8000


def div16(a, b):
    """idiv : division towards 0."""
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q


def rotations_player(t, o):
    """0x5a2e : rotation speeds of the player from the stick (C3AA pitch, C3AC yaw,
    C3AE roll, -9..9) and the maxima of his ship_class (DGROUP:C242 ; +0x20 yaw, +0x22 pitch,
    +0x24 roll, degrees per step) : pitch = max x stick / 8, yaw and roll : - max x stick
    / 8 (product truncated to 16 bits, division towards 0). State 8 (spin ?) : if BB8E = -1, exit
    from the state when the three maxima exceed the speeds, else the stick brakes them.
    o : dict(ship_class, stick_pitch, stick_yaw, stick_roll, state, bb8e, pitch, yaw,
    roll) -> updated dict."""
    o = dict(o)
    rec = 0x49DC + 0x6F * o["ship_class"]
    mx = lambda k: struct.unpack_from("<h", t.d, rec + k)[0]
    if o["state"] == 8:
        if o["bb8e"] != -1:
            return o
        if mx(0x20) > o["yaw"] and mx(0x22) > o["pitch"] and mx(0x24) > o["roll"]:
            o["state"] = -1
            return o
        o["yaw"] = m16(o["yaw"] - o["stick_yaw"])
        o["pitch"] = m16(o["pitch"] - o["stick_pitch"])
        return o
    o["pitch"] = div16(m16(mx(0x22) * o["stick_pitch"]), 8)
    o["yaw"] = div16(m16(-m16(mx(0x20) * o["stick_yaw"])), 8)
    o["roll"] = div16(m16(-m16(mx(0x24) * o["stick_roll"])), 8)
    return o


# key (PC code) -> axes of the stick : (axis, +1 / -1) ; keypad 7 9 1 3 : two keys
_DIAG = {0x47: (0x48, 0x4B), 0x49: (0x48, 0x4D), 0x4F: (0x50, 0x4B), 0x51: (0x50, 0x4D)}
_AXES = {0x48: ("stick_pitch", 1), 0x50: ("stick_pitch", -1),
         0x4D: ("stick_yaw", 1), 0x4B: ("stick_yaw", -1),
         0x34: ("stick_roll", 1), 0x53: ("stick_roll", 1),
         0x33: ("stick_roll", -1), 0x52: ("stick_roll", -1)}


def stick_keyboard(o):
    """0x5725 : stick on the keyboard. o : dict(key (DGROUP:6609, signed byte), previous
    (DGROUP:660A), shift (a Shift key held), stick_*) -> dict (stick_*, c6 = 0 if an axis
    has moved, result : 1 - number of unknown keys). An axis : opposite direction -> 0 ; Shift -> +-9 ;
    below 9 : +1 ; at 9 : +1 if the previous key is released (bit 7), else -1 (the same in
    negative). Keypad 5 : stick at the centre (and cursor centred again)."""
    o = dict(o)
    k = o["key"]
    lst = list(_DIAG.get(k, (k,)))
    render = 1
    for c in lst:
        if c == 0x4C:
            o["stick_pitch"] = o["stick_yaw"] = o["stick_roll"] = 0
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
            if o["shift"]:
                v = 9
            if v < 9:
                v += 1
            elif o["previous"] < 0:
                v += 1
            else:
                v -= 1
        o[axis] = v * direction
    o["result"] = render
    return o


def stick_mouse(t, x, y, rect, roll=False):
    """Mouse branch of 0x5aed : position (x, y) of the cursor -> notches of the stick. Gap from the
    centre of the view (rect = x0, y0, x1, y1 : DGROUP:A816..A81C ; x : + 1), notches by the thresholds
    DGROUP:00D1 (x) and 00DD (y) (first threshold bigger than the gap), +-8 at 4 pixels from the
    edges, bounded to +-8. Without button : yaw = notch x, pitch = notch y, roll 0 ; button
    (roll) : roll = notch x (and the set point varies by -notch y / 2, through 0x2fe2e). Returns (notch x,
    notch y)."""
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
    """0x2d09b : setpoint += delta, bounded by the maximum speed (word DGROUP:AE60 + 2 i,
    << 8) then by 0. Keys + / - (at each step while they are held) : delta = +-256
    (0x2fe2e : -2 if the speed command is damaged) ; Backspace : setpoint = 0."""
    c = s32(setpoint + delta)
    m = s32(vmax << 8)
    if c > m:
        c = m
    if c < 0:
        c = 0
    return c


def afterburner(t, o, n=8):
    """0x2f80d (Tab : 0x2fe88, if there is fuel left and the command is not damaged) :
    if |speed| < 5 x speed of the ship_class (0x26ad0, << 8), the state goes to 1 (0x4588f : if
    the state is below 7 or below 1) and the timer (C68A) to n (8 ; 2 to extend when there are
    2 steps or less left), or 0 if the state has not become 1. o : dict(i, state, timer, speed,
    ship_class, d1a2, flags_c38c) -> dict."""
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
        if o["state"] == 8 and (o["flags_c38c"] & 1):
            o["state"] = -1
        o["timer"] = n if o["state"] == 1 else 0
    return o


# --- AI of the ships : actuator -----------------------------------------------------------------------
def servo(speed, aimed, effort, vmax):
    """0x2cdd0 : brings the rotation speed closer to the remaining aimed angle (degrees, brought into
    -180..180) by at most step = max(1, |speed - aimed| x vmax / effort) (product truncated to 16
    bits, division towards 0), then the remaining angle decreases by the speed without changing sign.
    Zero effort : only the remaining angle changes. Returns (speed, aimed)."""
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
    """0x2ceb6 (ships 1 to 9, type >= 11, after the decision) : effort = total of the |speed
    - remaining angle| of the three axes, then control of each axis (pitch : remaining angle
    DGROUP:C6BE + 2 i, maximum +0x22 of the ship_class ; yaw : C378, +0x20 ; roll : B8E2, +0x24).
    State 8 not modelled. o : dict(ship_class, pitch, yaw, roll, aim_pitch, aim_yaw,
    aim_roll) -> dict."""
    o = dict(o)
    rec = 0x49DC + 0x6F * o["ship_class"]
    mx = lambda k: struct.unpack_from("<h", t.d, rec + k)[0]
    effort = m16(abs(m16(o["pitch"] - o["aim_pitch"])) + abs(m16(o["yaw"] - o["aim_yaw"]))
                 + abs(m16(o["roll"] - o["aim_roll"])))
    for axis, k in (("pitch", 0x22), ("yaw", 0x20), ("roll", 0x24)):
        o[axis], o["aim_" + axis] = servo(o[axis], o["aim_" + axis], effort, mx(k))
    return o


# --- random -------------------------------------------------------------------------------------------
def random(state, n):
    """0x86b6 : number from 0 to n (n unsigned on 16 bits) ; state : 32 bits (DGROUP:3BD0 high
    word, 3BD2 low word), shift register : as many shifts to the left as n has bits,
    0xB400 on the low word at each bit shifted out ; value = high word & mask, draw redone while
    it exceeds n. Returns (value, new state). n = 0 : 0, state unchanged."""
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
