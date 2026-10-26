#!/usr/bin/env python3
# Verifie le modele du dessin de la vue (vue.py) contre l'original execute dans le banc (banc.py) :
# a chaque appel de 0x8818 (tri), 0x8897 (effacement) et 0x8939 (dessin), le modele part du DGROUP
# et du tampon de la vue a l'entree, et doit rendre au retour le meme DGROUP (hors pile) et le meme
# tampon, octet pour octet. Images : pointeurs lointains lus dans la memoire du banc ; etat de la
# rotation : cs:[0x4aa] de SUPERTM.DRV (segment du pointeur [0x7A8A]). Memoire comparee : les champs
# ecrits par ces fonctions (ZONES) et tout ce que le modele ecrit (les interruptions de l'horloge et
# de la musique changent d'autres octets pendant l'appel).
# Usage : verif_vue.py [-i DOSSIER] [-s SCRIPT] [ADVERSAIRE] [PAS] [GRAINE]   (-i : images PNG modele /
# original ; -s tools-py/wc/scripts/campagne.txt : vol de la campagne)
import random
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import banc  # noqa: E402
import ia  # noqa: E402
import vue  # noqa: E402

ENNEMIS = {"salthi": (72, 45), "dralthi": (72, 150), "krant": (250, 45), "gratha": (250, 150)}
ZONES = set(range(vue.PRIS, vue.PRIS + 2 * vue.N_OBJ)) | set(range(vue.LISTE, vue.LISTE + 2 * vue.N_OBJ + 2)) | \
    set(range(vue.EX, vue.EX + 2 * vue.N_OBJ)) | set(range(vue.EY, vue.EY + 2 * vue.N_OBJ)) | {vue.COURANT, vue.COURANT + 1}
FONCTIONS = {0x8818: "tri", 0x8897: "effacement", 0x8939: "dessin"}


