#!/usr/bin/env python3
# Overlays VROOMM de WC.EXE (Turbo C++) : talons inside l'image (paragraph qui commence par
# int 3Fh) : +0 CD 3F, +2 (word), +4 offset du code inside la zone d'overlays (32 bits), +8 size du
# code, +A size des relocations, +C number de points d'entree ; points d'entree a +0x20, 5
# raw chacun : CD 3F, offset de la function inside le code de l'overlay, 00.
# Code de l'overlay : fname = begin FBOV + 0x10 + offset (verifie par les prologues 55 8B EC).
# Relocations d'un overlay : 'rel' raw after sound code, words = offsets des segments a reloger.
# Ces segments bruts sont des selecteurs : selecteur / 8 = indice inside la table des segments
# (en-head FBOV : +8 offset fname de la table, +C number d'entrees ; 8 raw par entree, +0
# paragraph inside l'image). Un paragraph de stub = call de l'overlay par sound point d'entree.
# Usage : overlays.py [WC.EXE] : lst (segment du stub, offset fname, size, entrees).
#         overlays.py WC.EXE calls ADR : calls lointains de l'overlay qui contient ADR.
import re, struct, sys

def overlays(d):
    F = d.index(b"FBOV", 0x1200)
    img = d[0x1200:F]
    res = []
    for m in re.finditer(re.escape(b"\xcd\x3f"), img):
        a = m.start()
        if a % 16:
            continue
        off, size, rel, n = struct.unpack("<IHHH", img[a + 4:a + 14])
        if size == 0 or F + 0x10 + off + size > len(d) or img[a + 0x20:a + 0x22] != b"\xcd\x3f":
            continue  # wrong stub (points d'entree d'un other stub)
        entrees = []
        for k in range(n):
            e = a + 0x20 + 5 * k
            if img[e:e + 2] != b"\xcd\x3f":
                break
            entrees.append(struct.unpack("<H", img[e + 2:e + 4])[0])
        res.append(dict(seg=a // 16, fname=F + 0x10 + off, size=size, rel=rel, entrees=entrees))
    return res

def find(ovs, file_addr):
    for o in ovs:
        if o["fname"] <= file_addr < o["fname"] + o["size"]:
            return o
    return None

def segments(d):
    F = d.index(b"FBOV", 0x1200)
    table, n = struct.unpack("<II", d[F + 8:F + 16])
    return [struct.unpack("<H", d[table + 8 * i:table + 8 * i + 2])[0] for i in range(n)]

def target(d, sel, off, ovs=None, segs=None):
    # offset fname de l'call lointain sel:off written inside le code d'un overlay
    ovs = ovs or overlays(d)
    p = (segs or segments(d))[sel // 8]
    for o in ovs:
        if o["seg"] == p:
            return o["fname"] + o["entrees"][(off - 0x20) // 5]
    return 0x1200 + p * 16 + off

def calls(d, o):
    # [(offset fname de l'instruction, sel, off, target)] des lcall reloges de l'overlay o
    ovs, segs = overlays(d), segments(d)
    c = d[o["fname"]:o["fname"] + o["size"]]
    over = o["fname"] + o["size"]
    res = []
    for x in sorted(struct.unpack(f"<{o['rel'] // 2}H", d[over:over + o["rel"]])):
        if x >= 3 and c[x - 3] == 0x9A:
            off, sel = struct.unpack("<HH", c[x - 2:x + 2])
            res.append((o["fname"] + x - 3, sel, off, target(d, sel, off, ovs, segs)))
    return res

if __name__ == "__main__":
    d = open(sys.argv[1] if len(sys.argv) > 1 else "orig/gog/WC.EXE", "rb").read()
    if len(sys.argv) > 3 and sys.argv[2] == "calls":
        for a, sel, off, c in calls(d, find(overlays(d), int(sys.argv[3], 16))):
            print(f"{a:06x}  lcall {sel:#x}:{off:#x} -> {c:06x}")
        sys.exit()
    ovs = overlays(d)
    for o in ovs:
        begin = d[o["fname"]:o["fname"] + 3].hex()
        print(f"seg {o['seg']:04x} fname {o['fname']:06x} code {o['size']:5d} rel {o['rel']:4d} "
              f"entrees {len(o['entrees']):3d} begin {begin}")
    print(len(ovs), "overlays,", sum(o["size"] for o in ovs), "raw de code")
