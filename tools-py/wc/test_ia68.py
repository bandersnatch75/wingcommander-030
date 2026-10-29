#!/usr/bin/env python3
# Test de l'IA et des combats en 68030 (src/ia.i, src/combat.i) contre le model (ia.py), sur des
# states de parties reelles (capture_combat.py, test_objet68.py) :
#   test_ia68.py case [GRAINE [OPS]] : case -> build/data/iat.bin (states en order 68000 : jamais
#     diffuse) ; OPS : numeros d'operations separes par des virgules (default : toutes)
#   test_ia68.py compare : emu/hd/IAT.BIN (IAT.PRG inside Hatari) contre le model : segment des
#     payload entier after l'call, value rendue, sounds (poignees 1, 2, 3...), calls d'display
#     (rendent 0, 1, 0, 1... ; 1, 0, 1... inside les case impairs), branche non modelisee.
# Chaque case part d'un state, eventuellement force (manoeuvre, target, state, degats... : written
# avec le model puis convertis : correctifs en order 68000). Verifie aussi que la navmap de l'state
# (state68.py) couvre chaque word et word long lu ou written par le model.
import os
import random
import struct
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import ia
import state68
import start_state
import boundaries
import mission
import test_flight

ROOT = Path(__file__).resolve().parents[2]
STATES = [ROOT / "build/data/states_combat.npz", ROOT / "build/data/states_real.npz"]
CASE = ROOT / "build/data/iat.bin"
OUTPUT = ROOT / "emu/hd/IAT.BIN"
TABLES = test_flight.TABLES


class MemT(ia.Mem):
    falcon = True                        # (8CF4 : recherche bornee, comme mission.i)
    """Memoire du model : access releves (navmap), sounds et displays simules comme inside IAT.PRG.
    Pas releves : les reads de _read_object et les ecritures qui ne changent rien (le model,
    comme l'original, relit puis reecrit state, timer, energie... de every les objects jusqu'a
    60 : au-dela de 10, ces tableaux recouvrent leurs voisins ; without effet, quel que soit l'order
    des raw, tant que la value ne change step)."""

    def __init__(self, d, num=0):
        super().__init__(d, TABLES)
        self.access = {}
        self.log = []
        self.nsons = 0
        self.mute = 0
        self.num = num                   # number du case : parite des valeurs des displays

    def display(self, off, *args):
        f = boundaries.BOUNDARIES.get(off)
        if f:                            # (boundaries faites par le Falcon : mission.i)
            return f(self, *args) or 0
        self.log.append(off)
        return (len(self.log) - 1 + self.num) & 1

    def display_l(self, off, *args):
        f = boundaries.BOUNDARIES.get(off)
        return (f(self, *args) or 0) if f else self.display(off)

    def turn(self, entrees):
        """Entrees scriptees d'un turn de loop (keyboard, peek, states, evenements)."""
        keyboard, peek, states, evs = entrees
        self.file = [("keyboard", keyboard, None), ("peek", peek[0], peek)] + [
            ("state", e, None) for e in states] + [("poll", e[0], e) for e in evs]

    def entree(self, kind):
        if kind in ("d8d", "cursor"):      # (journalises, comme inside IAT.PRG)
            self.log.append(0xEAD0 if kind == "d8d" else 0xCA76)
            return 0, None
        if not self.file or self.file[0][0] != kind:
            raise ia.NonModelise("entree %s (script)" % kind)
        _, v, ev = self.file.pop(0)
        return v, ev

    def sound(self):
        self.nsons += 1
        return self.nsons

    def _a(self, a, t):
        if not self.mute:
            self.access.setdefault(a & 0xFFFF, set()).add(t)

    def _written(self, a, t, before):
        if bytes(self.d[a & 0xFFFF:(a & 0xFFFF) + abs(t)]) != before:
            self._a(a, t)

    def w(self, a):
        self._a(a, 2)
        return super().w(a)

    def sw(self, a, v):
        before = bytes(self.d[a & 0xFFFF:(a & 0xFFFF) + 2])
        super().sw(a, v)
        self._written(a, 2, before)

    def l(self, a):
        self._a(a, 4)
        return super().l(a)

    def sl(self, a, v):
        before = bytes(self.d[a & 0xFFFF:(a & 0xFFFF) + 4])
        super().sl(a, v)
        self._written(a, 4, before)

    def b(self, a):
        self._a(a, 1)
        return super().b(a)

    def sb(self, a, v):
        self._a(a, 1)
        super().sb(a, v)

    def vec(self, a):
        for k in range(3):
            self._a(a + 4 * k, 4)
        return super().vec(a)

    def svec(self, a, v):
        for k in range(3):
            self.sl(a + 4 * k, v[k])


def vector(args):
    return [ia.s32(x) for x in args[3:6]]


_read_object = ia._read_object


def read_object_mute(m, i):
    if isinstance(m, MemT):
        m.mute += 1
        try:
            return _read_object(m, i)
        finally:
            m.mute -= 1
    return _read_object(m, i)


ia._read_object = read_object_mute

# number -> (name, call du model (m, args) -> value rendue)
OPS = {
    1: ("objects 0x2b06b", lambda m, a: ia.F_2b06b(m)),
    2: ("duration de vie 0x2acf9", lambda m, a: ia.F_2acf9(m)),
    3: ("decision 0x2c0d0", lambda m, a: ia.F_2c0d0(m, a[0])),
    4: ("collisions 0x2b89d", lambda m, a: ia.F_2b89d(m, a[0])),
    5: ("animation 0x2b67b", lambda m, a: ia.F_2b67b(m, a[0])),
    6: ("manoeuvre 0x477e8", lambda m, a: ia.F_477e8(m, a[0])),
    7: ("tirs 0x2ea1d", lambda m, a: ia.F_2ea1d(m, a[0], a[1])),
    8: ("shot 0x2f228", lambda m, a: ia.F_2f228(m, a[0], a[1])),
    9: ("degats 0x2d349", lambda m, a: ia._damage(m, a[0], a[1], a[2], vector(a))),
    10: ("destruction 0x2e7c5", lambda m, a: ia.F_2e7c5(m, a[0], a[1])),
    11: ("vague 0x312dd", lambda m, a: ia.F_312dd(m)),
    12: ("pilote 0x4310f", lambda m, a: ia.F_4310f(m, a[0])),
    13: ("situation 0x449d4", lambda m, a: ia.F_449d4(m, a[0])),
    14: ("menace 0x43e01", lambda m, a: ia.F_43e01(m, a[0])),
    15: ("missile 0x2f782", lambda m, a: ia.F_2f782(m, a[0], a[1], a[2], a[3])),
    16: ("explosion 0x2e449", lambda m, a: ia.F_2e449(m, a[0])),
    17: ("debris 0x2e03b", lambda m, a: ia.F_2e03b(m, a[0])),
    18: ("step complet 0x5515", lambda m, a: ia.F_5515(m)),
    19: ("fiche 0x2cacc", lambda m, a: ia.F_2cacc(m, a[0], a[1], a[2])),
    20: ("radio 0x2d2b8", lambda m, a: ia.F_2d2b8(m, a[0], a[1])),
    21: ("step en continuous 0x5515", None),     # (a[0] step d'affilee, compares a chaque step)
    22: ("loop en continuous 0x6ec3", None),  # (a[0] turns de loop, entrees scriptees)
    23: ("stage du TrainSim 0x41adb", None),  # (state construit depuis WC.EXE : stage, puis
                                             #  a[0] - 1 turns)
    24: ("mission de la campagne 0x40514", None),   # (idem : mission (a[2], a[3]), puis turns)
}
CONTINUOUS, LOOP, STAGE, MISSION = 21, 22, 23, 24
PARTS = (CONTINUOUS, LOOP, STAGE, MISSION)     # (parties entieres, comparees step a step)
SCRIPTED = (LOOP, STAGE, MISSION)            # (entrees scriptees)
TURNS = int(__import__("os").environ.get("TURNS", "300"))
KEYS_FLIGHT = [0x48, 0x50, 0x4B, 0x4D, 0x34, 0x33, 0x52, 0x53, 0x4C, 0x47, 0x49, 0x4F, 0x51, 0x39,
               0x0F, 0x37, 0x0C, 0x0D, 0x4A, 0x4E, 0x0E, 0x11, 0x14, 0x22, 0x1C]


