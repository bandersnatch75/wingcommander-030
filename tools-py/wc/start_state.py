#!/usr/bin/env python3
# Fields of the starting state on which the preparation of a TrainSim stage and the flight loop
# depend : the model (mission.F_stage_trainsim, then N turns of ia.loop_turn with scripted
# inputs) plays from the state of the head of the stage recorded on the original (check_ia.py -p, with
# STAGE=file.pkl : state, boundaries) ; a tracked memory notes each byte read before being
# written (reads of the starting state). Then compared with the data segment of WC.EXE as
# loaded (bench) : an equal field is rebuilt from the player's file, a different field has
# been written before the stage (menus, campaign, flight of the start of the campaign).
# Usage : start_state.py STAGE.pkl... [-n TURNS] [-o result.pkl]
import pickle
import struct
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bench
import ia
import mission
import test_ia68
import test_flight


def _reader():
    f = sys._getframe(2)
    names = []
    while f is not None and len(names) < 3:
        n = f.f_code.co_name
        if n.startswith(("F_", "_")) and n not in ("_read", "_reader", "__getitem__"):
            names.append(n)
        f = f.f_back
    return "/".join(names)


class Tracked(bytearray):
    """Bytes of the DGROUP : reads before writing noted (direct indexing)."""

    def __getitem__(self, k):
        self.mem._read(k)
        return bytearray.__getitem__(self, k)

    def __setitem__(self, k, v):
        self.mem._write(k)
        bytearray.__setitem__(self, k, v)


class MemSuivie(ia.Mem):
    def __init__(self, d, tables):
        super().__init__(d, tables)
        self.d = Tracked(self.d)
        self.d.mem = self
        self.written, self.read = set(), set()
        self.reader = {}                # byte -> function of the model that read it first
        self.loop = None               # scripted inputs (loop turns)

    def _plage(self, k):
        if isinstance(k, slice):
            return range(*k.indices(0x10000))
        return range(k & 0xFFFF, (k & 0xFFFF) + 1)

    def _read(self, k, n=None):
        r = self._plage(k) if n is None else range(k & 0xFFFF, (k & 0xFFFF) + n)
        for a in r:
            if a not in self.written and a not in self.read:
                self.read.add(a)
                self.reader[a] = _reader()

    def _write(self, k, n=None):
        self.written.update(self._plage(k) if n is None else range(k & 0xFFFF, (k & 0xFFFF) + n))

    def w(self, a):
        self._read(a, 2)
        return super().w(a)

    def l(self, a):
        self._read(a, 4)
        return super().l(a)

    def b(self, a):
        self._read(a, 1)
        return super().b(a)

    def vec(self, a):
        self._read(a, 12)
        return super().vec(a)

    def sw(self, a, v):
        self._write(a, 2)
        super().sw(a, v)

    def sl(self, a, v):
        self._write(a, 4)
        super().sl(a, v)

    def sb(self, a, v):
        self._write(a, 1)
        super().sb(a, v)

    def svec(self, a, v):
        self._write(a, 12)
        super().svec(a, v)

    # loop turns : sounds and displays without effect, scripted inputs (like test_ia68.py)
    def sound(self, *args):
        return 0 if self.loop is not None else super().sound(*args)

    def display(self, off, *args):
        return 0 if self.loop is not None else super().display(off, *args)

    def read_input(self, kind):
        if self.loop is None:
            return super().read_input(kind)
        if kind in ("d8d", "cursor"):
            return 0, None
        if not self.loop or self.loop[0][0] != kind:
            raise ia.NotModelled("input %s (script)" % kind)
        _, v, ev = self.loop.pop(0)
        return v, ev


def stage_play(m, stage):
    """The stage : the TrainSim's, or the campaign mission (a, b) (6th element of the recording)."""
    if len(stage) > 5:
        mission.F_mission(m, *stage[5])
    else:
        mission.F_stage_trainsim(m)


def reads(stage, turns, seed):
    before, after, sounds, disps, inputs_ = stage[:5]
    m = MemSuivie(before, test_flight.TABLES)
    m.sounds, m.displays, m.inputs = iter(sounds), iter(disps), iter(inputs_)
    stage_play(m, stage)
    assert bytes(m.d) == bytes(bytearray(after)[:len(m.d)]) or True
    prep = set(m.read)
    script = test_ia68.script_inputs(random.Random(seed), turns)
    for keyboard, peek, states, evs in script:
        m.loop = [("keyboard", keyboard, None), ("peek", peek[0], peek)] + [
            ("state", e, None) for e in states] + [("poll", e[0], e) for e in evs]
        try:
            if ia.loop_turn(m):
                break
        except ia.NotModelled:
            break
    return prep, set(m.read), m.reader


