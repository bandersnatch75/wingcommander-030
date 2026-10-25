#!/usr/bin/env python3
# Controle de l'etat de depart du Falcon (etat_depart.etat_falcon, frontieres a la maniere du
# Falcon : frontieres.py) contre l'original : l'etape (TrainSim ou mission de la campagne) puis N
# tours (entrees scriptees de test_ia68.py), joues par le modele depuis l'etat de la tete releve
# sur l'original (verif_ia.py -p, ETAPE=f.pkl ; restes du jeu d'avant remis a 0, frontieres
# relevees rejouees) et depuis l'etat du Falcon ; a chaque tour, zones du DGROUP qui different
# (attendu : pointeurs d'images, affichage, zones des interruptions et du module d'entrees).
# Usage : controle_falcon.py ETAPE.pkl [TOURS [GRAINE]]
import pickle
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import etat_depart  # noqa: E402
import frontieres  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import test_ia68  # noqa: E402
import test_vol  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
# restes du jeu d'avant (etat_depart, mesures) : pris a 0 par le Falcon
HISTOIRE = [(0x9F5A, 0xA52B), (0xBB90, 0xBB98), (0x3F4A, 0x3F60)]


class MemOrig(ia.Mem):
    """Tours de boucle : sons et affichages sans effet, entrees scriptees."""
    boucle = None

    def son(self):
        return 0 if self.boucle is not None else super().son()

    def affichage(self, off, *args):
        return 0 if self.boucle is not None else super().affichage(off, *args)

    def entree(self, genre):
        if self.boucle is None:
            return super().entree(genre)
        return _script(self, genre)


class MemF(frontieres.Falcon, ia.Mem):
    boucle = None

    def affichage(self, off, *args):
        return 0 if self.boucle is not None else super().affichage(off, *args)

    def entree(self, genre):
        if self.boucle is None:
            return super().entree(genre)
        return _script(self, genre)


def _script(m, genre):
    if genre in ("d8d", "curseur"):
        return 0, None
    if not m.boucle or m.boucle[0][0] != genre:
        raise ia.NonModelise("entree %s (script)" % genre)
    _, v, ev = m.boucle.pop(0)
    return v, ev


def jouer(m, etape, tours, graine):
    if len(etape) > 5:
        mission.F_mission(m, *etape[5])
    else:
        mission.F_etape_trainsim(m)
    etats = [bytes(m.d)]
    for clavier, peek, ets, evs in test_ia68.script_entrees(random.Random(graine), tours):
        m.boucle = [("clavier", clavier, None), ("peek", peek[0], peek)] + [
            ("etat", e, None) for e in ets] + [("poll", e[0], e) for e in evs]
        fin = ia.tour_de_boucle(m)
        etats.append(bytes(m.d))
        if fin:
            break
    return etats


def zones(adrs):
    out = []
    for x in sorted(adrs):
        if out and x <= out[-1][1] + 2:
            out[-1][1] = x
        else:
            out.append([x, x])
    return out


def main():
    f = sys.argv[1]
    tours = int(sys.argv[2]) if len(sys.argv) > 2 else 400
    graine = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    etape = pickle.load(open(f, "rb"))
    avant = bytearray(etape[0])
    for d, fin in HISTOIRE:
        avant[d:fin] = bytes(fin - d)
    mo = MemOrig(bytes(avant), test_vol.TABLES)
    mo.sons, mo.affichages, mo.entrees = iter(etape[2]), iter(etape[3]), iter(etape[4])
    ref = jouer(mo, etape, tours, graine)
    exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
    adv = None if len(etape) > 5 else struct_mot(etape[0], 0x3079)
    graines = [bytes(etape[0][a:a + n]) for a, n in etat_depart.GRAINES]
    mf = MemF(etat_depart.etat_falcon(exe, adv, graines), test_vol.TABLES)
    mf.depart = bytes(mf.d)
    fal = jouer(mf, etape, tours, graine)
    print(f"{len(ref)} etats (original), {len(fal)} (Falcon)")
    # octets ecrits par l'une ou l'autre partie (changes pendant l'etape ou les tours)
    import numpy as np
    r = np.frombuffer(b"".join(ref), np.uint8).reshape(len(ref), -1)[:, :0xF000]
    fa = np.frombuffer(b"".join(fal), np.uint8).reshape(len(fal), -1)[:, :0xF000]
    ecrits = ((r != r[0]).any(0) | (fa != fa[0]).any(0)
              | (r[0] != np.frombuffer(bytes(avant), np.uint8)[:0xF000])
              | (fa[0] != np.frombuffer(mf.depart, np.uint8)[:0xF000]))
    print(f"{int(ecrits.sum())} octets ecrits")
    vues = {}
    for k, (a, b) in enumerate(zip(ref, fal)):
        for z in zones([x for x in np.nonzero(ecrits)[0] if a[x] != b[x]]):
            vues.setdefault(tuple(z), []).append(k)
    for (d, fin), ks in sorted(vues.items()):
        print(f"  {d:04x}-{fin:04x} : {len(ks)} etats, du {ks[0]} au {ks[-1]}")


def struct_mot(d, a):
    return int.from_bytes(d[a:a + 2], "little", signed=True)


if __name__ == "__main__":
    main()
