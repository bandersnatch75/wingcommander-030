#!/usr/bin/env python3
# Arbre des appels d'un pas du vol de l'original (banc.py) : entrees de fonctions (55 8B EC)
# executees pendant un pas, imbriquees selon le pointeur de pile ; offsets dans WC.EXE (overlays
# retrouves par leurs octets, voir ecrivains.py). Usage : appels_pas.py SCRIPT [PROFONDEUR]
import sys
from collections import OrderedDict
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import banc
from ecrivains import fichier
from unicorn import UC_HOOK_CODE


def main():
    b = banc.Banc()
    b.jouer(Path(sys.argv[1]).read_text())
    prof_max = int(sys.argv[2]) if len(sys.argv) > 2 else 3
    p0 = b.pas                  # pas trace : le suivant, depuis l'entree de la mise a jour
    pile, arbre, cache = [], OrderedDict(), {}
    actif = [True]

    def code(mu, adresse, taille, _):
        if b.pas != p0 + 1 or not actif[0]:
            return
        if mu.mem_read(adresse, 3) != b"\x55\x8b\xec":
            return
        sp = b.r('ss') * 16 + b.r('sp')
        while pile and pile[-1][0] <= sp:
            pile.pop()
        if adresse not in cache:
            off = fichier(b, adresse)
            cache[adresse] = f"{off:06x}" if off is not None else f"?{adresse:05x}"
        chemin = tuple(x[1] for x in pile) + (cache[adresse],)
        arbre[chemin] = arbre.get(chemin, 0) + 1
        pile.append((sp, cache[adresse]))
    h = b.mu.hook_add(UC_HOOK_CODE, code)
    while b.pas <= p0 + 1:
        b.tick()
    b.mu.hook_del(h)
    for chemin, n in arbre.items():
        if len(chemin) <= prof_max:
            print("  " * (len(chemin) - 1) + chemin[-1] + (f"  x{n}" if n > 1 else ""))


if __name__ == "__main__":
    main()