def script_entrees(rnd, turns):
    """Entrees de turns de loop, comme les rendrait le module d'entrees de l'original : par
    turn, Ctrl / Alt / Maj, state courant (peek), 5 states, evenements (souris, buttons, keys,
    manette) termines par la ship_class 0. Rend [(keyboard, peek, states, [evenements])]."""
    x, y, buttons, t = 160, 80, 0, 1000
    hold = None                         # touche hold
    res = []
    for _ in range(turns):
        t += rnd.randint(2, 4)
        evs = []
        if rnd.random() < 0.5:                         # souris
            dx, dy = rnd.randint(-40, 40), rnd.randint(-30, 30)
            x, y = max(0, min(319, x + dx)), max(0, min(199, y + dy))
            evs.append((13, dx, dy, t & 0xFFFF, t >> 16, buttons, x, y))
        if rnd.random() < 0.15:                        # buttons (1 gauche, 2 droit)
            b = rnd.choice([1, 2, 2, 3])
            buttons = rnd.choice([0, 1, 4, 5])
            evs.append((2, b, 0, t & 0xFFFF, t >> 16, buttons, x, y))
        elif rnd.random() < 0.1:
            buttons = 0
        if rnd.random() < 0.3:                         # touches : appui, repetition, relachement
            if hold is not None and rnd.random() < 0.4:
                evs.append((3, hold | 0x80, 0, t & 0xFFFF, t >> 16, buttons, x, y))
                hold = None
            else:
                hold = rnd.choice(KEYS_FLIGHT)
                evs.append((3, hold, 0, t & 0xFFFF, t >> 16, buttons, x, y))
        if rnd.random() < 0.03:                        # manette
            evs.append((6, 0, 0, t & 0xFFFF, t >> 16, 0, x, y))
        rnd.shuffle(evs)
        evs.append((0, 0, 0, t & 0xFFFF, t >> 16, buttons, x, y))
        keyboard = (0, 0, 1 if rnd.random() < 0.15 else 0)
        peek = (0, 0, 0, t & 0xFFFF, t >> 16, buttons, x, y)
        states = (6 if rnd.random() < 0.05 else 0, 13 if evs[0][0] == 13 or rnd.random() < 0.2 else 0,
                 3 if hold is not None else 0, 0, 2 if buttons else 0)
        res.append((keyboard, peek, states, evs))
    return res


def encode_script(sc):
    out = bytearray()
    for keyboard, peek, states, evs in sc:
        out += bytes(keyboard) + b"\0"
        out += struct.pack(">8h", *[ia.m16(v) for v in peek])
        out += struct.pack(">5h", *states)
        for e in evs:
            out += struct.pack(">8h", *[ia.m16(v) for v in e])
    return bytes(out)
STEP_CONTINUOUS = int(__import__("os").environ.get("STEP", "300"))


def word(d, a):
    return struct.unpack_from("<h", d, a)[0]


def load_states():
    """Etats des parties de combat, plus un sur four des parties de test_objet68.py (memoire
    du Falcon : 64 Ko par state), puis ceux de la head d'une stage du TrainSim construits depuis
    WC.EXE (STAGES : opponent, seeds)."""
    states = []
    for k, f in enumerate(STATES):
        if f.exists():
            states += [bytes(d) for d in np.load(f)["dgroup"]][::4 if k else 1]
    exe = (ROOT / "orig/gog/WC.EXE").read_bytes()
    states += states_campaign(exe)
    for opp, g in STAGES + CAMPAIGN:
        r = random.Random(g)
        seeds = [bytes(r.getrandbits(8) for _ in range(n)) for _, n in start_state.SEEDS]
        states.append(start_state.state_falcon(exe, opp if opp in range(4) else None, seeds))
    return states


def states_campaign(exe):
    """Etats du flight des missions de la campagne : le model played la mission depuis l'state du Falcon
    (boundaries du Falcon, entrees scriptees), instantanes a quelques turns (memoire du Falcon)."""
    import falcon_control
    out = []
    for (a, b), g in CAMPAIGN:
        r = random.Random(g + 100)
        seeds = [bytes(r.getrandbits(8) for _ in range(n)) for _, n in start_state.SEEDS]
        m = falcon_control.MemF(start_state.state_falcon(exe, None, seeds), TABLES)
        mission.F_mission(m, a, b)
        for t, (keyboard, peek, ets, evs) in enumerate(script_entrees(random.Random(g), TURNS_CAMPAIGN[-1] + 1)):
            if t in TURNS_CAMPAIGN:
                out.append(bytes(m.d))
            m.loop = [("keyboard", keyboard, None), ("peek", peek[0], peek)] + [
                ("state", e, None) for e in ets] + [("poll", e[0], e) for e in evs]
            if ia.loop_turn(m):
                break
    return out


TURNS_CAMPAIGN = (60, 250, 400, 700, 1000)
STAGES = [(opp, g) for g in (1, 2) for opp in range(4)]
CAMPAIGN = [((1, 0), g) for g in (1, 2)]        # (missions de la campagne : series, number)


# --- forcings (sur l'state petit-boutiste, avec les fonctions du model) -------------------------
BYTES_VAIS = (0xC284, 0xBE4E, 0xBEA8, 0xC854, 0xC9B0, 0xC236, 0xCA4C, 0xC942, 0xC30E, 0xAE75,
               0xC078, 0xD236, 0xD22C, 0xC3A0, 0xC8B8, 0xBD0E, 0xBFD6, 0xCA3C, 0xB84A, 0xC8AE,
               0xC16E, 0xD1A2, 0xC458)
FIELDS_VAIS = ([(a, 12) for a in state68.VECTORS + (0xADC4, 0xCA6A)]
               + [(a, 2) for a in state68.WORDS_OBJ + state68.WORDS_VAIS]
               + [(a, 4) for a in state68.LONGS_OBJ + (0xBE6C,)]
               + [(0xC430, 4), (0xC988, 4), (0xC85E, 8), (0xC1FA, 6), (0xC472, 0x33)]
               + [(a, 1) for a in BYTES_VAIS])


class MemF(ia.Mem):
    """Memoire des forcings : sounds et displays without effet."""

    def sound(self):
        return 0

    def display(self, off):
        return 0