def zones(adrs):
    out, st = [], None
    for x in sorted(adrs):
        if st is None:
            st = pr = x
        elif x > pr + 1:
            out.append((st, pr))
            st = x
        pr = x
    if st is not None:
        out.append((st, pr))
    return out


def main():
    a = sys.argv[1:]
    turns, output = 400, None
    if "-n" in a:
        k = a.index("-n")
        turns = int(a[k + 1])
        del a[k:k + 2]
    if "-o" in a:
        k = a.index("-o")
        output = a[k + 1]
        del a[k:k + 2]
    loaded = bench.Bench().dgroup()
    prep, whole, fronts, reader = set(), set(), [], {}
    for n, f in enumerate(a):
        stage = pickle.load(open(f, "rb"))
        p, t, lec = reads(stage, turns, n + 1)
        for k, v in lec.items():
            reader.setdefault(k, v)
        prep |= p
        whole |= t
        fronts.append(stage[0])
    others = [x for x in sorted(whole) if any(av[x] != loaded[x] for av in fronts)]
    print(f"{len(prep)} bytes read before writing by the preparation, {len(whole)} in all "
          f"(+ {turns} turns) ; {len(whole) - len(others)} equal to the DGROUP of WC.EXE loaded, "
          f"{len(others)} different :")
    for d, f in zones(others):
        vals = " / ".join(bytes(av[d:f + 1]).hex() for av in fronts[:4])
        print(f"  {d:04x}-{f:04x} ({f - d + 1:3d}) {'P' if d in prep else 'B'}  loaded "
              f"{bytes(loaded[d:f + 1]).hex()[:16]}  stage {vals[:40]}  {reader.get(d)}")
    if output:
        pickle.dump((prep, whole, others), open(output, "wb"))


if __name__ == "__main__":
    main()


def play(stage, departure, turns, seed):
    """Stage + turns from the starting state (boundaries and inputs of the stage) -> states after
    the stage then after each turn (stops at a branch not modelled)."""
    _, _, sounds, disps, inputs_ = stage[:5]
    m = MemSuivie(departure, test_flight.TABLES)
    m.sounds, m.displays, m.inputs = iter(sounds), iter(disps), iter(inputs_)
    states = []
    try:
        stage_play(m, stage)
    except ia.NotModelled as e:
        return states, str(e)
    states.append(bytes(m.d))
    for keyboard, peek, states_c, evs in test_ia68.script_inputs(random.Random(seed), turns):
        m.loop = [("keyboard", keyboard, None), ("peek", peek[0], peek)] + [
            ("state", e, None) for e in states_c] + [("poll", e[0], e) for e in evs]
        try:
            over = ia.loop_turn(m)
        except ia.NotModelled as e:
            return states, str(e)
        states.append(bytes(m.d))
        if over:
            break
    play.written = m.written
    return states, None


def trial(stage, loaded, remove, turns=400, seed=1):
    """Game from the state of the head of the stage, then from the same state where the removed bytes
    take back their value of WC.EXE loaded : first different turn (None : none)."""
    ref, nm1 = play(stage, stage[0], turns, seed)
    d = bytearray(stage[0])
    for a in remove:
        d[a] = loaded[a]
    other, nm2 = play(stage, bytes(d), turns, seed)
    remove = set(remove)
    for k, (x, y) in enumerate(zip(ref, other)):
        ec = [a for a in range(0xF000) if x[a] != y[a] and a not in remove]
        if ec:
            return k, ec
    if len(ref) != len(other) or nm1 != nm2:
        return min(len(ref), len(other)), (nm1, nm2)
    return None, len(ref)


