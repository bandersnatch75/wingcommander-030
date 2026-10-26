#!/usr/bin/env python3
# Verifie le plan de navigation du briefing (carte.F_32a62) contre l'original : le banc joue le
# briefing de la campagne jusqu'a la recopie du plan a l'ecran (TM.DRV [7A5A] : 9ED6 -> 9EA2) ; le
# modele refait le plan sur une copie de la memoire de l'original ; tampon (260 x 156) identique
# attendu. Usage : verif_carte.py [-i DOSSIER] (images : original, modele)
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import banc  # noqa: E402
import carte  # noqa: E402
import verif_ia  # noqa: E402
from verif_scenes import MemOrig  # noqa: E402
from ecrivains import fichier  # noqa: E402

L, H = 0x104, 0x9C


def tampon(ram, ds):
    seg, table = struct.unpack_from("<HH", ram, ds * 16 + carte.TAMPON)
    lignes = [struct.unpack_from("<H", ram, ds * 16 + table + 2 * y)[0] for y in range(H)]
    return np.array([np.frombuffer(ram[seg * 16 + o:seg * 16 + o + L], np.uint8) for o in lignes])


def main():
    lignes = (banc.RACINE / "tools-py/wc/scripts/campagne.txt").read_text().splitlines()
    k = [i for i, l in enumerate(lignes) if "clic 300 50" in l][0]
    b = banc.Banc()
    b.jouer("\n".join(lignes[:k + 1]))
    ds = b.base + banc.DGROUP
    t0 = b.ticks
    vus = []

    def copie(mu, adr, taille, _):
        sp = b.r('ss') * 16 + b.r('sp')
        ip, cs = struct.unpack("<2H", mu.mem_read(sp, 4))
        if not vus and fichier(b, cs * 16 + ip) == 0x32C17:     # (recopie du plan : 0x32a62)
            vus.append((bytes(mu.mem_read(0, 0x100000)),
                        struct.unpack("<H", mu.mem_read(ds * 16 + 0x7A8C, 2))[0]))
    poses = set()
    while b.ticks < t0 + 3100 and not vus:
        b.tick()
        if b.ticks % 30 == 0:
            off, seg = struct.unpack_from("<HH", b.dgroup(), 0x7A5A)
            if (seg, off) not in poses:
                poses.add((seg, off))
                b.mu.hook_add(UC_HOOK_CODE, copie, None, seg * 16 + off, seg * 16 + off)
                b.mu.ctl_flush_tb()
    if not vus:
        print("plan non vu")
        return 1
    ram, seg_rot = vus[0]
    m = MemOrig(bytearray(ram), ds)
    m.t = verif_ia.test_vol.TABLES
    m.etat_rot = struct.unpack_from("<H", ram, seg_rot * 16 + 0x4AA)[0]
    import pilotes as P
    P.tm_remplir(m, carte.TAMPON, 0xEE)          # (temoin : tout doit etre redessine)
    carte.F_32a62(m, 0x12C4, 0)
    o, e = tampon(ram, ds), tampon(bytes(m.ram), ds)
    n = int((o != e).sum())
    print(f"plan : {n} pixels d'ecart sur {L * H}")
    if n:
        ys, xs = np.nonzero(o != e)
        print(f"  zone x {xs.min()}-{xs.max()}, y {ys.min()}-{ys.max()}")
    if "-i" in sys.argv:
        from PIL import Image
        d = Path(sys.argv[sys.argv.index("-i") + 1])
        d.mkdir(parents=True, exist_ok=True)
        pal = bytes(min(255, v * 4 + v // 16) for v in b.dac)
        for nom, a in (("original", o), ("modele", e)):
            im = Image.frombytes("P", (L, H), a.tobytes())
            im.putpalette(pal)
            im.resize((L * 3, H * 3)).save(d / f"carte_{nom}.png")
    return 0 if n == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