def f_clone(m, src, dst, dx):
    """Vaisseau dst = copy du ship src, decale de dx (entier) en x."""
    for base, t in FIELDS_VAIS:
        m.d[base + t * dst:base + t * dst + t] = m.d[base + t * src:base + t * src + t]
    p = m.vec(ia.pv(dst))
    m.svec(ia.pv(dst), [ia.s32(p[0] + (dx << 8)), p[1], p[2]])


def f_create(m, k, ship_class, shooter, close, dx, target=-1):
    """Objet k de la ship_class, a dx (entier) de l'objet near, a sa speed."""
    ia.F_2cacc(m, k, ship_class, shooter)
    p = m.vec(ia.pv(close))
    m.svec(ia.pv(k), [ia.s32(p[0] + (dx << 8)), p[1], p[2]])
    m.svec(ia.SPEED + 12 * k, m.vec(ia.SPEED + 12 * close))
    m.sb(ia.TARGET + k, target)


def f_pilot(m, i, p):
    """Pilot p (niveau, ou pilote named au-dela de 4 : octet D1A2 = p - 5, comme 0x31763)."""
    m.so(ia.PILOT, i, p)
    m.sb(0xD1A2 + i, p - 5 if p > 4 else -1)


def f_random(m, a, b, c, d):
    """Etats des trois generateurs."""
    m.sw(0x3BD0, a)
    m.sw(0x3BD2, b)
    m.sw(0x87F2, c)
    m.sw(0x87F4, d)
    m.sw(0x7728, a ^ d)
    m.sw(0x772A, b ^ c)


def f_full(m):
    """Plus de place free parmi les objects 10-60 (objects de type 2, inertes)."""
    for k in range(10, 61):
        if m.o(ia.TYPE, k) == 0:
            m.so(ia.TYPE, k, 2)


def free(types, de=10, a=61):
    return next((k for k in range(de, a) if types[k] == 0), None)


def campaign_case(d, s, types, ships, rnd, add):
    """Etats de la campagne : l'ailier (equipe 0, order 4) force inside ses modes 8 (compte 6647,
    rupture 6645, pilote) et 9 (stages), l'order 3 (ship designe, modes, compteur C236), la
    situation (agressivite au threshold : messages radio)."""
    so, sb, sw = ia.Mem.so, ia.Mem.sb, ia.Mem.sw
    enemies = [j for j in ships if word(d, ia.TEAM + 2 * j) != 0]
    for i in ships:
        if i == 0 or word(d, ia.TEAM + 2 * i) != 0:
            continue
        for e in (0, 1, 2):
            add(12, s, [i], [(so, (0xAE4C, i, 4)), (so, (0xCDE2, i, 9)), (sb, (0xBEA8 + i, e))])
        for v in (-3, -1, 0, 1, 2):
            for f in (0, 1):
                add(12, s, [i], [(so, (0xAE4C, i, 4)), (so, (0xCDE2, i, 8)), (sw, (0x6647, v)),
                                     (sw, (0x6645, f)), (so, (ia.PILOT, i, rnd.choice((3, 5, 6, 7, 8, 11))))])
        for mode in (-1, 1, 5, 6, 2):
            for c in (0, 4, 13):
                f = [(so, (0xAE4C, i, 3)), (so, (0xCDE2, i, mode)), (sb, (0xC236 + i, c))]
                if enemies:
                    f.append((so, (0xD3E6, i, word(d, 0xC974 + 2 * rnd.choice(enemies)))))
                add(12, s, [i], f)
        for enl in (14, 15):
            add(13, s, [i], [(sb, (ia.AGGRESSION + i, enl)), (sw, (0x662C, i)),
                                 (sb, (0xD236 + i, -1))])


def list_case(states, rnd, ops):
    """(op, state, forcings, arguments) ; forcings : lst de (function, arguments) du model."""
    lst = []

    def add(op, s, args, forcings=()):
        if op in ops:
            lst.append((op, s, list(forcings), list(args) + [0] * (6 - len(args))))

    def random():
        return (f_random, tuple(rnd.getrandbits(16) for _ in range(4)))
    n0 = len(states) - len(STAGES) - len(CAMPAIGN)
    for s, d in enumerate(states):
        if s >= n0 + len(STAGES):                # (head d'une mission : la mission seulement)
            a, b = CAMPAIGN[s - n0 - len(STAGES)][0]
            if MISSION in ops:
                lst.append((MISSION, s, [], [TURNS + 1, rnd.getrandbits(16), a, b, 0, 0]))
            continue
        if s >= n0:                              # (head d'une stage : l'stage seulement)
            if STAGE in ops:
                lst.append((STAGE, s, [], [TURNS + 1, rnd.getrandbits(16), 0, 0, 0, 0]))
            continue
        types = [word(d, ia.TYPE + 2 * i) for i in range(61)]
        ships = [i for i in range(10) if types[i] >= 12]
        add(1, s, [])
        add(2, s, [])
        add(11, s, [])
        add(11, s, [], [(ia.Mem.sw, (0x660B, rnd.choice([0, 1, 2]))),
                            (ia.Mem.sw, (0xAC, 0))])
        add(18, s, [])
        add(CONTINUOUS, s, [STEP_CONTINUOUS])
        add(CONTINUOUS, s, [STEP_CONTINUOUS], [random()])
        if LOOP in ops:
            lst.append((LOOP, s, [random()], [TURNS, rnd.getrandbits(16), 0, 0, 0, 0]))
        for i in range(61):
            t = types[i]
            if t >= 8:
                add(4, s, [i])
            if t > 3:
                add(5, s, [i])
            if 1 <= i and t in (10, 11, 12, 13):
                add(3, s, [i])
            if 1 <= i < 10 and t == 13:          # big ship : ordres
                for o in (-1, 5, 2):
                    add(3, s, [i], [(ia.Mem.so, (0xAE4C, i, o))])
        if word(d, 0x3077) == 0:
            campaign_case(d, s, types, ships, rnd, add)
        for i in ships:
            if i == 0:
                continue
            add(12, s, [i])
            add(12, s, [i], [(ia.Mem.sb, (0xC9B0 + i, 1))])
            add(13, s, [i])
            add(14, s, [i])
            for man in rnd.sample(range(47), 8) + [-1]:
                f = [(ia.Mem.so, (ia.MANOEUVRE, i, man)), (ia.Mem.sb, (0xBEA8 + i, rnd.choice([0, 0, 1, 2, 3, 5, 8])))]
                if rnd.random() < 0.3:
                    f.append((ia.Mem.so, (0xC34E, i, rnd.randint(0, 12))))
                add(6, s, [i], f)
            for c in (0, rnd.choice(ships)):
                add(7, s, [i, c], [(ia.Mem.so, (0xBB8E, i, rnd.choice([0, -1, 3])))])
            n = d[0xC472 + 0x33 * i]
            for k in range(min(n, 8)):
                add(8, s, [i, k])
            add(15, s, [i, 0, 0x22, -1])
        for tgt in ships:
            for src in [rnd.choice(ships), -1] + [k for k in range(10, 61) if types[k] == 8][:1]:
                v = [rnd.randint(-256, 256) for _ in range(3)]
                add(9, s, [src, tgt, rnd.choice([1, 5, 20, 60, 150, 400])] + v)
            add(10, s, [rnd.choice(ships), tgt])
            if tgt:
                add(16, s, [tgt])
                add(17, s, [tgt])
        for k in range(10, 61):
            if types[k] in (8, 10, 11):
                add(16, s, [k])
                break
        if 1 in ships and 0 in ships:
            variants(s, types, rnd, add, random)
    return lst