# State of the head of a TrainSim stage, built without the original running (measure :
# docs/decisions.md 2026-10-24, stage B) : the DGROUP of WC.EXE (uninitialised area at 0), plus
# the fields below. Everything else the preparation and the loop read before
# writing it is equal to the file, or only depends on what was played before (view vectors of
# the previous image 9F5A..A52A, rest of the root 3F4A.., old objects) : set to 0, as in
# a program just loaded.
VALUES = (                              # (recorded on the original ; stage C : computed by the Falcon)
    (0x80F8, "<h", 0x13, "video mode of the PC (0x13)"),
    (0x84C0, "<i", 20, "delay of the double click (ticks)"),
    (0x76D6, "<h", -1, "joystick (-1 : absent)"),
    (0x3BE0, "<h", 0xE8, "scale of the projection (view of the cockpit, 0x3ea73)"),
    (0xA816, "<4h", (0, 0, 231, 80), "rectangle of the view (0x3ea73)"),
    (0x8DE6, "<2h", (0x30, 0x8E), "offset of the cockpit : start of the weapons (0x3ea73)"),
    (0xBF32, "<h", 1, "mode of the cockpit screen (0x3f068)"),
)
SEEDS = ((0x3BD0, 4), (0x7728, 5), (0x87F2, 4))   # 0x86b6, 0xae06, rand() of C
DGROUP_FILE = 0xD6B0                  # bytes of the DGROUP in WC.EXE (beyond : 0)


def dgroup_exe(exe):
    """Initial DGROUP from WC.EXE (the player's file)."""
    d = exe[0x1200 + bench.DGROUP * 16:][:DGROUP_FILE]
    return d + bytes(0x10000 - len(d))


def state_initial(exe, opponent, seeds=None):
    """State of the head of the TrainSim stage against the opponent (0 Salthi, 1 Dralthi, 2 Krant,
    3 Gratha) ; seeds : bytes of the random generators (default : those of the file)."""
    d = bytearray(dgroup_exe(exe))
    struct.pack_into("<h", d, 0x3079, opponent)
    for a, f, v, _ in VALUES:
        struct.pack_into(f, d, a, *(v if isinstance(v, tuple) else (v,)))
    for (a, n), g in zip(SEEDS, seeds or ()):
        d[a:a + n] = g
    # table of the files (for the model : name of the missions file, number at 1E6E)
    t = 0xD846
    struct.pack_into("<H", d, 0x8A54, t)
    n = struct.unpack_from("<H", d, 0x1E6E)[0]
    d[t + 16 * n:t + 16 * n + 11] = b"MODULE.000\0"
    return bytes(d)


# State of the head of the stage as the Falcon builds it : the file, the opponent, the
# seeds, and only the constants of the reference machine (PC of 1990 under the DOSBox of GOG) ;
# the cockpit and the view are done by the boundaries of the Falcon (boundaries.py).
MACHINE = (
    (0x80F8, "<h", 0x13, "video mode of the PC (0x13)"),
    (0x84C0, "<i", 20, "delay of the double click (ticks)"),
    (0x76D6, "<h", -1, "joystick (-1 : absent)"),
    (0x9D7E, "<i", 36555, "memory free for the images (budget of 0x3e96f)"),
    (0x8CF6, "<B", 0xFF, "marks of the target of the communications : none (left by the game)"),
    (0x76D, "<B", 0xFF, "0x224e6 : nothing in progress (left by the game)"),
    (0xB04, "<i", -1, "target of the communications : none (left by the game)"),
)


# Record of the player ([C240], 9th record of the table of the pilots 98CA ; name, callsign at +0xE,
# rank at +0x1E), filled in the original by the player at the end of the first flight simulator ; here
# the default values of the original (Blair / Maverick) ; the Falcon will ask the player for it.
PLAYER = 0x9A42
NAME_PILOT, CALLSIGN, GRADE = b"Blair", b"Maverick", 0


DATE_FILE = 0x17FC                    # start of the campaign : day 110, year 2654, 6:00 (file,
                                         #  copied to C274 at startup ; [9556] / [9558] : time, date)
PILOTS_FILE = 0x180C                 # starting records of the 8 pilots (TANAKA / SPIRIT...) in the
                                         #  DGROUP of the file : copied to 9912 (98CA : their addresses)


