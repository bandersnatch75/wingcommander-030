#!/usr/bin/env python3
# Checks music.py (the sequencer and the sound effects of WC.EXE, the Roland driver) against the original :
# the bench plays the game with a Roland MT-32 (WINGCMDR.CFG "v r904 z" : 772C = 1 ; its MPU-401 records
# the MIDI bytes, bench.mpu) ; each call of the sound functions by the game (an entry of segment 0x9c5
# reached from elsewhere) and each 60 Hz interrupt (0xc129) is replayed on the model, with the same
# arguments, in order (and the introduction's notes : 0x492c0 calls the driver's entry 5 itself) ; after each : the MIDI bytes sent since the previous one and the state of the sound
# (DGROUP 772C-7A04, D400-D57F) compared. The model starts from the original's DGROUP at the first call ;
# the bytes the game writes itself (7732 : the branch) are taken from the original before each event.
# The 60 Hz interrupt is held while the sound's code runs (the calls atomic, as on the Falcon).
# The data of the pieces and of the envelopes : read in the bench's memory (constant while they play).
# Usage : check_music.py [-s SCRIPT] [-v] TICKS
import argparse
import os
import struct
import sys
from pathlib import Path

from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
os.environ.setdefault("BENCH_CFG", "v r904 z")
import bench  # noqa: E402
import music as M  # noqa: E402

SEG = 0x9C5                                  # the sound's segment (file 0xae50 = 0x9c5:0)
ENTRIES = {
    0xC8AA: ("c8aa", "p"), 0xC8D6: ("c8d6", "pww"), 0xC942: ("c942", "pw"), 0xC2EE: ("c2ee", "w"),
    0xC985: ("c985", "w"), 0xC9CF: ("c9cf", "w"), 0xC622: ("c622", ""), 0xB343: ("b343", "pwwwww"),
    0xB4CE: ("b4ce", "pwww"), 0xB724: ("b724", "pw"), 0xB6B2: ("b6b2", "pw"), 0xB76F: ("b76f", ""),
    0xB644: ("b644", "w"), 0xC0B5: ("c0b5", ""), 0xC0F2: ("c0f2", "w"), 0xC6A4: ("c6a4", "p"),
    0xAE88: ("ae88", "ww"), 0xAF21: ("af21", "w"), 0xAF83: ("af83", "w"), 0xC966: ("c966", "w"),
    0xC24A: ("c24a", "w"), 0xC348: ("c348", "p"), 0xC4AE: ("c4ae", "p"),
}
TICK = 0xC129
DRIVER = {0x8A88: ("note", 3), 0x8C9E: ("control", 3), 0x8A7A: ("program", 2), 0x8CA2: ("bend", 3)}
COMPARED = list(range(0x772C, 0x7A05)) + list(range(0xD400, 0xD580))
GAME = (0x7732, 0x7733)