def variants(s, types, rnd, add, random):
    """Cas forced pour les branches que les parties du TrainSim ne parcourent step."""
    so, sb, sw, sl = ia.Mem.so, ia.Mem.sb, ia.Mem.sw, ia.Mem.sl
    i = 1
    k = free(types)                     # place free (10-60)
    v = free(types, 2, 10)              # place free parmi les ships
    # pilote : aim en mode 0, pilote named, equipe, hold, agressivite, target absente
    for man in rnd.sample(range(47), 6):
        f = [random(), (so, (ia.MANOEUVRE, i, man)), (sb, (0xBEA8 + i, rnd.randint(0, 12))),
             (so, (0xC34E, i, rnd.randint(0, 12))), (sb, (0xB84A + i, rnd.choice([0, 1]))),
             (f_pilot, (i, rnd.randint(0, 17)))]
        if rnd.random() < 0.3:
            f.append((sb, (ia.TARGET + i, -1)))
        if rnd.random() < 0.3:
            f.append((sb, (ia.AGGRESSION + i, rnd.randint(-5, 40))))
        add(6, s, [i], f)
    for _ in range(3):
        f = [random(), (so, (ia.TEAM, i, rnd.randint(0, 2))),
             (f_pilot, (i, rnd.randint(0, 17))), (sb, (ia.AGGRESSION + i, rnd.randint(-5, 40))),
             (sb, (0xC942 + i, rnd.choice([0, 0, 3]))), (so, (ia.SITUATION, i, rnd.randint(-1, 8))),
             (so, (ia.MANOEUVRE, i, rnd.choice([-1, 2, 14, 29]))), (sb, (0xC9B0 + i, 1)),
             (sb, (0xB84A + i, rnd.choice([0, 1])))]
        if rnd.random() < 0.3:
            f += [(sw, (ia.SETPOINT + 4 * 0, 0)), (sw, (ia.SETPOINT + 2, 0))]
        if rnd.random() < 0.3:
            f += [(sw, (0x662C, i)), (sb, (0xD236 + i, -1))]
        if rnd.random() < 0.3:
            f.append((so, (ia.STATE, 0, 9)))
        add(13, s, [i], f)
        add(12, s, [i], f)
    # escorte et formation : deuxieme et troisieme ships, leader, ordres, modes
    if v is not None:
        for _ in range(3):
            mode = rnd.choice([-1, 8, 8, 4, 6, 1])
            f = [random(), (f_clone, (i, v, rnd.choice([-3000, -600, 150, 2500, 9000]))),
                 (so, (0xC960, v, rnd.choice([i, i, -1]))), (so, (0xAE4C, v, rnd.choice([4, 4, 2, 5]))),
                 (so, (0xCDE2, v, mode)), (so, (0xCDE2, i, rnd.choice([4, 6, 1, -1]))),
                 (sb, (0xC9B0 + v, 1)), (sb, (0xB84A + v, rnd.choice([0, 1]))),
                 (so, (0xC1FA, 3 * v, rnd.randint(-300, 300))), (so, (0xC1FA, 3 * v + 1, rnd.randint(-300, 300))),
                 (so, (0xC1FA, 3 * v + 2, rnd.randint(-300, 300))), (so, (ia.TEAM, v, rnd.choice([0, 1, 2]))),
                 (so, (0xD3E6, v, rnd.randint(-1, 3))), (f_pilot, (v, rnd.choice([2, 4, 15, 16])))]
            add(12, s, [v], f)
            add(1, s, [], f)
        # leurre (type 11) qui aimed i : situation 6, manoeuvre 32
        f = [random(), (f_create, (v, rnd.choice([0x1C, 0x1D, 0x1F]), 0, 0, 800, i)),
             (sb, (0xC9B0 + i, 1)), (so, (ia.MANOEUVRE, i, rnd.choice([32, 32, -1]))),
             (sb, (ia.AGGRESSION + i, rnd.randint(0, 40))), (so, (ia.TEAM, i, rnd.choice([0, 2, 2]))),
             (f_pilot, (i, rnd.choice([1, 3, 7])))]
        add(12, s, [i], f)
        add(6, s, [i], f)
        add(13, s, [i], f)
        # leurres : decision (0x1C a 0x1F), collision
        for cl in (0x1C, 0x1D, 0x1E, 0x1F):
            f = [random(), (f_create, (v, cl, 0, 0, rnd.choice([200, 1500]), rnd.choice([-1, i]))),
                 (so, (0xC364, v, rnd.choice([4, 4, 1]))), (sw, (0xC0B8, 4 * rnd.randint(0, 9)))]
            add(3, s, [v], f)
            add(2, s, [], f + [(so, (0xBB8E, v, rnd.choice([0, 1])))])
            g = [random(), (f_create, (v, cl, 0, i, 10, -1)), (sb, (0xAE75 + v, 0))]
            add(4, s, [v], g)
        # chocs de ships (y compris un ship amiral, type 13)
        for cl in (None, 4):
            f = [random(), (f_clone, (i, v, 0))]
            if cl is not None:
                f.append((ia.F_2cacc, (v, cl, -1)))
            f.append((f_create_near, (v, 0, rnd.choice([30, 120]))))
            add(4, s, [0], f)
            add(4, s, [v], f)
    # tirs, missiles, objects qui touchent
    if k is not None:
        for cl, shooter, target in ((0x18, 1, 0), (0x19, 0, 1), (0x1B, 1, 0), (0x21, 0, 1), (0x21, -1, 1),
                                  (0x22, -1, 0), (0x22, -1, 1)):
            f = [random(), (f_create, (k, cl, shooter, target, 5)), (sb, (0xAE75 + k, 0)),
                 (sw, (0xBC, 1)), (sw, (0xBA, 1)), (sw, (0x6624, rnd.choice([0, 0, 4])))]
            add(4, s, [k], f)
            add(1, s, [], f)
        # duration de vie des objects de chaque type
        for cl, mn in ((0x3C, 0), (0x3C, -1), (0x29, 0), (0x37, 5), (0x1B, 1), (0x18, 1), (0x21, 1),
                       (0x1C, 0), (0x1E, 1), (0x30, 3)):
            o = v if 0x1C <= cl <= 0x20 else k
            if o is None:
                continue
            f = [random(), (f_create, (o, cl, 1, 0, 3000)), (so, (0xBB8E, o, mn)),
                 (sb, (0xAE75 + o, rnd.choice([0, 2]))), (so, (ia.SCREEN_X, o, rnd.choice([-0x7FFF, 10])))]
            if cl == 0x3C:
                f.append((so, (ia.TYPE, o, 4)))
            add(2, s, [], f)
            add(5, s, [o], f)
        # missile near d'un ship (0x43536)
        f = [random(), (f_create, (k, 0x21, 0, 1, rnd.choice([20, 60, 300]))), (so, (0xBB8E, k, -1))]
        add(3, s, [k], f)
    # agonie d'un ship, manoeuvres 0 et 1, ship de ship_class 8 near du player
    for e, man, bb in ((9, 0, 1), (5, 0, 1), (5, 1, 1), (5, 1, 2), (9, 2, 0)):
        f = [random(), (so, (ia.STATE, i, e)), (so, (ia.MANOEUVRE, i, man)), (so, (0xBB8E, i, bb)),
             (so, (0xC364, i, rnd.choice([0, 7]))), (sb, (0xC30E + i, rnd.choice([i, -1]))),
             (so, (ia.TEAM, i, rnd.choice([0, 1, 2]))), (sw, (0x662C, rnd.choice([-1, 0]))),
             (sb, (0xCA3C + i, 0))]
        add(2, s, [], f)
    f = [random(), (so, (ia.CLASS, i, 8)), (sw, (0xB8, 1)), (sb, (0xC9C, 1)), (so, (0xBB8E, i, 5))]
    add(2, s, [], f)
    # degats : boucliers et blindage vides, pilote named, energie, player (systemes du cockpit)
    for tgt in (i, 0, i, 0, 0, 0):
        f = [random(), (sw, (0xBA, 1)), (sw, (0xC430 + 4 * tgt, 0)), (sw, (0xC432 + 4 * tgt, 0)),
             (f_pilot, (tgt, rnd.choice([0, 2, 4, 8, 15, 17]))),
             (sw, (0x662C, rnd.choice([-1, i]))), (sb, (0xC270 + 1, rnd.choice([0, 0x21]))),
             (sb, (0xD22C + tgt, rnd.randint(0, 6))), (sb, (0xC8B8 + tgt, rnd.randint(1, 4)))]
        for c in range(4):
            f.append((sw, (0xC85E + 8 * tgt + 2 * c, rnd.choice([0, 0, 5]))))
        if rnd.random() < 0.3:
            f.append((sl, (0xBE6C + 4 * tgt, rnd.choice([0, 300]))))
        if rnd.random() < 0.2:
            f.append((f_full, ()))
        for src in (1 - (tgt != 0), -1, k if k is not None else -1):
            g = list(f)
            if src == k and k is not None:
                g.append((f_create, (k, rnd.choice([0x18, 0x22, 0x21]), 1, tgt, 50)))
            vv = [rnd.randint(-256, 256) for _ in range(3)]
            add(9, s, [src, tgt, rnd.choice([30, 90, 200, 600, 2000])] + vv, g)
    # destruction, victoire, explosion without place free
    f = [random(), (sw, (0x65A, 1)), (sw, (0x3077, 0)), (so, (ia.TEAM, i, 1)),
         (f_far, (i, 20000))]
    add(10, s, [0, i], f)
    for _ in range(2):
        f = [random(), (sw, (0xBA, rnd.choice([0, 1]))), (sw, (0x65A, 1)), (sw, (0x3077, 0)),
             (f_pilot, (i, rnd.choice([2, 13, 8, 14, 15]))), (sb, (0xC270 + rnd.randint(0, 2), 0x21)),
             (so, (ia.TEAM, i, rnd.choice([0, 1, 2]))), (sw, (0x662C, rnd.choice([-1, i]))),
             (sw, (0x6626, rnd.choice([-1, i]))), (so, (ia.CLASS, i, rnd.randint(9, 21)))]
        add(10, s, [0, i], f)
        add(10, s, [i, 0], f)
        add(16, s, [i], f + [(f_full, ())])
        add(17, s, [i], f + [(f_full, ())])
    # le player : pannes (D24D), boucliers ; fumee d'un ship endommage
    f = [random(), (sb, (0xD24D, rnd.randint(1, 3))), (sw, (0xC0B8, rnd.randint(0, 50))),
         (sw, (0xC430, rnd.randint(0, 200))), (so, (0xBE3A, 0, 50)), (so, (0xBE3A, i, 50)),
         (so, (0xC17A, i, 20)), (sw, (0xC752, 0)), (so, (ia.SCREEN_X, i, 5))]
    add(1, s, [], f)
    add(5, s, [i], f)
    add(5, s, [i], f + [(sw, (0xC752, 1))])
    # menace connue (y compris celle du player), reaction en cours
    f = [random(), (so, (ia.THREAT, i, 0)), (so, (ia.DELAY_THREAT, i, rnd.choice([3, 40]))),
         (sb, (0xC854 + i, 0)), (so, (ia.FLAG_BITS, i, 1)), (so, (0xBE26, i, rnd.choice([1, 3])))]
    add(14, s, [i], f)
    add(14, s, [i], [random(), (so, (ia.THREAT, i, -1)), (so, (ia.THREAT, 0, i)),
                         (so, (ia.DELAY_THREAT, 0, rnd.choice([3, 40])))])
    # toutes les manoeuvres, a des stages au random
    for man in range(47):
        f = [random(), (so, (ia.MANOEUVRE, i, man)), (sb, (0xBEA8 + i, rnd.randint(0, 13))),
             (so, (0xC34E, i, rnd.randint(0, 25))), (sb, (0xB84A + i, rnd.choice([0, 1]))),
             (so, (ia.STATE, i, rnd.choice([-1, -1, 1, 5])))]
        if man in (39, 40, 2, 25, 42) and rnd.random() < 0.5:
            f.append((sb, (ia.TARGET + i, -1)))
        add(6, s, [i], f)
    # situations d'un pilote without table (equipe 0 ou 2, step de pilote named)
    for _ in range(4):
        f = [random(), (f_pilot, (i, rnd.randint(0, 4))), (so, (ia.TEAM, i, rnd.choice([0, 2]))),
             (sb, (ia.AGGRESSION + i, rnd.randint(-5, 40))),
             (so, (ia.SITUATION, i, rnd.randint(-1, 8))), (sb, (0xC942 + i, rnd.choice([0, 2]))),
             (so, (ia.MANOEUVRE, i, rnd.choice([-1, 5])))]
        for c in range(4):
            f.append((sw, (0xC85E + 8 * i + 2 * c, rnd.choice([0, 3, 50]))))
        add(13, s, [i], f)
    # un enemy derriere i, qui le aimed (poursuite : 0x45500)
    if v is not None:
        f = [random(), (f_clone, (i, v, 0)), (f_behind, (v, i, rnd.choice([800, 3000]))),
             (sb, (ia.TARGET + v, i)), (so, (ia.TEAM, v, 1)), (so, (ia.TEAM, i, 2)),
             (sb, (0xC9B0 + i, 1)), (so, (0xAE4C, i, 4)), (so, (0xC960, i, v)),
             (so, (0xCDE2, v, 1)), (so, (0xCDE2, i, rnd.choice([4, 6])))]
        add(12, s, [i], f)
        # leader perdu : deux escortes du meme leader
        w = free(types, v + 1, 10)
        if w is not None:
            f = [random(), (f_clone, (i, v, 1500)), (f_clone, (i, w, -1500)),
                 (so, (ia.MANOEUVRE, i, 9)), (so, (0xC960, v, i)), (so, (0xC960, w, i)),
                 (so, (0xAE4C, v, 4)), (so, (0xC960, i, rnd.choice([-1, w]))), (sb, (0xC9B0 + v, 1))]
            add(12, s, [v], f)
        # ship amiral (type 13) : agonie, explosion
        f = [random(), (f_clone, (i, v, 4000)), (ia.F_2cacc, (v, 4, -1)), (so, (ia.STATE, v, 9)),
             (so, (0xBB8E, v, 5))]
        add(2, s, [], f)
        add(16, s, [v], f)
        # target amirale (type 13) sur le cote : situation 0
        f = [random(), (f_clone, (i, v, 0)), (ia.F_2cacc, (v, 4, -1)), (f_side, (v, i, 3000)),
             (sb, (ia.TARGET + i, v)), (so, (ia.TEAM, i, 2)), (so, (ia.TEAM, v, 0)),
             (f_pilot, (i, rnd.randint(0, 4))), (sl, (ia.SETPOINT + 4 * v, 0x5000)),
             (sb, (0xC942 + i, 0))]
        add(13, s, [i], f)
        # ami du player (equipe 1) without target, un enemy en flight (0x43e60, 0x45cb9)
        for _ in range(2):
            f = [random(), (f_clone, (i, v, rnd.choice([3000, 12000]))), (so, (ia.TEAM, v, 2)),
                 (so, (ia.TEAM, i, 1)), (so, (ia.TEAM, 0, 1)), (sb, (ia.TARGET + i, -1)),
                 (sb, (ia.TARGET + v, rnd.choice([0, -1]))), (f_far, (i, rnd.choice([2000, 9000])))]
            add(13, s, [i], f)
        # messages radio d'une victoire de l'ailier (0x2d2b8)
        for a in (i, v):
            f = [random(), (f_clone, (i, v, 2000)), (sw, (0x662C, a)), (sb, (0xC30E + i, v)),
                 (sb, (0xC30E + v, rnd.choice([i, v, -1]))), (so, (ia.TEAM, 0, 1)),
                 (so, (ia.TEAM, v, rnd.choice([1, 2]))), (so, (ia.STATE, i, rnd.choice([-1, 9]))),
                 (sw, (0x3077, 0)), (sw, (0xAC, 0)), (f_pilot, (a, rnd.choice([2, 15])))]
            add(20, s, [i, 0], f)
            add(20, s, [v, a], f)
        # ami (equipe 1) en flight : music de la victoire (0x7fff)
        f = [random(), (f_clone, (i, v, 3000)), (so, (ia.TEAM, v, 1)), (sw, (0x65A, 1)),
             (sw, (0x3077, 0)), (so, (ia.TEAM, i, 1)), (f_pilot, (i, rnd.choice([3, 7])))]
        add(10, s, [rnd.choice([0, v]), i], f)
        # shot de l'ailier (662C) sur un ship de l'equipe 1
        if k is not None:
            f = [random(), (sw, (0x662C, i)), (f_create, (k, 0x18, i, 0, 20)), (so, (ia.TEAM, 0, 1)),
                 (sw, (0xBA, 1)), (sw, (0xC430, 0)), (sw, (0xC432, 0))]
            for c in range(4):
                f.append((sw, (0xC85E + 2 * c, 0)))
            add(9, s, [k, 0, 2000, 0, 0, 256], f)
    # leurre tire par i (0x471a4), missile qui touche (deja weapon ou non)
    if v is not None:
        f = [random(), (f_create, (v, 0x1C, i, i, 3000)), (so, (ia.MANOEUVRE, i, 28)),
             (sb, (0xBEA8 + i, 0))]
        add(6, s, [i], f)
    if k is not None:
        f = [random(), (f_create, (k, 0x21, 0, 1, 5)), (sb, (0xAE75 + k, rnd.choice([0, 2]))),
             (sw, (0x6624, rnd.choice([0, 4]))), (sb, (0xC30E + k, rnd.choice([0, 1])))]
        add(4, s, [k], f)
        f = [random(), (f_create, (k, 0x21, 0, 1, 20)), (so, (0xBB8E, k, 5))]
        add(3, s, [k], f)
    # weapon 0x1B (shot pousse, 0x2e9a6), shot du player without place free
    f = [random(), (sw, (0xC473 + 0x33 * i, 0x1B)), (so, (0xBB8E, i, 0)), (sb, (0xC477 + 0x33 * i, 0))]
    add(7, s, [i, 0], f)
    add(8, s, [i, 0], f)
    add(8, s, [0, 0], [random(), (f_full, ()), (f_shards, ())])
    # sante faible (agressivite), situation 6 et agressivite >= 30
    f = [random(), (sb, (ia.AGGRESSION + i, rnd.randint(25, 40))), (sb, (0xD22C + i, 5))]
    for c in range(4):
        f.append((sw, (0xC85E + 8 * i + 2 * c, 0)))
    add(13, s, [i], f)
    # fiches d'objects, agressivite des objects 12 et plus
    for _ in range(2):
        if k is not None:
            add(19, s, [k, rnd.choice([0x18, 0x19, 0x1A, 0x1B, 0x21]) if rnd.random() < 0.3
                            else rnd.randint(0x22, 0x39), rnd.randint(-1, 9)], [random()])
            add(19, s, [k, 0x3B, -1], [random()])
        if v is not None:
            add(19, s, [v, rnd.choice(list(range(0x16)) + list(range(0x1C, 0x21))),
                            rnd.randint(-1, 9)], [random()])
    # vague : fiches de pilote
    f = [random(), (sw, (0x660B, rnd.choice([0, 1]))), (sw, (0xAC, 0)), (sw, (0x3077, rnd.choice([0, 1])))]
    if rnd.random() < 0.5:
        f.append((sw, (0x9560, rnd.randint(0, 7))))
    for x in range(5, 13):
        f.append((sw, (0xC256 + 2 * x, rnd.choice([0, 0, 1]))))
    formation = rnd.choice([-1, -1, 0, 1])         # (meme formation pour toute la vague)
    for p in range(8):
        fp = 0x6E80 + 0x2A * p
        if rnd.random() < 0.1:
            f.append((sw, (fp, 0x16)))
        f += [(sw, (fp + 6, rnd.choice([2, 4, 8, 5, 7]))), (sw, (fp + 0x20, rnd.randint(0, 17))),
              (sb, (fp + 0x26, 0)), (sb, (fp + 0x28, formation)),
              (sb, (fp + 0x27, rnd.choice([-1, -1, 0]))), (sb, (fp + 0x1B, rnd.randint(0, 5)))]
    add(11, s, [], f)


