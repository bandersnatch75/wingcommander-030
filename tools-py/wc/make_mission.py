#!/usr/bin/env python3
# Data of the preparation of a mission (TrainSim, campaign) for the 68030 (src/mission.i), taken from the
# player's copy (never distributed) : build/data/mission.bin.
#   +0 : 15 longs, offsets of the parts : missions, cockpits, sizes of the blocks, scenery,
#     radio texts, briefings, debriefings, eulogies, pilots of the bar, conversations of the bar (3), office,
#     medal, cinematics ;
#   missions : count (word), then per mission : series, number (words), 6 blocks (destination,
#     size : words ; bytes, even) = what 0x3601a copies from MODULE.000 into the DGROUP ;
#   cockpits : count, then per cockpit : ship_class, destination (E464), size (bytes), words :
#     table of the views (file ship_class + 0x11 : PCSHIP.V04, PCSHIP.V00 ; block 6) ; then the ejection
#     pod (ship_class 0x108 : COCKPIT.VGA, block 8) ; the table of the series of the campaign (key 0x200 :
#     CAMP.000 block 1, at DFCE, already in 68000 order) ;
#   sizes : count, then (file, block : words ; size : long) of the images of the lists (2D22, 27BF)
#     2D22 (budget of 0x3e96f) ;
#   scenery : scenery objects of the series (CAMP.000, block 0 : 13 x 4 x (image, yaw, pitch, roll)) ;
#   radio texts : COMMUNIC.DAT as it is (14 speakers x 11 texts of 80 bytes : 0x3107a) ;
#   briefings (missions of the campaign, briefing.py) : count, then per mission : series, number,
#     number of lines, size of the strings (bytes) ; lines (14 bytes : scene, speaker, c, 0,
#     duration in ticks of 60 Hz, offsets of the text, of the phonetics, of the animation and of the condition
#     : words) ; strings (0 at the end of each one, even size) ;
#   debriefings of the commander : same format (BRIEFING.000, part 2 ; conditions : briefing.condition) ;
#   eulogies of the funeral (BRIEFING.000 block 0, funeral.lists) : same format, "series" 0 and
#   "number" i : the list whose offsets the header of the block gives at 8 i and 8 i + 4.
#   pilots of the bar (bar.py): CAMP.000 block 2 as it is (8 bytes a series, 2 a mission) ;
#   conversations of the bar (bar.talk): Shotglass, pilot 1, pilot 2 (BRIEFING.000 parts 4, 8, 6) :
#   the briefings' format ; the colonel's office (briefing.office : BRIEFING.000 block 1) : the same, one list
#   ("series" 0, "number" 0) ; the medal ceremony (briefing.medal : BRIEFING.000 block 2) : the same ; the
#   cinematics (briefing.cinematic : MIDGAME.V0c block 5 + v) : 8 lists ("series" c 0 to 3, "number" v 0, 1).
# The blocks are in 68000 order (map of the state, state68.py), at their place in the DGROUP.
# Usage : make_mission.py [OUTPUT]
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bar  # noqa: E402
import state68  # noqa: E402
import start_state  # noqa: E402
import boundaries  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import briefing  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
# missions of the 13 series of the campaign (table of the series, CAMP.000 block 1 : byte +2 of each record ;
# checked by main)
SERIES_MISSIONS = (2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4)
# missions (series, number) : the TrainSim (series 0 : the 4 opponents), the campaign (series 1 to 13)
MISSIONS = [(0, b) for b in range(4)] + [(a + 1, b) for a, n in enumerate(SERIES_MISSIONS) for b in range(n)]
COCKPITS = (4, 0, 1, 2, 3)               # classes : TrainSim (PCSHIP.V04), Hornet, Rapier, Scimitar, Raptor
                                         #  (PCSHIP.V00 to V03)
CAPSULE = 0x108                          # ejection pod : COCKPIT.VGA (file 8), block 8 (0x3b960)
EULOGIES = 7                               # lists of the eulogies of the funeral (BRIEFING.000 block 0)
OFFICE = "office"                        # lines of the colonel's office (0x35e33 : BRIEFING.000 block 1)
MEDAL = "medal"                          # lines of the medal ceremony (0x33511 : BRIEFING.000 block 2)
CINE = "cine"                            # lines of the cinematics (0x4847b : MIDGAME.V0c block 5 + v)
TABLE_SERIES = 0x200                     # table of the series of the campaign : CAMP.000 block 1 (at DFCE, 9A88)


def cuts(a, b):
    """Mission b of series a : the part of each of the 6 blocks of the missions file (offset, length,
    destination in the DGROUP), as 0x3601a copies them."""
    return (((4 * a + b) * 0x18, 0x18, 0x955C), ((64 * a + 16 * b) * 0x4D, 0x4D0, 0x687C),
            ((a << 12) + (b << 10), 0x400, 0x9156), ((128 * a + 32 * b) * 0x2A, 0x540, 0x6E80),
            ((4 * a + b) * 0x28, 0x28, 0x959C), (a * 0x28, 0x28, 0x9574))


