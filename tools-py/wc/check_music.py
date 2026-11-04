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
# -6 : src/music.i (the 68030) too, in Unicorn (music68.py), against the original : MIDI bytes and fields.
# -a : the AdLib (WINGCMDR.CFG "v a904 z", 772C = 2) : the driver's calls (entries of STRAX.DRV block 1 called by
#   the game) compared instead of the MIDI bytes (the driver itself : check_adlib.py) ; and the drums' programs
#   of the start (0xc4ae : music.adlib_drums). -a -6 : the 68030 (music.i and adlib.i) against the original's
#   OPL writes and the driver's block (the driver's interrupt 0xd49 : an event of its own).
# Usage : check_music.py [-s SCRIPT] [-v] [-6] [-a] TICKS
import argparse
import os
import struct
import sys
from pathlib import Path

from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
if "-a" in sys.argv:
    os.environ["BENCH_CFG"] = "v a904 z"
os.environ.setdefault("BENCH_CFG", "v r904 z")
import bench  # noqa: E402
import music as M  # noqa: E402
import music68  # noqa: E402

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


def call68(u, name, args, dgroup):
    """The same call on the 68030 (music.i) -> its MIDI bytes."""
    u.sync(dgroup)
    slot = (args[0] & 0xFFFF) if args and args[0] else 0
    if name in ("c8aa", "c8d6", "c942", "c6a4") and args[0]:      # (the envelopes : in DGROUP)
        u.copy(_pc_read, args[0])
    p = u.ptr68(args[0]) if args else 0
    call = {
        "tick": ("mu_c129", (), None), "note": ("mu_note", args, None), "control": ("mu_ctl", args, None),
        "program": ("mu_prog", args, None), "bend": ("mu_bend", args, None),
        "c8aa": ("mu_c8aa", (), p), "c8d6": ("mu_c8d6", args[1:], p), "c942": ("mu_c942", args[1:], p),
        "c6a4": ("mu_c6a4", (), p), "c2ee": ("mu_c2ee", args, None), "c985": ("mu_c985", args, None),
        "c9cf": ("mu_c9cf", args, None), "c622": ("mu_c622", (), None), "b76f": ("mu_b76f", (), None),
        "b343": ("mu_b343", args[1:], p), "b4ce": ("mu_b4ce", [slot] + args[1:], None),
        "b724": ("mu_b724", [slot] + args[1:], None), "b6b2": ("mu_b6b2", [slot] + args[1:], None),
        "b644": ("mu_b644", args, None), "c0b5": ("mu_c0b5", (), None), "c0f2": ("mu_c0f2", args, None),
    }.get(name)
    if call is None:
        raise RuntimeError(f"68030 : {name} not ported")
    return u.call(call[0], call[1], call[2])[0]


def call68_adlib(u, name, args, dgroup):
    """The same call on the 68030 with the AdLib (music.i -> adlib.i) -> its OPL writes (ad_buf)."""
    head = struct.unpack(">H", u.u.mem_read(u.syms["ad_head"], 2))[0]
    if name == "adtick":
        u.call("ad_tick", ())
    else:
        call68(u, name, args, dgroup)
    new = struct.unpack(">H", u.u.mem_read(u.syms["ad_head"], 2))[0]
    size = 2 * 1024
    raw = bytes(u.u.mem_read(u.syms["ad_buf"], size))
    raw = (raw + raw)[head:head + (new - head) % size]
    return [(raw[k], raw[k + 1]) for k in range(0, len(raw), 2)]


