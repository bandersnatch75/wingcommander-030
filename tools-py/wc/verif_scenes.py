#!/usr/bin/env python3
# Verifie la premiere image des scenes du briefing (briefing.scene) contre l'original : le banc joue
# le briefing de la campagne (scripts/campagne.txt) ; a la premiere recopie du tampon de la scene
# (9ED6) a l'ecran (TM.DRV [7A5A]) faite par une routine de scene (pile : retour dans 0x34b2e), le
# modele dessine la meme scene sur une copie de la memoire de l'original, tampon d'abord rempli d'une
# couleur temoin ; pixels dessines identiques attendus (320 x 128 ; les pixels qu'aucune image ne
# couvre gardent dans l'original le contenu d'avant : comptes a part). Images : celles que l'original
# a en memoire (blocs retrouves par leur contenu). Usage : verif_scenes.py [-d] (-d : zone des ecarts)
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import banc  # noqa: E402
import briefing  # noqa: E402
import mission  # noqa: E402
import pc  # noqa: E402
import pilotes as P  # noqa: E402
import verif_ia  # noqa: E402
from ecrivains import fichier  # noqa: E402

# retour dans le repartiteur des scenes (0x34b2e) apres l'appel de la routine de la scene
SCENES = {0x34DD0: 0, 0x34C2C: 1, 0x34C4A: 2, 0x34E90: 3, 0x34EC2: 5, 0x34C71: 20}   # (20 : gros plan
# du parleur [165B])
TEMOIN = 0xEE


class MemOrig(pc.MemPC):
    """Memoire de l'original : chargement d'un bloc = le bloc deja en memoire (cherche par son
    contenu), memoire rendue sans effet."""

    def frontiere(self, off, *args):
        if off == 0x72DB:
            d = mission.bloc(mission.fichier(self, args[0]), args[1])
            a = bytes(self.ram).find(d[:64])
            assert a > 0, "bloc %d.%d absent" % (args[0], args[1])
            return ((a >> 4) << 16) | (a & 15)
        if off == 0x70C4:
            return 0
        return super().frontiere(off, *args)


def tampon(ram, ds):
    """Tampon 9ED6 : 128 lignes de 320 octets (table des lignes du descripteur)."""
    seg, table = struct.unpack_from("<HH", ram, ds * 16 + 0x9ED6)
    lignes = [struct.unpack_from("<H", ram, ds * 16 + table + 2 * y)[0] for y in range(128)]
    return np.array([np.frombuffer(ram[seg * 16 + o:seg * 16 + o + 320], np.uint8) for o in lignes])


def main():
    lignes = (banc.RACINE / "tools-py/wc/scripts/campagne.txt").read_text().splitlines()
    k = [i for i, l in enumerate(lignes) if "clic 300 50" in l][0]
    b = banc.Banc()
    b.jouer("\n".join(lignes[:k + 1]))
    ds = b.base + banc.DGROUP
    t0 = b.ticks
    vus, poses, courante = [], {}, [None]

    def copie(mu, adr, taille, _):
        ss, bp = b.r('ss'), b.r('bp')
        f = None
        for _ in range(6):
            if not bp:
                break
            obp, ip, cs = struct.unpack("<HHH", mu.mem_read(ss * 16 + bp, 6))
            o = fichier(b, cs * 16 + ip)
            if o in SCENES:
                f = o
                break
            bp = obp
        if f is None or (f == courante[0] and f != 0x34C71):
            return
        if f == 0x34C71 and courante[0] == (f, mu.mem_read(ds * 16 + 0x165B, 2)):
            return
        if f == 0x34C71:
            f = (f, bytes(mu.mem_read(ds * 16 + 0x165B, 2)))
        courante[0] = f
        vus.append((b.ticks - t0, SCENES[f if isinstance(f, int) else f[0]], bytes(mu.mem_read(0, 0x100000)),
                    struct.unpack("<H", mu.mem_read(ds * 16 + 0x7A8C, 2))[0]))

    def poser():
        d = b.dgroup()
        off, seg = struct.unpack_from("<HH", d, 0x7A5A)
        lin = seg * 16 + off
        if lin and lin not in poses:
            poses[lin] = b.mu.hook_add(UC_HOOK_CODE, copie, None, lin, lin)
            b.mu.ctl_flush_tb()
    while b.ticks < t0 + 5900:
        b.tick()
        if b.ticks % 30 == 0:
            poser()
    ok = 0
    for t, s, ram, seg_rot in vus:
        m = MemOrig(bytearray(ram), ds)
        m.t = verif_ia.test_vol.TABLES
        m.etat_rot = struct.unpack_from("<H", ram, seg_rot * 16 + 0x4AA)[0]
        P.tm_remplir(m, 0x9ED6, TEMOIN)
        if s == 20:
            s += m.w(0x165B)
        briefing.scene(m, 0x9ED6, s)
        o, e = tampon(ram, ds), tampon(bytes(m.ram), ds)
        libres = e == TEMOIN                 # (pixels transparents de toutes les images : l'original
        n = int(((o != e) & ~libres).sum())  #  y garde le contenu d'avant)
        ok += n == 0
        print(f"  tick {t:5d} : scene {s} : {n} pixels d'ecart ({int(libres.sum())} non dessines)")
        if n and "-d" in sys.argv:
            ys, xs = np.nonzero(o != e)
            print(f"     zone x {xs.min()}-{xs.max()}, y {ys.min()}-{ys.max()} ; original {sorted(set(o[o != e].tolist()))[:8]}"
                  f", modele {sorted(set(e[o != e].tolist()))[:8]}")
    print(f"{ok} scenes sur {len(vus)} identiques a l'original")
    return 0 if ok == len(vus) else 1


if __name__ == "__main__":
    sys.exit(main())
