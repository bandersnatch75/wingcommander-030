#!/usr/bin/env python3
# Verifie les animations du briefing (briefing.jouer) contre l'original, image par image : le banc
# joue le briefing de la campagne (scripts/campagne.txt) et releve chaque recopie du tampon de la
# scene (9ED6) a l'ecran (TM.DRV [7A5A]) avec la replique en cours (pointeur [bp-4] du repartiteur
# 0x34b2e) ; pour chaque replique, le modele la joue sur une copie de la memoire de l'original prise
# a la derniere recopie avant elle, hors plan (meme etat : images, hasard 3BD0), et ses images
# sont comparees a celles de l'original, dans l'ordre. Le banc fait un retour de balayage a chaque
# lecture du port 3DA : ses pas sont plus rapides que les 70 Hz du VGA, les minuteries (60 Hz)
# coupent donc les gros plans apres un nombre d'images different : seules les images communes sont
# comparees, nombres affiches. Plan de navigation (scene 4) : verif_carte.py.
# Usage : verif_anim.py [-d]
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import banc  # noqa: E402
import briefing  # noqa: E402
import ia  # noqa: E402
import monde  # noqa: E402
import verif_ia  # noqa: E402
from ecrivains import fichier  # noqa: E402
from verif_scenes import MemOrig, tampon  # noqa: E402

REPARTITEUR = (0x34B2E, 0x34F83)


class MemAnim(MemOrig):
    """Bloc charge pendant la replique (absent de la memoire de depart) : pris dans la memoire de
    l'original a la fin de la replique, a la meme adresse."""

    def __init__(self, ram, ds, fin):
        super().__init__(ram, ds)
        self.fin = fin

    def frontiere(self, off, *args):
        if off == 0x72DB:
            import mission
            d = mission.bloc(mission.fichier(self, args[0]), args[1])
            if bytes(self.ram).find(d[:64]) < 0:
                a = self.fin.find(d[:64])
                assert a > 0, "bloc %d.%d absent" % (args[0], args[1])
                self.ram[a:a + len(d)] = self.fin[a:a + len(d)]
        return super().frontiere(off, *args)


def main():
    lignes = (banc.RACINE / "tools-py/wc/scripts/campagne.txt").read_text().splitlines()
    k = [i for i, l in enumerate(lignes) if "clic 300 50" in l][0]
    b = banc.Banc()
    b.jouer("\n".join(lignes[:k + 1]))
    ds = b.base + banc.DGROUP
    t0 = b.ticks
    images = {}                # replique -> [images du tampon]
    etats = {}                 # replique -> memoire a la derniere recopie avant elle
    fins = {}                  # replique -> memoire a sa derniere recopie
    der = [None]               # memoire de la derniere recopie
    premiere = []              # pointeur de la replique 0 (13 octets par replique)
    poses = set()

    def copie(mu, adr, taille, _):
        ss, bp = b.r('ss'), b.r('bp')
        sp = b.r('ss') * 16 + b.r('sp')
        args = struct.unpack("<4H", mu.mem_read(sp + 4, 8))
        if 0x9ED6 not in args:
            return
        rep = None
        for _ in range(8):
            if not bp:
                break
            obp, ip, cs = struct.unpack("<HHH", mu.mem_read(ss * 16 + bp, 6))
            if REPARTITEUR[0] <= (fichier(b, cs * 16 + ip) or 0) < REPARTITEUR[1]:
                rep = struct.unpack("<HH", mu.mem_read(ss * 16 + obp - 4, 4))
                break
            bp = obp
        if rep is None:
            return
        if not premiere:
            premiere.append(rep[0])
        n = (rep[0] - premiere[0]) // 13
        ram = bytes(mu.mem_read(0, 0x100000))
        e = (ram, struct.unpack("<H", mu.mem_read(ds * 16 + 0x7A8C, 2))[0])
        if n not in images:
            images[n] = []
            etats[n] = der[0] or e     # (replique 0 : sa premiere image, sautee)
        images[n].append(tampon(ram, ds))
        fins[n] = e
        if reps[n][0] != 4:            # (pendant le plan, 9ED6 decrit le tampon du plan)
            der[0] = e

    reps = [r for r in briefing.repliques(*monde.CAMPAGNE) if r[0] != briefing.FIN]
    while b.ticks < t0 + 5900:
        b.tick()
        if b.ticks % 30 == 0:
            off, seg = struct.unpack_from("<HH", b.dgroup(), 0x7A5A)
            if seg * 16 + off and seg * 16 + off not in poses:
                poses.add(seg * 16 + off)
                b.mu.hook_add(UC_HOOK_CODE, copie, None, seg * 16 + off, seg * 16 + off)
                b.mu.ctl_flush_tb()

    print(f"repliques vues : {sorted(images)}")
    ok = tot = 0
    for kr in sorted(images):
        r = reps[kr]
        if r[0] == 4:
            continue
        n = kr
        prec = reps[kr - 1][0] if kr else None
        ram, seg_rot = etats[n]
        m = MemAnim(bytearray(ram), ds, fins[n][0])
        m.t = verif_ia.test_vol.TABLES
        m.etat_rot = struct.unpack_from("<H", ram, seg_rot * 16 + 0x4AA)[0]
        mod = []
        try:
            for e in briefing.jouer(m, r, prec):
                if e == briefing.IMAGE:
                    mod.append(tampon(bytes(m.ram), ds))
        except ia.NonModelise as ex:
            print(f"  replique {kr} (scene {r[0]}) : modele : {ex}")
            continue
        o = images[n]
        if n == 0:
            o, mod = o[1:], mod[1:]
        c = min(len(o), len(mod))
        ecarts = [i for i in range(c) if (o[i] != mod[i]).any()]
        tot += 1
        ok += not ecarts
        print(f"  replique {kr:2d} scene {r[0]:2d} : images original {len(o)}, modele {len(mod)} ;"
              f" {c - len(ecarts)}/{c} identiques" + (f" (premiere differente : {ecarts[0]},"
              f" {int((o[ecarts[0]] != mod[ecarts[0]]).sum())} pixels)" if ecarts else ""))
        if ecarts and "-d" in sys.argv:
            i = ecarts[0]
            ys, xs = np.nonzero(o[i] != mod[i])
            print(f"     zone x {xs.min()}-{xs.max()}, y {ys.min()}-{ys.max()}")
            if "-i" in sys.argv:
                from PIL import Image
                d = Path(sys.argv[sys.argv.index("-i") + 1])
                d.mkdir(parents=True, exist_ok=True)
                pal = bytes(min(255, v * 4 + v // 16) for v in b.dac)
                for nom, t in (("original", o[i]), ("modele", mod[i])):
                    im = Image.frombytes("P", (320, 128), t.tobytes())
                    im.putpalette(pal)
                    im.resize((640, 256)).save(d / f"anim_{kr:02d}_{nom}.png")
    print(f"{ok} repliques sur {tot} identiques a l'original (images communes)")
    return 0 if ok == tot else 1


if __name__ == "__main__":
    sys.exit(main())