def model_call(m, name, a):
    f = getattr(M, "F_" + name)
    if name in ("b4ce", "b724", "b6b2"):               # a slot : DGROUP offset (0 : none)
        a = [a[0] & 0xFFFF if a[0] else 0] + a[1:]
    return f(m, *a)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ticks", type=int)
    ap.add_argument("-s", "--script")
    ap.add_argument("-v", "--verbose", action="store_true")
    a = ap.parse_args()
    b = bench.Bench()
    ds = b.base + bench.DGROUP
    cs = b.base + SEG
    st = {"m": None, "k": 0, "ev": None, "n": 0, "calls": {}, "gap": None, "init": False}
    mpu = b.mpu

    def word(o):
        return struct.unpack("<H", b.mu.mem_read(b.mu.reg_read(bench.UC_X86_REG_SS) * 16
                                                 + ((b.r('sp') + o) & 0xFFFF), 2))[0]

    def fb(p):
        return b.mu.mem_read(((p >> 16) * 16 + (p & 0xFFFF)) & 0xFFFFF, 1)[0]

    def verify():
        """The previous event : the model's MIDI bytes and state against the original's now."""
        m, ev = st["m"], st["ev"]
        if ev is None:
            return True
        now = bytes(b.mu.mem_read(ds * 16, 0x10000))
        sent = [v for _, v in mpu[st["k"]:]]
        gap = [x for x in COMPARED if m.d[x] != now[x] and x not in GAME]
        if m.out == sent and not gap:
            return True
        name, args, t = ev
        lines = [f"event {st['n'] - 1} (tick {t}) {name} {[hex(x) for x in args]} : gap",
                 "  MIDI original : " + bytes(sent).hex(" "), "  MIDI model    : " + bytes(m.out).hex(" ")]
        if gap:
            lines.append("  state : " + ", ".join(f"{x:04x} {now[x]:02x}/{m.d[x]:02x}" for x in gap[:24]))
        st["gap"] = "\n".join(lines)
        b.done = "gap"
        b.mu.emu_stop()
        return False

    def arrive(name, args):
        st["calls"][name] = st["calls"].get(name, 0) + 1
        if name in ("c4ae", "c348"):                 # (the driver's start : its sysex, apart)
            st["init"] = True
            return
        if st["m"] is None:
            if not st["init"]:
                return
            st["m"] = M.Mem(bytes(b.mu.mem_read(ds * 16, 0x10000)), fb)
            st["k0"] = len(mpu)
        elif not verify():
            return
        m = st["m"]
        now = b.mu.mem_read(ds * 16, 0x10000)
        for x in GAME:
            m.d[x] = now[x]
        m.out = []
        m.debug = b.ticks >= int(os.environ.get("DEBUG_TICK", "999999"))
        st["ev"], st["k"] = (name, args, b.ticks), len(mpu)
        st["n"] += 1
        try:
            if name == "tick":
                M.F_c129(m)
            elif name in ("note", "control", "program", "bend"):
                getattr(M, name)(m, *args)
            else:
                r = model_call(m, name, args)
                if a.verbose:
                    print(f"event {st['n'] - 1} (tick {b.ticks}) {name} {[hex(x) for x in args]} -> {r}")
        except (AttributeError, AssertionError) as ex:
            st["gap"] = f"event {st['n'] - 1} (tick {b.ticks}) {name} {[hex(x) for x in args]} : not modelled ({ex})"
            b.done = "gap"
            b.mu.emu_stop()

    def entry(mu, addr, size, off):
        if word(2) != cs:                             # (a call from the sound's code : nested)
            name, sig = ENTRIES[off]
            args, o = [], 4
            for k in sig:
                if k == "p":
                    args.append((word(o + 2) << 16) | word(o))
                    o += 4
                else:
                    args.append(word(o))
                    o += 2
            arrive(name, args)

    def tick(mu, addr, size, _):
        if word(2) == cs:
            print(f"tick {b.ticks} : the interrupt in the sound's code (ip {word(0):04x})")
        arrive("tick", [])

    def driver(mu, addr, size, ptr):          # (an entry of the driver called by the game itself)
        if word(2) != cs:
            name, n = DRIVER[ptr]
            arrive(name, [word(4 + 2 * (n - 1 - k)) for k in range(n)])

    for off in ENTRIES:
        lin = b.base * 16 + off - 0x1200
        b.mu.hook_add(UC_HOOK_CODE, entry, off, lin, lin)
    lin = b.base * 16 + TICK - 0x1200
    b.mu.hook_add(UC_HOOK_CODE, tick, None, lin, lin)
    hooked = []

    def at_tick(b):
        if not hooked and st["m"] is not None:       # (the driver loaded : its entries)
            hooked.append(1)
            for ptr in DRIVER:
                o, sg = struct.unpack("<HH", b.mu.mem_read(ds * 16 + ptr, 4))
                b.mu.hook_add(UC_HOOK_CODE, driver, ptr, sg * 16 + o, sg * 16 + o)

    b.at_tick.append(at_tick)
    deliver = b.deliver
    drv = []

    def atomic():
        """The 60 Hz interrupt waits while the sound's code runs (its calls atomic, like on the Falcon ;
        the bench's slices would cut them anywhere), except in the wait 0xc966."""
        c, ip = b.r('cs'), b.r('ip')
        if not drv and st["m"] is not None:
            drv.append(struct.unpack("<HH", b.mu.mem_read(ds * 16 + 0x8A88, 4))[1])
        inside = (c == cs and not 0xC966 - 0xAE50 <= ip < 0xC985 - 0xAE50) or c in drv
        if not (8 in b.pending and inside):
            deliver()

    b.deliver = atomic
    if a.script:
        b.play(Path(a.script).read_text())
    while b.ticks < a.ticks and b.done is None:
        b.tick()
    if st["gap"] is None and st["m"] is not None:
        verify()
    print("  " + ", ".join(f"{k} {v}" for k, v in sorted(st["calls"].items())))
    if st["gap"]:
        print(st["gap"])
        return 1
    print(f"music : {st['n']} events, {len(mpu) - st.get('k0', 0)} MIDI bytes (tick {b.ticks}) : 0 gap")
    return 0


if __name__ == "__main__":
    sys.exit(main())
