#!/usr/bin/env python3
# Checks the model of the motion (flight.py) against the original code, in the bench (bench.py) led
# to the combat of the TrainSim : 1) primitives (fmul, fdiv, sine, cosine, length, cross
# product, normalisation, rotations, re-orthonormalisation) called on arguments drawn at
# random ; 2) real steps : at the entry and at the return of 0x2b155 (rotations) and 0x2b1e0 (speed,
# position), for each object, during N steps of the combat. 0 gap expected.
# Usage : test_flight.py [N_RANDOM [STEP [SEED]]]
import random
import struct
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import bench
import flight
from unicorn import UC_HOOK_CODE
from unicorn.x86_const import UC_X86_REG_EFLAGS

EXE = (bench.ROOT / "orig/gog/WC.EXE").read_bytes()
M32 = 0xFFFFFFFF
OVL_110B = 0x26AD0              # code of the overlay 110B in WC.EXE (vectors, rotations)
OVL_112A = 0x29800              # 112A (loop of the objects)
TABLES = flight.Tables.from_exe(EXE)      # the model only reads WC.EXE
RETURN = bench.SEG_BIOS * 16 + 0x400   # return address of the calls (outside the services of the BIOS)
REGS = ['ax', 'bx', 'cx', 'dx', 'si', 'di', 'bp', 'sp', 'cs', 'ds', 'es', 'ss', 'ip', 'fl']


def loaded(b, ovl, n=64):
    """Linear address where the overlay is loaded (approximate comparison of its first bytes)."""
    mem = np.frombuffer(bytes(b.mu.mem_read(0, 0xA0000)), np.uint8)
    w = np.frombuffer(EXE[ovl:ovl + n], np.uint8)
    win = np.lib.stride_tricks.sliding_window_view(mem, n)
    equal = (win == w).sum(axis=1)
    k = int(equal.argmax())
    assert equal[k] >= n - 8 and (equal >= n - 8).sum() == 1, "overlay not found"
    return k


class Calls:
    def __init__(self, b):
        self.b = b
        self.ds = b.base + bench.DGROUP
        self.o110 = loaded(b, OVL_110B)

    def lin(self, off):
        if off < 0x20BC0:
            return self.b.base * 16 + off - 0x1200
        return self.o110 + off - OVL_110B

    def call(self, off, words, before=None):
        """Far call (C convention) of the function off of WC.EXE ; words : arguments (16 bits) ;
        before(dgroup) : prior writes. Returns (dx:ax, DGROUP after). DGROUP and registers
        given back as they are afterwards."""
        b = self.b
        saved = {r: b.r(r) for r in REGS}
        dg = b.dgroup()
        if before:
            before()
        sp = (saved['sp'] - 0x400) & 0xFFFF
        stack = struct.pack("<HH", RETURN & 0xF, RETURN >> 4) + struct.pack(f"<{len(words)}H", *[m & 0xFFFF for m in words])
        sp -= len(stack)
        b.mu.mem_write(saved['ss'] * 16 + sp, stack)
        a = self.lin(off)
        b.w('sp', sp)
        b.w('ds', self.ds)
        b.w('es', self.ds)
        b.w('cs', (a - 0x8000) >> 4)        # (IP at 0x8000 : near calls on both sides)
        b.w('ip', a - ((a - 0x8000) >> 4) * 16)
        b.mu.emu_start(a, RETURN, count=2_000_000)
        assert b.r('cs') * 16 + b.r('ip') == RETURN, "no return"
        res = (b.r('dx') << 16) | b.r('ax')
        after = b.dgroup()
        b.mu.mem_write(self.ds * 16, dg)
        for r in REGS:
            if r == 'fl':
                b.mu.reg_write(UC_X86_REG_EFLAGS, saved[r])
            else:
                b.w(r, saved[r])
        return res, after

    def write_vec(self, a, v):
        self.b.mu.mem_write(self.ds * 16 + a, struct.pack("<3i", *v))


def vec(d, a):
    return list(struct.unpack_from("<3i", d, a))


def mots32(x):
    return [x & 0xFFFF, (x >> 16) & 0xFFFF]


