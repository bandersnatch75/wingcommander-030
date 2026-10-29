#!/usr/bin/env python3
# Donnees de la preparation d'une mission (TrainSim, campagne) pour le 68030 (src/mission.i), tirees de la
# copy du player (jamais diffusees) : build/data/mission.bin.
#   +0 : 12 words longs, decalages des parties : missions, cockpits, sizes des blocks, scenery,
#     textes radio, briefings, debriefings, eloges, pilots du bar, conversations du bar (3) ;
#   missions : number (word), puis par mission : series, number (words), 6 blocks (destination,
#     size : words ; raw, pairs) = ce que 0x3601a copy de MODULE.000 inside le DGROUP ;
#   cockpits : number, puis par cockpit : ship_class, destination (E464), size (raw), words :
#     table des views (fname ship_class + 0x11 : PCSHIP.V04, PCSHIP.V00 ; block 6) ; puis la capsule
#     d'ejection (ship_class 0x108 : COCKPIT.VGA, block 8) ; la table des series de la campagne (key 0x200 :
#     CAMP.000 block 1, en DFCE, deja inside l'order du 68000) ;
#   sizes : number, puis (fname, block : words ; size : word long) des images de la lst
#     2D22 (budget de 0x3e96f) ;
#   scenery : objects de scenery des series (CAMP.000, block 0 : 13 x 4 x (image, yaw, pitch, roll)) ;
#   textes radio : COMMUNIC.DAT tel quel (14 parleurs x 11 textes de 80 raw : 0x3107a) ;
#   briefings (missions de la campagne, briefing.py) : number, puis par mission : series, number,
#     number de replies, size des chaines (raw) ; replies (14 raw : scene, parleur, c, 0,
#     duration en ticks de 60 Hz, decalages du wctext, de la phonetique, de l'animation et de la condition
#     : words) ; chaines (0 a la over de chacune, size paire) ;
#   debriefings du commandant : meme format (BRIEFING.000, part 2 ; conditions : briefing.condition) ;
#   eloges des funeral (BRIEFING.000 block 0, funeral.lists) : meme format, "series" 0 et
#   "number" i : la lst dont l'en-head du block donne les decalages en 8 i et 8 i + 4.
#   pilots of the bar (bar.py): CAMP.000 block 2 as it is (8 bytes a series, 2 a mission) ;
#   conversations of the bar (bar.talk): Shotglass, pilot 1, pilot 2 (BRIEFING.000 parts 4, 8, 6) :
#   the briefings' format.
# Les blocks sont inside l'order du 68000 (navmap de l'state, state68.py), a leur place inside le DGROUP.
# Usage : make_mission.py [LEAVE]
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
# missions (series, number) : le TrainSim (series 0 : les 4 adversaires), la campagne (series 1 : Enyo 1 et 2)
MISSIONS = [(0, b) for b in range(4)] + [(1, 0), (1, 1)]
COCKPITS = (4, 0)                        # classes : TrainSim (PCSHIP.V04), Hornet (PCSHIP.V00)
CAPSULE = 0x108                          # capsule d'ejection : COCKPIT.VGA (fname 8), block 8 (0x3b960)
EULOGIES = 7                               # lists des eloges des funeral (BRIEFING.000 block 0)
TABLE_SERIES = 0x200                     # table des series de la campagne : CAMP.000 block 1 (en DFCE, 9A88)


def converted(dest, byte_data):
    """Octets places en dest inside un DGROUP, inside l'order du 68000."""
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
    missions = struct.pack(">H", len(MISSIONS))
    for a, b in MISSIONS:                # (meme cut que 0x3601a)
        missions += struct.pack(">HH", a, b)
        for k, (off, n, dest) in enumerate((
                ((4 * a + b) * 0x18, 0x18, 0x955C), ((64 * a + 16 * b) * 0x4D, 0x4D0, 0x687C),
                ((a << 12) + (b << 10), 0x400, 0x9156), ((128 * a + 32 * b) * 0x2A, 0x540, 0x6E80),
                ((4 * a + b) * 0x28, 0x28, 0x959C), (a * 0x28, 0x28, 0x9574))):
            missions += block(dest, mission.block(name, k)[off:off + n])
    cockpit = struct.pack(">H", len(COCKPITS) + 2)
    t = mission.block("CAMP.000", 1)      # table des series de la campagne (deja convertie)
    cockpit += struct.pack(">HHH", TABLE_SERIES, mission.TABLE_SERIES, len(t)) + converted(mission.TABLE_SERIES, t)
    for cls in COCKPITS + (CAPSULE,):    # (tables des views : des words)
        if cls == CAPSULE:
            views = mission.block(mission.fname(m, 8), 8)
        else:
            views = mission.block(mission.fname(m, cls + 0x11), 6)
        words = struct.unpack(f"<{len(views) // 2}H", views)
        cockpit += struct.pack(">HHH", cls, 0xE464, len(views)) + struct.pack(f">{len(words)}H", *words)
    t = mission.block("CAMP.000", 0)      # objects de scenery des series (f_3eeda : 4 x 4 words)
    scenery = struct.pack(f">{len(t) // 2}h", *struct.unpack(f"<{len(t) // 2}h", t))
    sizes, n = b"", 0
    si = 0x2D22
    while m.w(si):
        f, b = m.w(si + 2), m.w(si + 4)
        sizes += struct.pack(">HHi", f, b, boundaries.size_block(m, f, b))
        n += 1
        si += 6
    sizes = struct.pack(">H", n) + sizes
    radio = (mission.GAMEDAT / "COMMUNIC.DAT").read_bytes()
    camp = [x for x in MISSIONS if x[0] > 0]
    def replies(part):
        keys = camp if part is not None else [(0, i) for i in range(EULOGIES)]
        out = struct.pack(">H", len(keys))
        for a, b in keys:
            if part is None:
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
        [replies(p) for p in bar.TALK_PARTS]
    head = 4 * len(parts)
    offs, o = [], head
    for x in parts:
        offs.append(o)
        o += len(x) + (len(x) & 1)
    data = struct.pack(f">{len(parts)}I", *offs) + b"".join(x + b"\0" * (len(x) & 1) for x in parts)
    output.write_bytes(data)
    print(f"{output.relative_to(ROOT)} : {len(data)} raw "
          f"({name} : {len(MISSIONS)} missions, {len(COCKPITS)} cockpits, {n} sizes)")

if __name__ == "__main__":
    main()