def converted(dest, byte_data):
    """Bytes placed at dest in a DGROUP, in 68000 order."""
    d = bytearray(0x10000)
    d[dest:dest + len(byte_data)] = byte_data
    return state68.convert(bytes(d))[dest:dest + len(byte_data)]


def block(dest, byte_data):
    o = converted(dest, byte_data)
    return struct.pack(">HH", dest, len(o)) + o + (b"\0" if len(o) & 1 else b"")


def main():
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/data/mission.bin"
    exe = (ROOT / "orig/gog/WC.EXE").read_bytes()
    m = ia.Mem(start_state.state_falcon(exe, 0), None)
    name = mission.fname(m, m.w(0x1E6E + 2 * m.w(0x9D90)))
    t = mission.block("CAMP.000", 1)
    assert tuple(t[0x5A * a + 2] for a in range(len(t) // 0x5A)) == SERIES_MISSIONS, "table of the series"
    missions = struct.pack(">H", len(MISSIONS))
    for a, b in MISSIONS:                # (same cut as 0x3601a)
        missions += struct.pack(">HH", a, b)
        for k, (off, n, dest) in enumerate(cuts(a, b)):
            missions += block(dest, mission.block(name, k)[off:off + n])
    cockpit = struct.pack(">H", len(COCKPITS) + 2)
    t = mission.block("CAMP.000", 1)      # table of the series of the campaign (already converted)
    cockpit += struct.pack(">HHH", TABLE_SERIES, mission.TABLE_SERIES, len(t)) + converted(mission.TABLE_SERIES, t)
    for cls in COCKPITS + (CAPSULE,):    # (tables of the views : words)
        if cls == CAPSULE:
            views = mission.block(mission.fname(m, 8), 8)
        else:
            views = mission.block(mission.fname(m, cls + 0x11), 6)
        words = struct.unpack(f"<{len(views) // 2}H", views)
        cockpit += struct.pack(">HHH", cls, 0xE464, len(views)) + struct.pack(f">{len(words)}H", *words)
    t = mission.block("CAMP.000", 0)      # scenery objects of the series (f_3eeda : 4 x 4 words)
    scenery = struct.pack(f">{len(t) // 2}h", *struct.unpack(f"<{len(t) // 2}h", t))
    sizes, n, seen = b"", 0, set()
    for si in (0x2D22, 0x27BF):          # (the lists of a mission's images, of the attract demo's)
        while m.w(si):
            f, b = m.w(si + 2), m.w(si + 4)
            if (f, b) not in seen:
                seen.add((f, b))
                sizes += struct.pack(">HHi", f, b, boundaries.size_block(m, f, b))
                n += 1
            si += 6
    sizes = struct.pack(">H", n) + sizes
    radio = (mission.GAMEDAT / "COMMUNIC.DAT").read_bytes()
    camp = [x for x in MISSIONS if x[0] > 0]
    def replies(part):
        keys = camp if part not in (None, OFFICE, MEDAL, CINE) else [(0, i) for i in range(EULOGIES if part is None else 1)]
        if part == CINE:
            keys = [(c, v) for c in range(4) for v in range(2)]
        out = struct.pack(">H", len(keys))
        for a, b in keys:
            if part == OFFICE:
                reps = briefing.office_replies()
            elif part == MEDAL:
                reps = briefing.medal_replies()
            elif part == CINE:
                reps = briefing.replies_block(mission.block("MIDGAME.V%02d" % a, 5 + b), 0, 4)
            elif part is None:
                reps = briefing.replies_block(mission.block(briefing.FILE, 0), 8 * b, 8 * b + 4)
            else:
                reps = briefing.replies(a, b, part)
            pool, recs = b"", b""
            for r in reps:
                o = []
                for t in r[4:8]:
                    o.append(len(pool))
                    pool += t + b"\0"
                recs += struct.pack(">BBBBH4H", r[0], r[1], r[2], 0, r[3], *o)
            pool += b"\0" * (len(pool) & 1)
            out += struct.pack(">HHHH", a, b, len(reps), len(pool)) + recs + pool
        return out
    parts = [missions, cockpit, sizes, scenery, radio, replies(briefing.BRIEFING),
             replies(briefing.DEBRIEFING), replies(None), mission.block("CAMP.000", 2)] + \
        [replies(p) for p in bar.TALK_PARTS] + [replies(OFFICE), replies(MEDAL), replies(CINE)]
    head = 4 * len(parts)
    offs, o = [], head
    for x in parts:
        offs.append(o)
        o += len(x) + (len(x) & 1)
    data = struct.pack(f">{len(parts)}I", *offs) + b"".join(x + b"\0" * (len(x) & 1) for x in parts)
    output.write_bytes(data)
    print(f"{output.relative_to(ROOT)} : {len(data)} bytes "
          f"({name} : {len(MISSIONS)} missions, {len(COCKPITS)} cockpits, {n} sizes)")

if __name__ == "__main__":
    main()