def primitives(b, t, n, rnd):
    ap = Calls(b)
    gaps = {}
    s32 = flight.s32
    A, B, C = 0xF000, 0xF00C, 0xF018           # work vectors in the DGROUP (given back afterwards)

    def note(name, ok, what):
        e = gaps.setdefault(name, [0, 0, None])
        e[0] += 1
        if not ok:
            e[1] += 1
            e[2] = e[2] or what

    def number():
        return rnd.choice([rnd.randint(-300, 300), rnd.randint(-70000, 70000),
                           rnd.randint(-2**24, 2**24), rnd.randint(-2**31, 2**31 - 1)])

    def vector():
        scale = rnd.choice([300, 70000, 2**20, 2**24])
        return [rnd.randint(-scale, scale) for _ in range(3)]

    def axis():
        v = [rnd.randint(-256, 256) for _ in range(3)]
        return v
    for _ in range(n):
        x, y = number(), number()
        r, _ = ap.call(0x8A7A, mots32(x) + mots32(y))
        note("fmul", s32(r) == flight.fmul(x, y), (x, y, s32(r), flight.fmul(x, y)))
        if y:
            r, _ = ap.call(0x89EC, mots32(x) + mots32(y))
            note("fdiv", s32(r) == flight.fdiv(x, y), (x, y, s32(r), flight.fdiv(x, y)))
        e, nh = rnd.randint(1, M32), rnd.choice([rnd.randint(0, 20), rnd.randint(0, 0xFFFF)])
        r, d = ap.call(0x86B6, [nh], lambda: ap.b.mu.mem_write(ap.ds * 16 + 0x3BD0,
                                                             struct.pack("<HH", e >> 16, e & 0xFFFF)))
        hi, lo = struct.unpack_from("<HH", d, 0x3BD0)
        note("random", (r & 0xFFFF, (hi << 16) | lo) == flight.random(e, nh), (e, nh, r & 0xFFFF, flight.random(e, nh)))
        g = rnd.randint(-359, 359)
        r, _ = ap.call(0x8AE9, [g])
        note("sinus", s32(r) == t.sin(g), (g, s32(r), t.sin(g)))
        r, _ = ap.call(0x8B45, [g])
        note("cosine", s32(r) == t.cos(g), (g, s32(r), t.cos(g)))
        v = vector()
        r, _ = ap.call(0x8E41, [A], lambda: ap.write_vec(A, v))
        note("length", r == t.length(v), (v, r, t.length(v)))
        u, w = vector(), vector()
        _, d = ap.call(0x2748E, [A, B, C], lambda: (ap.write_vec(A, u), ap.write_vec(B, w)))
        note("cross", vec(d, C) == flight.cross(u, w), (u, w, vec(d, C), flight.cross(u, w)))
        r, d = ap.call(0x2754F, [A], lambda: ap.write_vec(A, v))
        note("normalise", vec(d, A) == flight.normalise(t, v), (v, vec(d, A), flight.normalise(t, v)))
        u, w = axis(), axis()
        for off, yaw, name in ((0x27641, False, "pitch"), (0x277CC, True, "yaw")):
            _, d = ap.call(off, [g, A, B], lambda: (ap.write_vec(A, u), ap.write_vec(B, w)))
            m = flight.rotate(t, g, u, w, yaw)
            note(name, (vec(d, A), vec(d, B)) == m, (g, u, w, vec(d, A), vec(d, B), m))
        # re-orthonormalisation of the axes of object 60 (given back afterwards)
        dr, h, av = axis(), axis(), axis()
        _, d = ap.call(0x27C33, [60], lambda: (ap.write_vec(0xAEB6 + 720, dr),
                                               ap.write_vec(0xB1B6 + 720, h),
                                               ap.write_vec(0xB4B6 + 720, av)))
        m = flight.reorthonormalise(t, dr, h, av)
        got = (vec(d, 0xAEB6 + 720), vec(d, 0xB1B6 + 720), vec(d, 0xB4B6 + 720))
        note("reorthonormalise", tuple(got) == tuple(m), (dr, h, av, got, m))
        # wrappers (rotation then re-orthonormalisation) : pitch, yaw, roll of object 60
        for off, name in ((0x27D1F, "pitch"), (0x27D50, "yaw"), (0x27D81, "roll")):
            o = {"right": dr, "top": h, "front": av, "pitch": 0, "yaw": 0, "roll": 0}
            o[name] = g
            _, d = ap.call(off, [g, 60], lambda: (ap.write_vec(0xAEB6 + 720, dr),
                                                  ap.write_vec(0xB1B6 + 720, h),
                                                  ap.write_vec(0xB4B6 + 720, av)))
            # (the wrapper turns and re-orthonormalises even for a zero angle ; it is 0x2b155 that
            # skips the zero speeds)
            o2 = dict(o)
            o2[name] = g if g else 360
            m = flight.rotations(t, o2)
            got = (vec(d, 0xAEB6 + 720), vec(d, 0xB1B6 + 720), vec(d, 0xB4B6 + 720))
            note("objet " + name, got == (m["right"], m["top"], m["front"]), (g, got, m))
    return gaps