_pc_read = None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ticks", type=int)
    ap.add_argument("-s", "--script")
    ap.add_argument("-v", "--verbose", action="store_true")
    ap.add_argument("-6", dest="m68", action="store_true", help="the 68030 too (src/music.i)")
    ap.add_argument("-a", dest="adlib", action="store_true", help="the AdLib : the driver's calls compared")
    a = ap.parse_args()
    b = bench.Bench()
    ds = b.base + bench.DGROUP
    global _pc_read
    _pc_read = lambda lin, n: b.mu.mem_read(lin, n)   # noqa: E731
    cs = b.base + SEG
    st = {"m": None, "k": 0, "ev": None, "n": 0, "calls": {}, "gap": None, "init": False, "u": None,
          "out68": []}
    mpu = b.mpu
    calls = []                                       # (-a) the driver's calls by the game : (name, arguments)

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
        if a.adlib:
            sent, m.out = calls[st["kc"]:], m.calls
        gap = [x for x in COMPARED if m.d[x] != now[x] and x not in GAME]
        gap68 = [g for g in st["u"].gaps(now) if g[0] not in GAME] if st["u"] else []
        sent68 = sent
        if a.adlib and st["u"]:                      # (the 68030 : its OPL writes, the driver's state)
            sent68 = [(r, v) for _, r, v in b.opl[st["ko"]:]]
            blk = bytes(b.mu.mem_read(adl["seg"] * 16, 0x264))
            mine = st["u"].u.mem_read(st["u"].syms["ad_st"], 0x264)
            gap68 += [(0x10000 + x, blk[x], mine[x]) for x in range(0x28, 0x231) if blk[x] != mine[x]]
        if m.out == sent and not gap and (not st["u"] or (st["out68"] == sent68 and not gap68)):
            return True
        name, args, t = ev
        lines = [f"event {st['n'] - 1} (tick {t}) {name} {[hex(x) for x in args]} : gap"]
        if a.adlib:
            lines += [f"  calls original : {sent}", f"  calls model    : {m.out}"]
        else:
            lines += ["  MIDI original : " + bytes(sent).hex(" "), "  MIDI model    : " + bytes(m.out).hex(" ")]
        if st["u"] and a.adlib:
            lines.append("  OPL original  : " + " ".join(f"{r:02x}={v:02x}" for r, v in sent68))
            lines.append("  OPL 68030     : " + " ".join(f"{r:02x}={v:02x}" for r, v in st["out68"]))
            if gap68:
                lines.append("  68030 (1xxxx : the driver's block) : "
                             + ", ".join(f"{x:04x} {o:x}/{v:x}" for x, o, v in gap68[:16]))
        elif st["u"]:
            lines.append("  MIDI 68030    : " + bytes(st["out68"]).hex(" "))
            if gap68:
                lines.append("  68030 : " + ", ".join(f"{x:04x} {o:x}/{v:x}" for x, o, v in gap68[:16]))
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
            st.setdefault("kd", len(calls))
            return
        if st["m"] is None:
            if not st["init"]:
                return
            st["m"] = M.Mem(bytes(b.mu.mem_read(ds * 16, 0x10000)), fb)
            st["k0"] = len(mpu)
            if a.adlib:                              # (the start's drums : 0xc4ae)
                d = M.Mem(bytes(st["m"].d), fb)
                M.adlib_drums(d)
                got = [c for c in calls[st.get("kd", 0):] if c[0] == "program"]
                print("the AdLib's drums at the start :", "0 gap" if got == d.calls else f"gap {got}")
            if a.m68:
                st["u"] = music68.Music68(ds)
                st["u"].start(b.mu.mem_read(0, 0x100000), st["m"].d)
                if a.adlib:                          # (the AdLib on the 68030 : the driver's state as the
                    u = st["u"]                      #  original's, its timbres in the PC's mirror)
                    blk = bytes(b.mu.mem_read(adl["seg"] * 16, 0x2E2))
                    u.u.mem_write(u.syms["ad_st"], blk)
                    tseg = struct.unpack_from("<H", blk, 0x2A)[0]
                    u.u.mem_write(u.syms["ad_tim"], struct.pack(">I", music68.BASE + tseg * 16))
                    u.u.mem_write(u.syms["ad_head"], b"\0\0\0\0")
        elif not verify():
            return
        m = st["m"]
        now = b.mu.mem_read(ds * 16, 0x10000)
        for x in GAME:
            m.d[x] = now[x]
        m.out = []
        m.calls = []
        st["ev"], st["k"], st["kc"], st["ko"] = (name, args, b.ticks), len(mpu), len(calls), len(b.opl)
        st["n"] += 1
        try:
            if name == "adtick":                     # (the AdLib's interrupt : the driver's alone)
                pass
            elif name == "tick":
                M.F_c129(m)
            elif name in ("note", "control", "program", "bend"):
                getattr(M, name)(m, *args)
            else:
                r = model_call(m, name, args)
                if a.verbose:
                    print(f"event {st['n'] - 1} (tick {b.ticks}) {name} {[hex(x) for x in args]} -> {r}")
            if st["u"] and a.adlib:
                st["out68"] = call68_adlib(st["u"], name, args, bytes(now))
            elif st["u"]:
                st["out68"] = call68(st["u"], name, args, bytes(now))
        except (AttributeError, AssertionError, RuntimeError) as ex:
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

    def driver(mu, addr, size, ptr):          # (an entry of the driver called by the game itself ; not by the
        if word(2) != cs and word(2) not in drv:  #  sound's code, nor by the driver : the AdLib's calls itself)
            name, n = DRIVER[ptr]
            arrive(name, [word(4 + 2 * (n - 1 - k)) for k in range(n)])

    for off in ENTRIES:
        lin = b.base * 16 + off - 0x1200
        b.mu.hook_add(UC_HOOK_CODE, entry, off, lin, lin)
    lin = b.base * 16 + TICK - 0x1200
    b.mu.hook_add(UC_HOOK_CODE, tick, None, lin, lin)
    hooked = []

    def at_tick(b):
        if not hooked and st["m"] is not None and not a.adlib:   # (the driver loaded : its entries)
            hooked.append(1)
            for ptr in DRIVER:
                o, sg = struct.unpack("<HH", b.mu.mem_read(ds * 16 + ptr, 4))
                b.mu.hook_add(UC_HOOK_CODE, driver, ptr, sg * 16 + o, sg * 16 + o)

    b.at_tick.append(at_tick)
    adl = {}
    ADLIB = {0x6B5: ("note", 3), 0xAC6: ("control", 3), 0x9DD: ("bend", 3), 0xC16: ("program", 2),
             0x2E1: ("silence", 0)}

    def adlib_entry(mu, addr, size, off):           # (the AdLib driver's entries : arguments from the last pushed)
        if word(2) != adl["seg"]:
            name, n = ADLIB[off]
            args = tuple(word(4 + 2 * (n - 1 - k)) for k in range(n))
            if word(2) != cs:                        # (the game itself, 0x492c0 : an event, before its call)
                arrive(name, list(args))
            calls.append((name, args))

    def adlib_hooks(b):
        if "seg" not in adl:
            o, sg = struct.unpack("<HH", b.mu.mem_read(ds * 16 + 0x8A88, 4))
            if sg and o == 0x6B5:
                adl["seg"] = sg
                for off in ADLIB:
                    b.mu.hook_add(UC_HOOK_CODE, adlib_entry, off, sg * 16 + off, sg * 16 + off)
                if a.m68:                            # (-6 : the driver's interrupt, an event of its own)
                    b.mu.hook_add(UC_HOOK_CODE, lambda mu, addr, size, _: arrive("adtick", []), None,
                                  sg * 16 + 0xD49, sg * 16 + 0xD49)

    if a.adlib:                                      # (hooked once the driver is loaded : 0xc4c8, after 0xc348)
        lin = b.base * 16 + 0xC4C8 - 0x1200
        b.mu.hook_add(UC_HOOK_CODE, lambda mu, addr, size, _: adlib_hooks(b), None, lin, lin)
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
    if a.adlib:
        print(f"music (AdLib) : {st['n']} events, {len(calls)} driver calls (tick {b.ticks}) : 0 gap")
    else:
        print(f"music : {st['n']} events, {len(mpu) - st.get('k0', 0)} MIDI bytes (tick {b.ticks}) : 0 gap")
    return 0


if __name__ == "__main__":
    sys.exit(main())
