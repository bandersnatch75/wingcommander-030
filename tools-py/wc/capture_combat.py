#!/usr/bin/env python3
# Etats de combat reels pour les tests du portage 68030 (test_ia68.py) : parties du TrainSim dans
# le banc contre les quatre adversaires, le joueur visant et tirant, plus longues que celles de
# test_objet68.py (victoires, nouvelles vagues, explosions) ; une partie sur deux avec un choc de
# vaisseaux force tous les 60 pas (comme verif_ia.py -c).
#   capture_combat.py [PAR_PARTIE [PAS_MAX]] -> build/data/etats_combat.npz (DGROUP ; jamais diffuse)
# (pas captures au hasard entre 20 et PAS_MAX, 240 avec les chocs : le joueur y meurt vite ; deux
# parties par adversaire et par mode, de graines differentes)
import random
import struct
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import banc
import ia
import verif_ia

RACINE = Path(__file__).resolve().parents[2]
SORTIE = RACINE / "build/data/etats_combat.npz"


def partie(nom, x, y, par_partie, pas_max, choc, graine):
    b = banc.Banc()
    b.jouer((banc.RACINE / "tools-py/wc/scripts/simulateur.txt").read_text()
            .replace("clic 72 45", "clic %d %d" % (x, y)))
    ds = (b.base + banc.DGROUP) * 16
    rnd = random.Random(graine)
    p0, t0 = b.pas, b.ticks
    pas_capture = sorted(rnd.sample(range(20, pas_max), par_partie))
    etats, dernier, dernier_choc = [], None, None
    while pas_capture and b.ticks < t0 + 8 * pas_max and b.fini is None:
        d = b.dgroup()
        if b.pas - p0 >= pas_capture[0] and dernier != b.pas:
            etats.append(np.frombuffer(bytes(d), np.uint8))
            pas_capture.pop(0)
            dernier = b.pas
        if choc and b.pas % 60 == 30 and dernier_choc != b.pas:
            dernier_choc = b.pas
            t1 = struct.unpack_from("<h", d, ia.TYPE + 2)[0]
            if t1 >= 12:
                r = (struct.unpack_from("<h", d, ia.RAYON)[0]
                     + struct.unpack_from("<h", d, ia.RAYON + 2)[0]) >> 2
                p = list(struct.unpack_from("<3i", d, ia.POS))
                p[0] += r << 8
                b.mu.mem_write(ds + ia.POS + 12, struct.pack("<3i", *p))
        ex, ey, cx, cy = (struct.unpack_from("<h", d, a)[0]
                          for a in (ia.ECRAN_X + 2, 0xAD44 + 2, 0x3BE4, 0x3BE6))
        if ex != -0x7FFF and 0 <= ex + cx < 320 and 0 <= ey + cy < 200:
            b.souris[0], b.souris[1], b.souris[2] = ex + cx, ey + cy, 1
        else:
            b.souris[2] = 0
            if b.ticks % 20 == 0:
                b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        if b.ticks % 41 == 0:
            b.appuyer(rnd.choice(["haut", "bas", "gauche", "droite", "+", "-", "tab"]),
                      rnd.randint(4, 30))
        b.tick()
    print(f"{nom}{' (chocs)' if choc else ''} : {len(etats)} etats, {b.pas - p0} pas", flush=True)
    return etats


def main():
    par_partie = int(sys.argv[1]) if len(sys.argv) > 1 else 10
    pas_max = int(sys.argv[2]) if len(sys.argv) > 2 else 2500
    etats = []
    for k, (nom, (x, y)) in enumerate(verif_ia.ENNEMIS.items()):
        for choc in (False, True):
            for g in range(2):
                etats += partie(nom, x, y, par_partie, 240 if choc else pas_max, choc,
                                17 + 4 * k + 2 * choc + g)
    SORTIE.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(SORTIE, dgroup=np.array(etats))
    print(f"{len(etats)} etats -> {SORTIE.relative_to(RACINE)}")


if __name__ == "__main__":
    main()