def read_object(d, i):
    m = lambda a, k=2: struct.unpack_from("<h", d, a + k * i)[0]
    return {"i": i, "type": m(0xBD1A), "state": m(0xCA56), "c364": m(0xC364), "ship_class": m(0xBFF8),
            "timer": m(0xC68A), "aim_pitch": m(0xC6BE), "aim_yaw": m(0xC378),
            "aim_roll": m(0xB8E2), "fuel": struct.unpack_from("<i", d, 0xBE6C + 4 * i)[0],
            "pitch": m(0xBF42), "yaw": m(0xBD9A), "roll": m(0xD1AC),
            "d1a2": struct.unpack_from("<b", d, 0xD1A2 + i)[0], "flags_c38c": m(0xC38C),
            "setpoint": struct.unpack_from("<i", d, 0xB9F6 + 4 * i)[0],
            "position": vec(d, 0xA9C2 + 12 * i), "speed": vec(d, 0xCAE2 + 12 * i),
            "right": vec(d, 0xAEB6 + 12 * i), "top": vec(d, 0xB1B6 + 12 * i),
            "front": vec(d, 0xB4B6 + 12 * i)}


def read_commands(b, d):
    """State of the player's commands (DGROUP d)."""
    m = lambda a: struct.unpack_from("<h", d, a)[0]
    keyboard = (b.base + 0x8EE) * 16          # table of the keys of the int 9 handler
    return {"ship_class": m(0xC242), "stick_pitch": m(0xC3AA), "stick_yaw": m(0xC3AC),
            "stick_roll": m(0xC3AE), "state": m(0xCA56), "bb8e": m(0xBB8E),
            "pitch": m(0xBF42), "yaw": m(0xBD9A), "roll": m(0xD1AC), "c6": m(0xC6),
            "key": struct.unpack_from("<b", d, 0x6609)[0],
            "previous": struct.unpack_from("<b", d, 0x660A)[0],
            "shift": b.mu.mem_read(keyboard + 0x14C, 1)[0] | b.mu.mem_read(keyboard + 0x158, 1)[0]}


