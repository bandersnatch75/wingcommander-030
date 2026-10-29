#!/usr/bin/env python3
# Test of src/flight.i (flight logic in 68030) against the Python model (flight.py, ia.py) :
#   test_flight68.py case [N [SEED]] : draws N cases per operation -> build/data/volt.bin (flight state
#     in 68000 order : tables of the player's WC.EXE, never distributed ; then the cases)
#   test_flight68.py compare : reads emu/hd/VOLT.BIN (written by VOLT.PRG in Hatari), compares with the
#     model case by case.
# Run by scripts/flight68_test.sh.
import random
import struct
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import ia
import flight
from flight import s32, fmul, fdiv
import state68

ROOT = Path(__file__).resolve().parents[2]
CASE = ROOT / "build/data/volt.bin"
OUTPUT_FILE = ROOT / "emu/hd/VOLT.BIN"
EXE = (ROOT / "orig/gog/WC.EXE").read_bytes()
TABLES = flight.Tables.from_exe(EXE)
NAMES = {1: "fmul", 2: "fdiv", 3: "factor", 4: "length", 5: "random", 6: "hypot",
        7: "cos / sin", 8: "acos / asin", 9: "cross", 10: "normalise", 11: "dot"}


def u32(x):
    return x & 0xFFFFFFFF


def expected(op, e):
    """Result of the model (4 longs) for operation op and the inputs e (6 longs)."""
    m = ia.Mem(TABLES.d, TABLES)
    if op == 1:
        return [fmul(e[0], e[1])]
    if op == 2:
        return [fdiv(e[0], e[1])]
    if op == 3:
        return [TABLES.factor(u32(e[0]), u32(e[1]))]
    if op == 4:
        return [TABLES.length(e[:3])]
    if op == 5:
        v, state = flight.random(u32(e[0]), e[1] & 0xFFFF)
        return [v, state]
    if op == 6:
        r = ia.F_8cd1(m, e[0], e[1])
        return [r, 1, 0]
    if op == 7:
        return [TABLES.cos(e[0]), TABLES.sin(e[0])]
    if op == 8:
        return [ia.F_8bcb(m, e[0]), ia.F_8ba1(m, e[0])]
    if op == 9:
        return flight.cross(e[:3], e[3:6])
    if op == 10:
        n = s32(TABLES.length(e[:3]))
        return flight.normalise(TABLES, e[:3]) + [1 if n else 0]
    if op == 11:
        return [flight.dot(e[:3], e[3:6])]
    return []


def shoot(op, rnd):
    """Inputs of a case : typical values of the flight, and extremes."""
    def big():
        return s32(rnd.getrandbits(32))

    def pos():
        k = rnd.random()
        if k < 0.1:
            return rnd.choice([0, 1, -1, 0x7FFFFFFF, -0x80000000, 256, -256])
        if k < 0.4:
            return big()
        return rnd.randint(-(1 << rnd.randint(1, 30)), 1 << rnd.randint(1, 30))

    def axis():                          # component of a vector of length 256
        return rnd.randint(-300, 300)
    if op in (1, 2):
        return [pos(), pos() if op == 1 or rnd.random() < 0.9 else rnd.choice([1, -1, 255])]
    if op == 3:
        return [u32(pos()) if rnd.random() < 0.5 else rnd.randint(0, 0xFFFF), u32(pos())]
    if op in (4, 10):
        return [pos(), pos(), pos()] if rnd.random() < 0.7 else [axis(), axis(), axis()]
    if op == 5:
        return [rnd.getrandbits(32), rnd.choice([0, 1, 2, 3, 99, 100, 7000, 0xFFFF,
                                                 rnd.randint(0, 0xFFFF)])]
    if op == 6:
        return [pos(), pos()]
    if op == 7:
        return [rnd.randint(-360, 359)]
    if op == 8:
        return [rnd.randint(-300, 300) if rnd.random() < 0.8 else pos()]
    if op in (9, 11):
        return [pos() if rnd.random() < 0.5 else axis() for _ in range(6)]
    return []


def case(n, seed):
    rnd = random.Random(seed)
    lst = []
    for op in NAMES:
        for _ in range(n):
            e = shoot(op, rnd)
            lst.append((op, e + [0] * (6 - len(e))))
    rnd.shuffle(lst)
    assert len(lst) <= 40000, "VOLT.PRG : 40 000 cases at most"
    image = state68.tables(TABLES.d)
    data = bytearray(image) + struct.pack(">H", len(lst))
    for op, e in lst:
        data += struct.pack(">HH6I", op, 0, *[u32(x) for x in e])
    CASE.parent.mkdir(parents=True, exist_ok=True)
    CASE.write_bytes(data)
    print(f"{len(lst)} case -> {CASE.relative_to(ROOT)}")


def compare():
    data = CASE.read_bytes()
    n = struct.unpack_from(">H", data, 0x10000)[0]
    output = OUTPUT_FILE.read_bytes()
    if len(output) != 16 * n:
        print(f"VOLT.BIN : {len(output)} bytes, {16 * n} expected")
        return 1
    stats, gaps = {}, []
    for k in range(n):
        op, _, *e = struct.unpack_from(">HH6I", data, 0x10002 + 28 * k)
        e = [s32(x) for x in e]
        got = [s32(x) for x in struct.unpack_from(">4I", output, 16 * k)]
        att = [s32(x) for x in expected(op, e)]
        att += [0] * (4 - len(att))
        s = stats.setdefault(op, [0, 0])
        s[0] += 1
        if got != att:
            s[1] += 1
            if len(gaps) < 12:
                gaps.append((NAMES[op], e, got, att))
    for op, (nb, wrong) in sorted(stats.items()):
        print(f"  {NAMES[op]:12s} {nb:6d} case, {wrong} gap(s)")
    for name, e, o, a in gaps:
        print(f"  ex. {name} {e} -> 68030 {o}, model {a}")
    return 1 if gaps else 0


if __name__ == "__main__":
    if sys.argv[1] == "case":
        case(int(sys.argv[2]) if len(sys.argv) > 2 else 500,
            int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    else:
        sys.exit(compare())
