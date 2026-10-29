#!/usr/bin/env python3
# Calls lointains (9A off seg) to une address de WC.EXE (offset fname), inside l'image et inside
# les overlays (segments non reloges : address lineaire = seg*16 + off = fname - 0x1200) ; une
# function d'overlay s'appelle par sound stub (seg du stub, offset du point d'entree).
# Usage : calls.py ADRESSE_FICHIER...
import re, struct, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from overlays import overlays, find

def calls_to(d, ovs, target):
    lin = target - 0x1200
    targets = set()
    o = find(ovs, target)
    if o:  # function d'overlay : appelee par sound stub
        rel = target - o["fname"]
        targets |= {(o["seg"], 0x20 + 5 * k) for k, e in enumerate(o["entrees"]) if e == rel}
    res = []
    for m in re.finditer(re.escape(b"\x9a"), d):
        a = m.start()
        off, seg = struct.unpack("<HH", d[a + 1:a + 5])
        if (not o and seg < 0x2000 and seg * 16 + off == lin) or (seg, off) in targets:
            oa = find(ovs, a)
            res.append((a, f"ovl {oa['seg']:04x}" if oa else "resident"))
    return res

if __name__ == "__main__":
    d = open("orig/gog/WC.EXE", "rb").read()
    ovs = overlays(d)
    for c in sys.argv[1:]:
        r = calls_to(d, ovs, int(c, 0))
        print(c, ":", ", ".join(f"{a:06x} ({w})" for a, w in r) or "aucun call lointain")