def step_real(b, nsteps, seed=7):
    """Functions of the flight and of the commands over the steps of the combat (the player manoeuvres with the mouse
    and the keyboard) : state at the entry, result at the return, compared with the model."""
    stats = {}
    ds = (b.base + bench.DGROUP) * 16
    waiting = {}                         # return address -> (check, entry)
    hooks = {}
    t = TABLES

    def note(name, ok, what):
        s = stats.setdefault(name, [0, 0, None])
        s[0] += 1
        if not ok:
            s[1] += 1
            s[2] = s[2] or (b.step,) + what

    def dg():
        return bytes(b.mu.mem_read(ds, 0x10000))

    def args(n):
        sp = b.r('ss') * 16 + b.r('sp')
        return struct.unpack(f"<HH{n}h", b.mu.mem_read(sp, 4 + 2 * n))

    # --- checks : (entry(d, a) -> e ; return(e, d)) ---
    def rot_entry(d, a):
        return read_object(d, a[0])

    def rot_return(o, d):
        after = read_object(d, o["i"])
        m = flight.rotations(t, o)
        ok = all(m[k] == after[k] for k in ("right", "top", "front", "pitch", "yaw", "roll"))
        note("rotations", ok, (o["i"],))
        for axis in ("pitch", "yaw", "roll"):
            if o[axis]:
                note("rotations, with " + axis, ok, (o["i"],))

    def mvt_return(o, d):
        after = read_object(d, o["i"])
        if o["type"] >= 11 and o["state"] in (5, 6):
            stats.setdefault("motion outside model (states 5, 6)", [0, 0, None])[0] += 1
            return
        m = flight.motion(t, o)
        ok = all(m[k] == after[k] for k in ("speed", "position", "state", "timer", "fuel"))
        note("motion", ok, (o["i"], o, {k: after[k] for k in ("speed", "state", "timer")},
                               {k: m[k] for k in ("speed", "state", "timer")}))
        if any(m["acc"]):
            note("motion, with acceleration", ok, ())
        if o["state"] == 1:
            note("motion, with afterburner", ok, ())
        if o["state"] == 3:
            note("motion, with state 3", ok, ())

    def rj_entry(d, a):
        return read_commands(b, d)

    def rj_return(e, d):
        after = read_commands(b, d)
        m = flight.rotations_player(t, e)
        ok = all(m[k] == after[k] for k in ("pitch", "yaw", "roll", "state"))
        note("rotations of the player", ok, (e, {k: after[k] for k in ("pitch", "yaw", "roll")}))
        if e["stick_pitch"] or e["stick_yaw"] or e["stick_roll"]:
            note("rotations of the player, stick moved", ok, ())
        if e["stick_roll"]:
            note("rotations of the player, with roll", ok, ())

    def mc_entry(d, a):
        return read_commands(b, d)

    def mc_return(e, d):
        after = read_commands(b, d)
        m = flight.stick_keyboard(e)
        keys = ("stick_pitch", "stick_yaw", "stick_roll", "c6")
        ok = all(m[k] == after[k] for k in keys) and (m["result"] & 0xFFFF) == b.r('ax')
        note("stick on the keyboard", ok, (e, {k: after[k] for k in keys}, b.r('ax'), m))
        if e["shift"]:
            note("stick on the keyboard, with Shift", ok, ())

    def cons_entry(d, a):
        i, lo, hi = a[0], a[1] & 0xFFFF, a[2] & 0xFFFF
        delta = flight.s32(lo | (hi << 16))
        return (i, delta, struct.unpack_from("<i", d, 0xB9F6 + 4 * i)[0],
                struct.unpack_from("<h", d, 0xAE60 + 2 * i)[0])

    def cons_return(e, d):
        i, delta, c, vmax = e
        after = struct.unpack_from("<i", d, 0xB9F6 + 4 * i)[0]
        m = flight.change_setpoint(c, delta, vmax)
        note("setpoint", m == after, (e, after, m))
        if delta:
            note("setpoint, with + / -", m == after, ())

    def pc_entry(d, a):
        o = read_object(d, a[0])
        o["n"] = a[1]
        return o

    def pc_return(o, d):
        after = read_object(d, o["i"])
        m = flight.afterburner(t, o, o["n"])
        ok = m["state"] == after["state"] and m["timer"] == after["timer"]
        note("afterburner (Tab)", ok, (o["i"], o["state"], o["timer"], after["state"],
                                          after["timer"], m["state"], m["timer"]))

    def act_return(o, d):
        after = read_object(d, o["i"])
        if o["state"] == 8:
            stats.setdefault("actuator outside model (state 8)", [0, 0, None])[0] += 1
            return
        m = flight.actuator(t, o)
        keys = ("pitch", "yaw", "roll", "aim_pitch", "aim_yaw", "aim_roll")
        ok = all(m[k] == after[k] for k in keys)
        note("actuator of the AI", ok, (o["i"], {k: o[k] for k in keys}, {k: after[k] for k in keys},
                                        {k: m[k] for k in keys}))
        if any(o["aim_" + a] for a in ("pitch", "yaw", "roll")):
            note("actuator of the AI, aimed angle not zero", ok, ())

    def entry(name, read, check, nargs, off):
        expected = EXE[off:off + 8]
        def f(mu, address, size, _):
            if bytes(mu.mem_read(address, 8)) != expected:
                stats.setdefault("(overlay remplace : call ignore)", [0, 0, None])[0] += 1
                return
            a = args(nargs)
            ret = a[1] * 16 + a[0]
            waiting[ret] = (check, read(dg(), a[2:]))
            if ret not in hooks:
                hooks[ret] = mu.hook_add(UC_HOOK_CODE, retour, None, ret, ret)
        return f

    def retour(mu, address, size, _):
        if address in waiting:
            check, e = waiting.pop(address)
            check(e, dg())

    def mouse_hook(button):
        """Mouse branch of 0x5aed : notches computed (bp-6, di) from the cursor (bp-0x12,
        bp-0x10) ; check at 0x5d95 (without button) / 0x5d2a (button : roll)."""
        def f(mu, address, size, _):
            bp, ss = b.r('bp'), b.r('ss')
            w = lambda k: struct.unpack("<h", mu.mem_read(ss * 16 + ((bp + k) & 0xFFFF), 2))[0]
            d = dg()
            rect = struct.unpack_from("<4h", d, 0xA816)
            m = flight.stick_mouse(t, w(-0x12), w(-0x10), rect)
            got = (w(-6), struct.unpack("<h", struct.pack("<H", b.r('di')))[0])
            note("stick with the mouse" + (" (button)" if button else ""), got == m,
                 (w(-0x12), w(-0x10), rect, got, m))
        return f

    o112 = loaded(b, OVL_112A)
    o1135 = loaded(b, 0x2C8B0)
    res = lambda off: b.base * 16 + off - 0x1200
    for a, args_ in (
            (o112 + 0x2B155 - OVL_112A, ("rotations", rot_entry, rot_return, 1, 0x2B155)),
            (o112 + 0x2B1E0 - OVL_112A, ("motion", rot_entry, mvt_return, 1, 0x2B1E0)),
            (res(0x5A2E), ("rotations of the player", rj_entry, rj_return, 0, 0x5A2E)),
            (res(0x5725), ("stick on the keyboard", mc_entry, mc_return, 0, 0x5725)),
            (o1135 + 0x2D09B - 0x2C8B0, ("setpoint", cons_entry, cons_return, 3, 0x2D09B)),
            (o1135 + 0x2F80D - 0x2C8B0, ("afterburner", pc_entry, pc_return, 2, 0x2F80D)),
            (o1135 + 0x2CEB6 - 0x2C8B0, ("actuator", rot_entry, act_return, 1, 0x2CEB6))):
        b.mu.hook_add(UC_HOOK_CODE, entry(*args_), None, a, a)
    for off, button in ((0x5D95, False), (0x5D2A, True)):
        b.mu.hook_add(UC_HOOK_CODE, mouse_hook(button), None, res(off), res(off))

    # the player manoeuvres : random mouse (right button : roll), keys of the stick, of the
    # speed and of the afterburner
    p0 = b.step
    rnd = random.Random(seed)
    keys = ["up", "down", "left", "right", ".", ",", "insert", "delete", "pad5", "pad7",
               "pad3", "+", "-", "backspace", "tab"]
    t0 = b.ticks
    while b.step < p0 + nsteps and b.ticks < t0 + 8 * nsteps and b.done is None:   # (combat done)
        if b.ticks % 20 == 0:
            b.mouse_state[0], b.mouse_state[1] = rnd.randint(40, 280), rnd.randint(20, 180)
            b.mouse_state[2] = 2 if rnd.random() < 0.35 else 0
        if b.ticks % 37 == 0:
            if rnd.random() < 0.25:
                b.press("shift", 30)
            b.press(rnd.choice(keys), rnd.randint(4, 40))
        b.tick()
    b.scrn()[0].save(bench.ROOT / "shots/test_vol_fin.png")
    stats["(steps of the combat checked)"] = [b.step - p0, 0, None]
    return stats


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    nsteps = int(sys.argv[2]) if len(sys.argv) > 2 else 200
    rnd = random.Random(int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    b = bench.Bench()
    b.play((bench.ROOT / "tools-py/wc/scripts/simulator.txt").read_text())
    t = TABLES
    for name, (k, wrong, ex) in primitives(b, t, n, rnd).items():
        print(f"{name:24s} {k:6d} case, {wrong} gap(s)" + (f"  ex. {ex}" if ex else ""))
    for name, (k, wrong, ex) in sorted(step_real(b, nsteps, rnd.randint(0, 1 << 30)).items()):
        print(f"{name:36s} {k:6d} calls, {wrong} gap(s)" + (f"\n  ex. {ex}" if ex else ""))


if __name__ == "__main__":
    main()