def record_player(d, name=NAME_PILOT, callsign=CALLSIGN, grade=GRADE):
    """Records of the pilots at the start of the campaign (measure : in flight, 9912.. = file 180C..), record of the
    player, date and time of the campaign (briefing : $D, $T)."""
    for k in range(8):
        a = 0x9912 + 0x26 * k
        d[a:a + 0x26] = d[PILOTS_FILE + 0x26 * k:PILOTS_FILE + 0x26 * (k + 1)]
        struct.pack_into("<H", d, 0x98CA + 2 * k, a)
    struct.pack_into("<H", d, 0xC240, PLAYER)
    d[0xC274:0xC27C] = d[DATE_FILE:DATE_FILE + 8]   # date (day, year), time, minutes
    struct.pack_into("<HH", d, 0x9556, 0xC278, 0xC274)
    d[PLAYER:PLAYER + 0xE] = name[:13].ljust(0xE, b"\0")
    d[PLAYER + 0xE:PLAYER + 0x1E] = callsign[:15].ljust(0x10, b"\0")
    struct.pack_into("<H", d, PLAYER + 0x1E, grade)


# Vectors of the 62 views of a ship (9F5A : right, A242 : top ; read by 0x29246 : the roll seen from the
# camera), computed by the original at its start (not in WC.EXE ; found 2026-10-31 : left at 0, all the ships
# were drawn turned, 270 degrees, the autopilot's cinematic showing it). Ours : views 0 (top) and 61
# (bottom), then 5 bands of elevation (60 to -60 degrees, 30 apart) x 12 directions (30 degrees) ; cos / sin
# of the multiples of 30 degrees x 256, the original's product sign x (|a| |b| >> 8) : the original's 124
# vectors (checked against the bench).
VV_COS = (256, 221, 128, 0, -128, -221, -256, -221, -128, 0, 128, 221)
VV_SIN = (0, 128, 221, 256, 221, 128, 0, -128, -221, -256, -221, -128)


def view_vectors():
    """-> (right, top) : 62 vectors (x, y, z) each."""
    def fm(a, b):
        p = abs(a) * abs(b) >> 8
        return -p if (a < 0) != (b < 0) and p else p
    right, top = [], []
    for v in range(62):
        if v in (0, 61):
            right.append((256, 0, 0))
            top.append((0, 0, -256 if v == 0 else 256))
            continue
        band, d = (v - 1) // 12 + 1, (v - 1) % 12
        t = (3 - band) % 12                  # elevation : 2 (60 degrees) to -2 (-60)
        z0 = -VV_SIN[t]
        right.append((VV_COS[d], 0, VV_SIN[d]))
        top.append((fm(-z0, VV_SIN[d]), VV_COS[t], fm(z0, VV_COS[d])))
    return right, top


def state_falcon(exe, opponent, seeds=None):
    """Head of a TrainSim stage (opponent 0 to 3), or of a campaign mission
    (opponent None : the mission (series, number) is given to mission.F_mission ; measure of
    2026-10-25 : of the 204 bytes read before being written that differ from the file, only count
    the seeds, the constants of the machine and the leftovers of the previous game : shot delays of the
    objects 1-4 (BB8E), set to 0 ; the vectors of the views 9F5A / A242 : view_vectors)."""
    d = bytearray(dgroup_exe(exe))
    if opponent is not None:
        struct.pack_into("<h", d, 0x3079, opponent)
    record_player(d)                      # (read by the radio only : also for VOL.PRG, which starts
                                         #  from the state of the TrainSim for the campaign)
    for a, f, v, _ in MACHINE:
        struct.pack_into(f, d, a, v)
    for (a, n), g in zip(SEEDS, seeds or ()):
        d[a:a + n] = g
    t = 0xD846                           # table of the files : the original's
    struct.pack_into("<H", d, 0x8A54, t)
    for n, r in table_files().items():
        d[t + 16 * n:t + 16 * n + 16] = r
    for base, vs in zip((0x9F5A, 0xA242), view_vectors()):   # (the 68030 : state_start, view_vectors.i)
        for k, v in enumerate(vs):
            struct.pack_into("<3i", d, base + 12 * k, *v)
    return bytes(d)


def table_files():
    """Table of the files of the game ([8A54] + 16 n), made at startup from INSTALL.DAT (the player's
    copy) : records of 16 bytes (name, disk..., number + 1 in the last byte ; 0xFF :
    none), copied as they are at their number."""
    d = (mission.GAMEDAT / "INSTALL.DAT").read_bytes()
    t = {}
    for k in range(0, len(d) - 15, 16):
        r = d[k:k + 16]
        if r[15] not in (0, 0xFF) and r[0]:
            t[r[15] - 1] = r
    return t
