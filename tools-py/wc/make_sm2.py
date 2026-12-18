#!/usr/bin/env python3
# Data of the Secret Missions 2 taken from the player's SM2.EXE (never distributed) : build/data/sm2.bin, read at
# the start from WCDATA\SM2.DAT (src/datafiles.i : sm2_data ; convert.i : cv_sm2, from the same list, SPEC, which
# make_convtab.py writes as cv_sm2_spec). Pieces of SM2.EXE's DGROUP in 68000 order, in this order :
#   SM2_PILOTS : the records of Doomsday then Jazz (its 18B6), as in 9912 : name, callsign (+ 0xE), the words at
#                + 0x1C and + 0x24 in the file's order, rank, missions, kills (+ 0x1E) ; over pilots 5 and 2 (mission_end.i) ;
#   SM2_PLACES, SM2_POINTS : the Dralthi's points of departure 33 to 39 (weapons screen 674C, firing 65D2 : x, y ; x, y, z) ;
#   SM2_DAMAGE : its damage in the hangar (23AC : image, x, y) ;
#   SM2_CLASSES : SM2.EXE's ship records (its 4CAC) where they differ from WC.EXE's, as a list of changes of the DGROUP
#                 (address in WC.EXE's DGROUP, length, data ; even ; 0, 0 : dralthi.i, pt_set) ; points of
#                 departure 33 to 39 renumbered DRAL_MOUNT + 0 to 6 ; and the name of class 14 (its 6873) ;
#   SM2_CK5 : cockpit 5's entries of the tables per cockpit, a list too, at the places of cockpit 4's (dral_tables).
# Each piece : (source in SM2.EXE's DGROUP, destination for a list entry or 0, count, pattern) : the pattern's fields
# repeated count times, 1 a byte, 2 a word, 4 a long, MOUNT a word that is a point of departure.
# Usage : make_sm2.py [OUTPUT]
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import state68  # noqa: E402

SM2_EXE = ROOT / "orig/gog/SM2.EXE"
DGROUP = 0x1200 + 16 * 0x11E8           # file offset of SM2.EXE's DGROUP
MOUNT = 0x82                            # (a word ; 33 to 39 -> DRAL_MOUNT + 0 to 6)
DRAL_MOUNT = 0x40
WC_CLASSES, SM2_CLASSES, TCLASS = 0x49DC, 0x4CAC, 0x6F
END = "end"                             # the end of a list : 0, 0


def class_pattern(off, n):
    """The fields of a ship record from off, n bytes."""
    p, o = [], off
    while o < off + n:
        if o in state68.CLASS_LONGS:
            p.append(4)
        elif o in state68.CLASS_WORDS:
            p.append(MOUNT if o >= 0x29 and (o - 0x2B) % 5 == 0 else 2)
        else:
            p.append(1)
        o += p[-1] & 0xF
    assert o == off + n, (hex(off), n)
    return p


CLASSES = ((3, 0x20, 6), (10, 0xC, 4), (10, 0x29, 4), (10, 0x2E, 4), (10, 0x33, 14), (10, 0x42, 9), (10, 0x5B, 2),
           (10, 0x5F, 8), (13, 0x20, 6), (14, 0x2, 22), (14, 0x1C, 17), (14, 0x2E, 4), (14, 0x33, 4), (14, 0x38, 4),
           (14, 0x3D, 9), (14, 0x5B, 12), (19, 0x4, 6), (19, 0x26, 7), (19, 0x2E, 4), (19, 0x33, 4), (19, 0x38, 4),
           (19, 0x3D, 4), (19, 0x42, 4), (19, 0x47, 4), (19, 0x4C, 4), (19, 0x5B, 12))
