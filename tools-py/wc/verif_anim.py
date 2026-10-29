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
# -b K : a bar conversation instead (K : 0 Shotglass, 1 and 2 the pilots ; the bench goes to the bar
# and clicks on the character ; 0x34b2e mode 2).
# Usage : verif_anim.py [-d] [-i DIR] [-b K]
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

    def affichage(self, off, *args):
        if off == 0x3EEDA:               # (the stars' images : already in the original's memory)
            return 0
        return super().affichage(off, *args)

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
    talk = int(sys.argv[sys.argv.index("-b") + 1]) if "-b" in sys.argv else None
    if talk is None:
        k = [i for i, l in enumerate(lignes) if "clic 300 50" in l][0]
        script = lignes[:k + 1]
    else:
        k = [i for i, l in enumerate(lignes) if "clic 295 70" in l][0]
        script = lignes[:k] + ["+155 clic %d %d" % ((112, 77), (170, 87), (225, 87))[talk]]
    b = banc.Banc()
    avant = [None]             # (the bar : memory when the stars' init, 0x3af36, starts)
    b.jouer("\n".join(script[:-1] if talk is not None else script))
    if talk is not None:                 # (0xae23's first call from 0x3af36 : its return address)
        def init(mu, adr, taille, _):
            dg = (b.base + banc.DGROUP) * 16
            if avant[0] is not None or struct.unpack("<H", mu.mem_read(dg + 0x9770, 2))[0] != 2:
                return                   # (the bar's own stars : not this one)
            ss, sp = b.r('ss'), b.r('sp')
            ip, cs = struct.unpack("<HH", mu.mem_read(ss * 16 + sp, 4))
            f = cs * 16 + ip - (0x3AF8D - 0x3AF36)
            if bytes(mu.mem_read(f, 12)) == verif_ia.EXE[0x3AF36:0x3AF42]:
                avant[0] = (bytes(mu.mem_read(0, 0x100000)),
                            struct.unpack("<H", mu.mem_read((b.base + banc.DGROUP) * 16 + 0x7A8C, 2))[0])
        a_ = b.base * 16 + 0xAE23 - 0x1200
        b.mu.hook_add(UC_HOOK_CODE, init, None, a_, a_)
    ds = b.base + banc.DGROUP
    poses = set()
    t0 = b.ticks
    images = {}                # replique -> [images du tampon]
    etats = {}                 # replique -> memoire a la derniere recopie avant elle
    fins = {}                  # replique -> memoire a sa derniere recopie
    der = [None]               # memoire de la derniere recopie
    premiere = []              # pointeur de la replique 0 (13 octets par replique)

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
            if talk is not None:         # (the list's start : [9A6A + 4 k], k : 0, 1 -> 9A6E, 2 -> 9A72)
                premiere.append(struct.unpack("<H", mu.mem_read(ds * 16 + 0x9A6A + 4 * talk, 2))[0])
            else:
                premiere.append(rep[0])
        n = (rep[0] - premiere[0]) // 13
        ram = bytes(mu.mem_read(0, 0x100000))
        e = (ram, struct.unpack("<H", mu.mem_read(ds * 16 + 0x7A8C, 2))[0])
        if n not in images:
            images[n] = []
            etats[n] = der[0] or avant[0] or e   # (first reply seen : the bar, the state at the
                                                  #  stars' init ; else its first image, skipped)
        images[n].append(tampon(ram, ds))
        fins[n] = e
        if reps[n][0] != 4:            # (pendant le plan, 9ED6 decrit le tampon du plan)
            der[0] = e

    if talk is None:
        reps = [r for r in briefing.repliques(*monde.CAMPAGNE) if r[0] != briefing.FIN]
    else:
        import mission
        o = (0x10, 0x20, 0x18)[talk]
        reps = [r for r in briefing.repliques_bloc(mission.bloc(briefing.FICHIER, 4 * monde.CAMPAGNE[0]
                + monde.CAMPAGNE[1]), o, o + 4) if r[0] != briefing.FIN]
        print("replies", [(r[0], r[1], r[4][:40]) for r in reps])
    if talk is not None:                 # (the copy hooked before the click)
        off, seg = struct.unpack_from("<HH", b.dgroup(), 0x7A5A)
        poses.add(seg * 16 + off)
        b.mu.hook_add(UC_HOOK_CODE, copie, None, seg * 16 + off, seg * 16 + off)
        b.jouer(script[-1])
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
        prec = briefing.scene_jouee(reps[kr - 1], None) if kr - 1 in images else None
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
        if n == min(images) and talk is None:    # (the first reply seen : its first image, skipped)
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
