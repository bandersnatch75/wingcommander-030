#!/usr/bin/env python3
# Qui ecrit quoi pendant un pas du vol : banc (banc.py) mene jusqu'au combat par un script, puis
# point d'arret sur les ecritures dans des zones de DGROUP pendant N pas ; chaque instruction
# fautive est retrouvee dans WC.EXE (residente : adresse ; overlay : recherche de ses octets) et
# rattachee a sa fonction (premier 55 8B EC qui precede).
# Usage : ecrivains.py SCRIPT [N] [ZONE...]   (ZONE = nom:debut:taille en hexa, DGROUP)
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import banc
import numpy as np
from unicorn import UC_HOOK_MEM_WRITE

ZONES = {"position": (0xA9C2, 0x300), "vitesse": (0xCAE2, 0x300), "axe_droite": (0xAEB6, 0x300),
         "axe_haut": (0xB1B6, 0x300), "axe_avant": (0xB4B6, 0x300)}
EXE = (banc.RACINE / "orig/gog/WC.EXE").read_bytes()


OVL = np.frombuffer(EXE, np.uint8)[0x20BC0:]


def fichier(b, lin):
    """Offset dans WC.EXE de l'instruction en lin (memoire du banc). Overlays : comparaison
    approchee de 48 octets (les appels lointains y sont reloges au chargement) ; meilleure
    position si au moins 44 octets egaux et unique."""
    img = lin - b.base * 16
    if 0 <= img < 0x20BC0 - 0x1200:
        return img + 0x1200
    w = np.frombuffer(bytes(b.mu.mem_read(lin - 16, 48)), np.uint8)
    fen = np.lib.stride_tricks.sliding_window_view(OVL, 48)
    egaux = (fen == w).sum(axis=1)
    k = int(egaux.argmax())
    if egaux[k] < 44 or (egaux == egaux[k]).sum() > 1:
        return None
    return 0x20BC0 + k + 16


def fonction(off):
    if off is None:
        return None
    k = EXE.rfind(b"\x55\x8b\xec", 0, off + 1)
    return k


def main():
    script = Path(sys.argv[1]).read_text()
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 3
    zones = dict(ZONES)
    for z in sys.argv[3:]:
        nom, d, t = z.split(":")
        zones[nom] = (int(d, 16), int(t, 16))
    b = banc.Banc()
    b.jouer(script)
    ds = (b.base + banc.DGROUP) * 16
    vus = defaultdict(Counter)

    def ecrit(mu, acces, adresse, taille, valeur, _):
        a = adresse - ds
        for nom, (d, t) in zones.items():
            if d <= a < d + t:
                lin = b.r('cs') * 16 + b.r('ip')
                vus[nom][(lin, (a - d) // 12)] += 1
    b.mu.hook_add(UC_HOOK_MEM_WRITE, ecrit, None, ds, ds + 0xFFFF)
    p0 = b.pas
    while b.pas < p0 + n:
        b.tick()
    cache = {}
    for nom, c in vus.items():
        par_f = defaultdict(set)
        for (lin, obj), k in c.items():
            if lin not in cache:
                off = fichier(b, lin)
                cache[lin] = (off, fonction(off))
            off, f = cache[lin]
            par_f[(f, off)].add(obj)
        print(nom)
        for (f, off), objs in sorted(par_f.items(), key=lambda x: (x[0][0] or 0, x[0][1] or 0)):
            f_ = f"{f:06x}" if f is not None else "?"
            o_ = f"{off:06x}" if off is not None else "?"
            print(f"  fonction {f_}  instruction {o_}  objets {sorted(objs)[:12]}")


if __name__ == "__main__":
    main()