def f_behind(m, v, i, d):
    """v derriere i, a d, sound nez sur lui (memes axes)."""
    for a in (ia.RIGHT, ia.TOP, ia.FRONT):
        m.svec(a + 12 * v, m.vec(a + 12 * i))
    p, av = m.vec(ia.pv(i)), m.vec(ia.FRONT + 12 * i)
    m.svec(ia.pv(v), [ia.s32(x - ia.fmul(c, d << 8)) for x, c in zip(p, av)])


def f_side(m, v, i, d):
    """v a d de i, sur sa droite."""
    p, dr = m.vec(ia.pv(i)), m.vec(ia.RIGHT + 12 * i)
    m.svec(ia.pv(v), [ia.s32(x + ia.fmul(c, d << 8)) for x, c in zip(p, dr)])


def f_far(m, i, d):
    """i a d du player, en x."""
    p = m.vec(ia.pv(0))
    m.svec(ia.pv(i), [ia.s32(p[0] + (d << 8)), p[1], p[2]])


def f_shards(m):
    """Eclats (type 4) parmi les objects 0x22-0x29 : remplaces par les tirs du player."""
    for k in range(0x22, 0x2A):
        if m.o(ia.TYPE, k) == 2:
            m.so(ia.TYPE, k, 4)


def f_create_near(m, v, j, d):
    """Le ship v contre j (a d du contact)."""
    p = m.vec(ia.pv(j))
    r = m.o(ia.RADIUS, j) + m.o(ia.RADIUS, v) - d
    m.svec(ia.pv(v), [ia.s32(p[0] + (r << 8)), p[1], p[2]])
    m.sb(0xC078 + v, -1)
    m.sb(0xC078 + j, -1)