# cockpit 5 : (cockpit 4's entry in WC.EXE's DGROUP, cockpit 5's in SM2.EXE's, count, pattern)
CK5 = ((0x463C, 0x4736, 8, [2] * 6 + [1] * 4),     # gauges
       (0x43A2, 0x4400, 7, [2]), (0x43E8, 0x4454, 7, [2]),   # lights : x, y
       (0x4412, 0x4485, 7, [1]), (0x4435, 0x44AF, 7, [1]),   # their images, off, on
       (0x46CC, 0x47CA, 2, [2]), (0x46E0, 0x47E2, 2, [2]), (0x46F4, 0x47FA, 2, [2]), (0x4708, 0x4812, 2, [2]),  # fields
       (0x472C, 0x483E, 4, [2]), (0x4754, 0x486E, 4, [2]),   # left, right screens
       (0x478C, 0x48B2, 6, [2]), (0x47B8, 0x48E6, 4, [2]),   # radar, additional screen
       (0x47D0, 0x4902, 4, [1]),                             # its middle (PC words, as the original reads them)
       (0x790, 0x698, 2, [2]), (0x7F8, 0x710, 8, [2]), (0x64DE, 0x6800, 2, [2]))  # top of the view, cracks, weapons

SPEC = ([("SM2_PILOTS", 0x18B6, 0, 2, [1] * 30 + [2] * 3 + [1] * 2),
         ("SM2_PLACES", 0x674C + 4 * 33, 0, 14, [2]),
         ("SM2_POINTS", 0x65D2 + 6 * 33, 0, 21, [2]),
         ("SM2_DAMAGE", 0x23AC, 0, 32, [1, 2, 2])]
        + [("SM2_CLASSES" if k == 0 else None, SM2_CLASSES + TCLASS * c + o, WC_CLASSES + TCLASS * c + o, 1,
            class_pattern(o, n)) for k, (c, o, n) in enumerate(CLASSES)]
        + [(None, 0x6873, 0x6551, 7, [1]), END]
        + [("SM2_CK5" if k == 0 else None, s, d, n, p) for k, (d, s, n, p) in enumerate(CK5)] + [END])


def sm2_data(exe):
    """-> (the bytes of SM2.DAT, {label : offset})"""
    dg = exe[DGROUP:DGROUP + 0x10000]
    out, labels = bytearray(), {}
    for e in SPEC:
        if e == END:
            out += b"\0\0\0\0"
            continue
        lab, src, dest, n, pat = e
        if lab:
            labels[lab] = len(out)
        size = n * sum(f & 0xF for f in pat)
        if dest:
            out += struct.pack(">HH", dest, size)
        o = src
        for _ in range(n):
            for f in pat:
                w = f & 0xF
                v = dg[o:o + w][::-1]
                if f == MOUNT:
                    m = struct.unpack(">H", v)[0]
                    assert not 56 <= m <= 62
                    if 33 <= m <= 39:
                        v = struct.pack(">H", m - 33 + DRAL_MOUNT)
                out += v
                o += w
        if dest and len(out) & 1:
            out.append(0)
    return bytes(out), labels


def spec_asm():
    """cv_sm2_spec for convert.i : per piece dc.w source, destination, count ; dc.b fields, pattern ; even.
    A list's end : source $FFFF ; the end : 0."""
    L = ["cv_sm2_spec:"]
    for e in SPEC:
        if e == END:
            L.append("\tdc.w\t$ffff")
            continue
        _, src, dest, n, pat = e
        L.append(f"\tdc.w\t${src:x},${dest:x},{n}")
        L.append(f"\tdc.b\t{len(pat)}," + ",".join(f"${f:x}" for f in pat))
        L.append("\teven")
    L.append("\tdc.w\t0")
    return L


def main():
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/data/sm2.bin"
    d, labels = sm2_data(SM2_EXE.read_bytes())
    output.write_bytes(d)
    print(f"{output.relative_to(ROOT)} : {len(d)} bytes, " + ", ".join(f"{k} {v}" for k, v in labels.items()))


if __name__ == "__main__":
    main()
