#!/usr/bin/env python3
# Appels lointains (9A off seg) vers une adresse de WC.EXE (offset fichier), dans l'image et dans
# les overlays (segments non reloges : adresse lineaire = seg*16 + off = fichier - 0x1200) ; une
# fonction d'overlay s'appelle par son talon (seg du talon, offset du point d'entree).
# Usage : appels.py ADRESSE_FICHIER...
import re, struct, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from overlays import overlays, trouver

def appels_vers(d, ovs, cible):
    lin = cible - 0x1200
    cibles = set()
    o = trouver(ovs, cible)
    if o:  # fonction d'overlay : appelee par son talon
        rel = cible - o["fichier"]
        cibles |= {(o["seg"], 0x20 + 5 * k) for k, e in enumerate(o["entrees"]) if e == rel}
    res = []
    for m in re.finditer(re.escape(b"\x9a"), d):
        a = m.start()
        off, seg = struct.unpack("<HH", d[a + 1:a + 5])
        if (not o and seg < 0x2000 and seg * 16 + off == lin) or (seg, off) in cibles:
            oa = trouver(ovs, a)
            res.append((a, f"ovl {oa['seg']:04x}" if oa else "resident"))
    return res

if __name__ == "__main__":
    d = open("orig/gog/WC.EXE", "rb").read()
    ovs = overlays(d)
    for c in sys.argv[1:]:
        r = appels_vers(d, ovs, int(c, 0))
        print(c, ":", ", ".join(f"{a:06x} ({w})" for a, w in r) or "aucun appel lointain")