def apply(d, forcings):
    m = MemF(d, TABLES)
    for f, a in forcings:
        f(m, *a)
    return bytes(m.d)


class TropLong(Exception):
    pass


def playable(states, c):
    """Le model played-t-il le case jusqu'au bout (2 s au plus, step d'erreur other qu'une branche
    non modelisee) ? Sinon le case est ecarte (state force impossible : loop without over du
    placement d'une vague, vector de la camera nul...)."""
    import signal

    def alarm(*_):
        raise TropLong()
    op, s, forcings, args = c
    if op in PARTS:                    # (part entiere : comparee step a step)
        return True
    signal.signal(signal.SIGALRM, alarm)
    signal.setitimer(signal.ITIMER_REAL, 2)
    try:
        d = apply(states[s], forcings) if forcings else states[s]
        OPS[op][1](MemT(d), args)
    except ia.NonModelise:
        pass
    except Exception:
        return False
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
    return True


LOTS = ROOT / "build/data/iat_lots"     # lots : states et case (memoire du Falcon)
SIZE_BATCH = 6 << 20


def case(seed, ops):
    """Cas -> lots build/data/iat_lots/LOTn.BIN (au plus 6 Mo : states en order 68000, puis case ;
    format de src/iat.s) ; le number de lots est written inside LOTS.TXT."""
    states = load_states()
    rnd = random.Random(seed)
    lst = list_case(states, rnd, ops)
    n0 = len(lst)
    lst = [c for c in lst if playable(states, c)]
    if len(lst) != n0:
        print(f"{n0 - len(lst)} case ecartes (le model ne les played step)")
    images = {}
    lots, batch, size = [], None, 0
    for op, s, forcings, args in lst:
        if s not in images:
            images[s] = state68.convert(states[s])
        corr = b""
        if forcings:
            im = state68.convert(apply(states[s], forcings))
            diff = [a for a in range(0x10000) if im[a] != images[s][a]]
            corr = b"".join(struct.pack(">HBB", a, im[a], 0) for a in diff)
        if batch is None or (s not in batch[0] and size + 0x10000 + len(corr) > SIZE_BATCH):
            batch, size = ([], []), 6
            lots.append(batch)
        if s not in batch[0]:
            batch[0].append(s)
            size += 0x10000
        script = encode_script(script_entrees(random.Random(args[1]), args[0])) if op in SCRIPTED \
            else b""
        batch[1].append(struct.pack(">HH6iH", op, batch[0].index(s), *[ia.s32(x) for x in args],
                                  len(corr) // 4) + corr + struct.pack(">I", len(script)) + script)
        size += 34 + len(corr) + len(script)
    LOTS.mkdir(parents=True, exist_ok=True)
    for f in LOTS.glob("*"):
        f.unlink()
    for n, (ets, cs) in enumerate(lots):
        data = bytearray(struct.pack(">H", len(ets)))
        for s in ets:
            data += images[s]
        data += struct.pack(">I", len(cs)) + b"".join(cs)
        (LOTS / f"LOT{n}.BIN").write_bytes(data)
        (LOTS / f"STATES{n}.TXT").write_text(" ".join(map(str, ets)))
    (LOTS / "LOTS.TXT").write_text(str(len(lots)))
    print(f"{len(states)} states, {len(lst)} case, {len(lots)} lots -> {LOTS.relative_to(ROOT)}")
    return lst


def read_output(fname):
    """Enregistrements de IAT.BIN : (code, value, displays, sounds, words longs changes) ; un
    par case, plus un par step pour le step en continuous (op 21)."""
    s = fname.read_bytes() if fname.exists() else b""
    p, res = 0, []
    while True:
        if p + 8 > len(s):
            break
        code, val, naff = struct.unpack_from(">hiH", s, p)
        p += 8
        disps = list(struct.unpack_from(">%dI" % naff, s, p))
        p += 4 * naff
        nson, ndiff = struct.unpack_from(">HI", s, p)
        p += 6
        diffs = [struct.unpack_from(">HI", s, p + 6 * k) for k in range(ndiff)]
        p += 6 * ndiff
        res.append((code, val, disps, nson, diffs))
    return res


def map_sizes():
    t = {}
    for a, n, size in state68.navmap():
        for k in range(n):
            t[(a + size * k) & 0xFFFF] = size
    return t


# Mots read a l'interieur d'un word long de la navmap, traites a part par le 68030 : word bas du word
# long +0xC des classes (timer des projectiles : lu en +0xE) ; equipe de l'objet -1 (BE92 : word
# haut de l'energie du ship 9, lu en BE90).
ALIAS = {(state68.CLASSES + state68.TCLASSE * k + 0xC, 2) for k in range(state68.NCLASSES)} | {
    (0xBE92, 2)} | {
    # (0x2c9c0, lst de 10 armes pleine : octet b + 0x37, inside le word de departure de la premiere
    # weapon du ship following, written en b + 0x36 par le 68030)
    (0xC472 + 0x33 * i + 0x37, 1) for i in range(9)} | {
    # equipe des objects 10-14 (raw des stages BEA8-BEB1, read a part : combat.i, equipe)
    (0xBE94 + 2 * i, 2) for i in range(10, 15)} | {
    # state des objects 10-60 (inside les places en formation, CA6A) : lu before le type, without effet
    # sur le resultat (0x2d349 : objects de type < 11 ; 0x2e7c5 : type < 12)
    (0xCA56 + 2 * i, 2) for i in range(10, 61)} | {
    # pointeur d'images 769 (word long written par 0x3f068, lu en deux words par 0x2244c)
    (0x769, 4)} | {
    # pointeur +0x18 des classes (script : un word ; images des capitaux : word long, deux words)
    (state68.CLASSES + state68.TCLASSE * k + 0x18, 4) for k in range(state68.NCLASSES)}


NAMES_FIELDS = None


def name_address(a):
    """Nom lisible d'une address (tableau de l'objet le plus near en dessous)."""
    global NAMES_FIELDS
    if NAMES_FIELDS is None:
        NAMES_FIELDS = sorted((v, k) for k, v in vars(ia).items()
                             if k.isupper() and isinstance(v, int) and 0x100 <= v < 0x10000)
    best = None
    for v, k in NAMES_FIELDS:
        if v <= a:
            best = (v, k)
    return f"{a:04x}" + (f" ({best[1]}+{a - best[0]:x})" if best and a - best[0] < 0x300 else "")


def record_map(m, sizes, absent, conflicts, op):
    """Mots et words longs read ou written par le model absents de la navmap ; raw inside un word."""
    for a, ts in m.access.items():
        for t in ts:
            if t in (2, 4) and sizes.get(a) != t and (a, t) not in ALIAS:
                absent.setdefault((a, t), op)
            if t == 1 and (a, 1) not in ALIAS:
                for b in (a - 1, a - 2, a - 3):
                    if sizes.get(b, 0) > a - b:
                        conflicts.setdefault(a, op)


STOPS = {}                              # step en continuous : branches non modelisees rencontrees


def skip(output, r, n):
    """Saute les enregistrements restants d'une part (au plus n : jusqu'a celui d'une branche
    non modelisee, qui la termine)."""
    while n > 0 and r < len(output):
        r += 1
        n -= 1
        if output[r - 1][0]:
            break
    return r


def continuous(m, image, output, r, npas, stats, examples, ident, op=CONTINUOUS):
    """Pas en continuous : le model played npas step complets a la rest ; chaque step est compare a
    l'enregistrement du 68030 (state : celui du step precedent + ses changements). Une branche non
    modelisee arrete la part (des deux cotes). Rend l'indice de l'enregistrement following."""
    st = stats.setdefault(op, [0, 0, 0, 0])
    script = script_entrees(random.Random(ident[1][1]), npas) if op in SCRIPTED else None
    st[0] += 1
    final = bytearray(image)
    wrong = []
    for k in range(npas + 1):
        if r >= len(output):
            wrong.append(("output incomplete", k))
            break
        code, val, disps, nson, diffs = output[r]
        r += 1
        for a, v in diffs:
            struct.pack_into(">I", final, a, v)
        if k == npas:                     # (enregistrement de over du case)
            if code or diffs:
                wrong.append(("over", code, len(diffs)))
            break
        m.log, m.nsons = [], 0
        nm = None
        try:
            if op == STAGE and k == 0:
                mission.F_stage_trainsim(m)
            elif op == MISSION and k == 0:
                mission.F_mission(m, ident[1][2], ident[1][3])
            elif op in SCRIPTED:
                m.turn(script[k - (op in (STAGE, MISSION))])
                if ia.loop_turn(m) != val and not wrong:
                    wrong.append(("value", k, val))
            else:
                ia.F_5515(m)
        except ia.NonModelise as e:
            nm = str(e)
        except Exception as e:
            wrong.append(("model", k, repr(e)))
            r = skip(output, r, npas - k)
            break
        if nm is not None or code:
            if (nm is None) != (code == 0):
                wrong.append(("non modelise", k, code, nm))
            st[3] += 1
            STOPS[f"{nm} (step {k})"] = STOPS.get(f"{nm} (step {k})", 0) + 1
            if not code:
                r = skip(output, r, npas - k)
            break
        st[2] += 1
        att = state68.convert(bytes(m.d))
        if bytes(final) != att:
            gaps = [a for a in range(0x10000) if final[a] != att[a]]
            wrong.append(("state", k, len(gaps), [(name_address(a), final[a], att[a])
                                                  for a in gaps[:6]]))
        if disps != m.log:
            wrong.append(("displays", k, [hex(x) for x in disps], [hex(x) for x in m.log]))
        if nson != m.nsons:
            wrong.append(("sounds", k, nson, m.nsons))
        if wrong:
            r = skip(output, r, npas - k)
            break
    if wrong:
        st[1] += 1
        if len(examples) < 12:
            examples.append((OPS[op][0],) + ident + (wrong[:3],))
    return r


def compare():
    states = load_states()
    sizes = map_sizes()
    absent, conflicts = {}, {}
    stats, examples = {}, []
    incomplete = False
    for batch in range(int((LOTS / "LOTS.TXT").read_text())):
        data = (LOTS / f"LOT{batch}.BIN").read_bytes()
        ets = [int(x) for x in (LOTS / f"STATES{batch}.TXT").read_text().split()]
        k = 2 + 0x10000 * len(ets)
        n = struct.unpack_from(">I", data, k)[0]
        k += 4
        output = read_output(LOTS / f"OUTPUT{batch}.BIN")
        r = 0                            # enregistrement following
        for c in range(n):
            if r >= len(output):
                print(f"batch {batch} : output incomplete (case {c} sur {n})")
                incomplete = True
                break
            op, sl, *args, npat = struct.unpack_from(">HH6iH", data, k)
            k += 30
            corr = [struct.unpack_from(">HB", data, k + 4 * j) for j in range(npat)]
            k += 4 * npat
            k += 4 + struct.unpack_from(">I", data, k)[0]       # (script des entrees)
            s = ets[sl]
            origin = bytearray(data[2 + 0x10000 * sl:2 + 0x10000 * (sl + 1)])
            for a, v in corr:
                origin[a] = v
            # model : state force (les forcings sont rejoues depuis l'image, reconvertie en
            # petit-boutiste)
            m = MemT(state68.invert(bytes(origin)) if corr else states[s], c)
            if op in PARTS:
                r = continuous(m, origin, output, r, args[0], stats, examples, (s, args, corr[:4]), op)
                record_map(m, sizes, absent, conflicts, op)
                continue
            code, val, disps, nson, diffs = output[r]
            r += 1
            nm = None
            try:
                rv = OPS[op][1](m, args)
            except ia.NonModelise as e:
                nm = str(e)
                rv = None
            record_map(m, sizes, absent, conflicts, op)
            st = stats.setdefault(op, [0, 0, 0])
            st[0] += 1
            wrong = []
            if nm is not None or code:
                st[2] += 1
                if (nm is None) != (code == 0):
                    wrong.append(("non modelise", code, nm))
            else:
                final = bytearray(origin)
                for a, v in diffs:
                    struct.pack_into(">I", final, a, v)
                att = state68.convert(bytes(m.d))
                if bytes(final) != att:
                    gaps = [a for a in range(0x10000) if final[a] != att[a]]
                    wrong.append(("state", len(gaps), [(name_address(a), final[a], att[a]) for a in gaps[:6]]))
                if rv is not None and ia.m16(rv) != ia.m16(val):
                    wrong.append(("value", val, rv))
                if disps != m.log:
                    wrong.append(("displays", [hex(x) for x in disps], [hex(x) for x in m.log]))
                if nson != m.nsons:
                    wrong.append(("sounds", nson, m.nsons))
            if wrong:
                st[1] += 1
                if len(examples) < 12:
                    examples.append((OPS[op][0], s, args, corr[:4], wrong))
    for op, (nb, f, nm, *over) in sorted(stats.items()):
        if op in PARTS:
            print(f"  {op:2d} {OPS[op][0]:24s} {nb:6d} parties, {nm} step compares, {f} gap(s)"
                  + f" ({over[0]} arretees par une branche non modelisee"
                  + "".join(f" ; {n} : {x}" for x, n in sorted(STOPS.items())) + ")")
            continue
        print(f"  {op:2d} {OPS[op][0]:24s} {nb:6d} case, {f} gap(s)"
              + (f" ({nm} non modelises)" if nm else ""))
    for x in examples:
        print("  ex.", x)
    if absent:
        print(f"  navmap : {len(absent)} champs absents ou de size differente :")
        for (a, t), op in sorted(absent.items())[:None if os.environ.get("TOUT") else 40]:
            print(f"    {name_address(a)} size {t} (navmap : {sizes.get(a)}) op {op}")
    if conflicts:
        print(f"  navmap : {len(conflicts)} raw read inside un word de la navmap :")
        for a, op in sorted(conflicts.items())[:20]:
            print(f"    {name_address(a)} op {op}")
    return 1 if examples or incomplete else 0


if __name__ == "__main__":
    c = sys.argv[1]
    if c == "case":
        seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
        ops = set(int(x) for x in sys.argv[3].split(",")) if len(sys.argv) > 3 else set(OPS)
        case(seed, ops)
    else:
        sys.exit(compare())