def main():
    a = sys.argv[1:]
    dossier = None
    if a[:1] == ["-i"]:
        dossier = Path(a[1])
        dossier.mkdir(parents=True, exist_ok=True)
        a = a[2:]
    fichier = None
    if a[:1] == ["-s"]:                  # autre parcours (scripts/campagne.txt : vol de la campagne)
        fichier = a[1]
        a = a[2:]
    ennemi = a.pop(0) if a and a[0] in ENNEMIS else "salthi"
    npas = int(a[0]) if a else 300
    rnd = random.Random(int(a[1]) if len(a) > 1 else 1)
    b = banc.Banc()
    if fichier:
        b.jouer(Path(fichier).read_text())
    else:
        b.jouer((banc.RACINE / "tools-py/wc/scripts/simulateur.txt").read_text()
                .replace("clic 72 45", "clic %d %d" % ENNEMIS[ennemi]))
    mu = b.mu
    ds = (b.base + banc.DGROUP) * 16
    stats = {off: [0, 0, 0] for off in FONCTIONS}    # appels, ecarts (memoire), ecarts (pixels)
    attente = {}

    def lin(p):
        return ((p >> 16) & 0xFFFF) * 16 + (p & 0xFFFF)

    cache = {}

    def images(p):
        """Bloc d'images au pointeur p, relu s'il a change (campagne : images des grands vaisseaux
        rechargees a la place d'autres donnees, 0x294c0)."""
        a_ = lin(p)
        tete = bytes(mu.mem_read(a_, 64))
        if a_ not in cache or cache[a_][:64] != tete:
            n = struct.unpack("<I", tete[:4])[0]
            cache[a_] = bytes(mu.mem_read(a_, n))
        return cache[a_]

    def etat_adr(d):
        return struct.unpack_from("<H", d, 0x7A8C)[0] * 16 + 0x4AA

    def tampon(d):
        seg, table, x0, y0, x1, y1 = struct.unpack_from("<6H", d, vue.DESC)
        lignes = struct.unpack_from(f"<{y1 + 1}H", d, table)
        pas = lignes[1] - lignes[0]
        e = np.zeros((200, 320), np.uint8)
        for y, o in enumerate(lignes):
            e[y, :pas] = np.frombuffer(bytes(mu.mem_read(seg * 16 + o, pas)), np.uint8)
        return e, pas, y1 + 1

    def entree(off):
        def f(mu_, adr, taille, _):
            sp = b.r('sp')
            ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
            d = bytes(mu.mem_read(ds, 0x10000))
            e, _, _ = tampon(d)
            etat = struct.unpack("<H", mu.mem_read(etat_adr(d), 2))[0]
            attente[cs * 16 + ip] = (off, d, e, etat, sp)
            if dernier[0] is not None and off != 0x8818:     # le tampon a-t-il change entre deux ?
                cle = (dernier[0], off)
                entre.setdefault(cle, [0, 0])
                entre[cle][0] += 1
                ch = dernier[1] != e
                entre[cle][1] += bool(ch.any())
                if ch.any() and dossier and entre[cle][1] <= 5:
                    from PIL import Image
                    ys, xs = np.nonzero(ch)
                    print(f"  entre {FONCTIONS[dernier[0]]} et {FONCTIONS[off]} : {int(ch.sum())} pixels, "
                          f"x {xs.min()}-{xs.max()}, y {ys.min()}-{ys.max()}, couleurs "
                          f"{sorted(set(e[ch].tolist()))[:8]}")
                    pal = bytes(min(255, v * 4 + v // 16) for v in b.dac)
                    for nom, im in (("1", dernier[1]), ("2", e)):
                        i = Image.fromarray(im[:81, :232]).convert("P")
                        i.putpalette(pal)
                        i.resize((464, 162), Image.NEAREST).save(dossier / f"entre_{entre[cle][1]}_{nom}.png")
            if ("r", cs * 16 + ip) not in crochets:
                crochets["r", cs * 16 + ip] = mu.hook_add(UC_HOOK_CODE, retour, None, cs * 16 + ip,
                                                          cs * 16 + ip)
        return f

    def retour(mu_, adr, taille, _):
        if adr not in attente:
            return
        off, d0, e0, etat0, sp = attente.pop(adr)
        d1 = bytes(mu.mem_read(ds, 0x10000))
        e1, pas, h = tampon(d1)
        if off != 0x8818:
            dernier[:] = [off, e1]
        etat1 = struct.unpack("<H", mu.mem_read(etat_adr(d1), 2))[0]
        m = ia.Mem(d0, None)
        e = e0.copy()
        etat = etat0
        if off == 0x8818:
            vue.F_8818(m)
        elif off == 0x8897:
            vue.F_8897(m, e, images)
        else:
            etat = vue.F_8939(m, e, images, etat0)
        st = stats[off]
        st[0] += 1
        proche = max([m.w(vue.ECH + bx) for bx in vue.objets(m) if m.w(vue.TYPE + bx) > 4] or [0])
        if dossier and off == 0x8939 and (st[0] % 100 == 1 or proche > plus_proche[0]):
            plus_proche[0] = max(plus_proche[0], proche)        # vue du modele (objets seuls)
            from PIL import Image
            pal = bytes(min(255, v * 4 + v // 16) for v in b.dac)
            i = Image.fromarray(e[:h, :pas]).convert("P")
            i.putpalette(pal)
            i.resize((2 * pas, 2 * h), Image.NEAREST).save(
                dossier / (f"vue_{st[0]:05d}.png" if st[0] % 100 == 1 else "vue_proche.png"))
        dm = [x for x in ZONES if m.d[x] != d1[x]] + \
             [x for x in range(0x10000) if m.d[x] != d0[x] and m.d[x] != d1[x] and x not in ZONES]
        dp = int((e[:h, :pas] != e1[:h, :pas]).sum())
        if dm or etat != etat1:
            st[1] += 1
            if st[1] <= 3:
                print(f"  {FONCTIONS[off]} : memoire {[(hex(x), d1[x], m.d[x]) for x in dm[:8]]}"
                      f" etat {etat1} / {etat}")
        if dp:
            st[2] += 1
            if st[2] <= 3:
                ys, xs = np.nonzero(e[:h, :pas] != e1[:h, :pas])
                print(f"  {FONCTIONS[off]} : {dp} pixels d'ecart (x {xs.min()}-{xs.max()}, "
                      f"y {ys.min()}-{ys.max()}), pas {b.pas}")
                print("    objets (i, type, x, y, image, vue, angle, echelle, drapeaux) :",
                      [(bx // 2, m.w(vue.TYPE + bx), m.w(vue.X + bx), m.w(vue.Y + bx),
                        hex(m.l(vue.IMG + 2 * bx) & 0xFFFFFFFF), m.w(vue.VUE + bx), m.w(vue.ANGLE + bx),
                        m.w(vue.ECH + bx), m.w(vue.DRAP + bx)) for bx in vue.objets(m)
                       if m.w(vue.TYPE + bx) not in (0, 2, 4)])
                if dossier:
                    from PIL import Image
                    pal = bytes(min(255, v * 4 + v // 16) for v in b.dac)
                    for nom, im in (("modele", e), ("original", e1), ("avant", e0)):
                        i = Image.fromarray(im[:h, :pas]).convert("P")
                        i.putpalette(pal)
                        i.save(dossier / f"{FONCTIONS[off]}_{st[2]}_{nom}.png")

    crochets = {}
    dernier, entre = [None, None], {}
    plus_proche = [0]
    for off in FONCTIONS:
        a_ = b.base * 16 + off - 0x1200
        crochets[off] = mu.hook_add(UC_HOOK_CODE, entree(off), None, a_, a_)
    p0, t0 = b.pas, b.ticks
    touches = ["haut", "bas", "gauche", "droite", "+", "-"]
    while b.pas < p0 + npas and b.ticks < t0 + 8 * npas and b.fini is None:
        if b.ticks % 20 == 0:
            b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        if b.ticks % 41 == 0:
            b.appuyer(rnd.choice(touches), rnd.randint(4, 30))
        b.tick()
    print(f"{ennemi} : {b.pas - p0} pas")
    for off, (n, fm, fp) in stats.items():
        print(f"  {off:06x} {FONCTIONS[off]:<11} {n:5d} appels, {fm} ecart(s) memoire, {fp} ecart(s) pixels")
    for (a_, b_), (n, c) in entre.items():
        print(f"  tampon change entre {FONCTIONS[a_]} et {FONCTIONS[b_]} : {c} fois sur {n}")


if __name__ == "__main__":
    main()
