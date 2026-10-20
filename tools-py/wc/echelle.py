#!/usr/bin/env python3
# Reimplementation de la mise a l'echelle des images de Wing Commander (SUPERTM.DRV, bloc 0 :
# entree 0x15e9, chemins sans rotation), comparee pixel par pixel au code original execute par
# supertm.py (Unicorn). Description : docs/analyse.md, "Mise a l'echelle des images".
#
# Sans rotation ni symetrie (angle 0, drapeaux 0) : reduction s < 0x100 (gestionnaire 0x1723,
# preparation 0x7f8, lignes 0x1a4f : accumulateur 8 bits, un pixel ecrit a chaque retenue) et
# agrandissement s > 0x100 (0x3627, 0xdea, 0x3916 : chaque pixel ecrit bh + retenue fois, chaque
# ligne repetee de meme) suivent la meme regle. Avec G et Ht les etendues gauche et haute :
#   X0 = x - ((G*s) >> 8), accx = (-(G*s)) & 0xff ; Y0 = y - ((Ht*s) >> 8), accy = (-(Ht*s)) & 0xff
#   la colonne c (0 = bord gauche) couvre les colonnes X0 + [(c*s + accx) >> 8, ((c+1)*s + accx) >> 8[
#   (vide, un pixel ou plusieurs), la ligne r de meme avec Y0 et accy. s = 0x100 : copie directe.
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from images import collection, image, mot

L, H = 320, 200


def intervalles(n, s, acc):
    """Indices 0..n-1 de l'image -> [debut, fin[ relatifs a l'ecran (vide : saute)."""
    return [((c * s + acc) >> 8, ((c + 1) * s + acc) >> 8) for c in range(n)]


def dessiner(ecran, bloc, index, x, y, s, clip=(0, 0, L - 1, H - 1)):
    """Mise a l'echelle sans rotation ni symetrie (0 < s < 0x10000) : comme le pilote."""
    assert 0 < s < 0x10000
    o = collection(bloc)[index]
    dr, ga, ha, ba = (mot(bloc, o + 2 * k, True) for k in range(4))
    im = image(bloc, o)[0]                                # (ha+ba+1) x (ga+dr+1), -1 = transparent
    gs, hs = ga * s, ha * s
    x0, accx = x - (gs >> 8), (-gs) & 0xFF
    y0, accy = y - (hs >> 8), (-hs) & 0xFF
    px = intervalles(im.shape[1], s, accx)
    py = intervalles(im.shape[0], s, accy)
    cx0, cy0, cx1, cy1 = clip
    for r in range(im.shape[0]):
        ya, yb = max(y0 + py[r][0], cy0), min(y0 + py[r][1], cy1 + 1)
        if ya >= yb:
            continue
        for c in range(im.shape[1]):
            v = im[r, c]
            if v < 0:
                continue
            xa, xb = max(x0 + px[c][0], cx0), min(x0 + px[c][1], cx1 + 1)
            if xa < xb:
                ecran[ya:yb, xa:xb] = v


if __name__ == "__main__":
    # comparaison au pilote original sur des echelles, images et positions aleatoires
    from conteneur import blocs
    from supertm import Pilote
    racine = Path(__file__).resolve().parents[2]
    G = racine / "orig/gog/GAMEDAT"
    pil = Pilote(G / "SUPERTM.DRV")
    rng = np.random.default_rng(int(sys.argv[1]) if len(sys.argv) > 1 else 1)
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 200
    fichiers = ["SHIP.V04", "SHIP.V07", "SHIP.V15", "OBJECTS.VGA", "COCKPIT.VGA"]
    # images de moins de 256 pixels de large : le pilote compte les pixels d'une ligne sur 8 bits
    # (une ligne plus longue est tronquee, puis la suite de l'image est mal lue ; le jeu ne met pas
    # a l'echelle de telles images : cockpit de 320 px)
    bls = {}
    for f in fichiers:
        bls[f] = []
        for _, _, _, b, _ in blocs((G / f).read_bytes()):
            if b and collection(b) and all(image(b, o)[0].shape[1] < 256 for o in collection(b)):
                bls[f].append(b)
    faux = 0
    for k in range(n):
        f = fichiers[rng.integers(len(fichiers))]
        b = bls[f][rng.integers(len(bls[f]))]
        idx = int(rng.integers(len(collection(b))))
        s = int(rng.integers(1, 256)) if rng.random() < 0.6 else int(rng.integers(256, 1024))
        x, y = int(rng.integers(-60, 380)), int(rng.integers(-60, 260))
        clip = (0, 0, L - 1, H - 1) if rng.random() < 0.5 else \
            (int(rng.integers(0, 100)), int(rng.integers(0, 60)), int(rng.integers(200, 320)), int(rng.integers(120, 200)))
        ref = pil.dessiner(b, idx, x, y, echelle=s, clip=clip)
        moi = np.full((H, L), 0xFF, np.uint8)
        dessiner(moi, b, idx, x, y, s, clip)
        d = int((ref != moi).sum())
        if d:
            faux += 1
            if faux <= 5:
                print(f"ECART {f} image {idx} s={s:#x} x={x} y={y} clip={clip} : {d} pixels")
    print(f"{n} cas, {faux} avec un ecart")
