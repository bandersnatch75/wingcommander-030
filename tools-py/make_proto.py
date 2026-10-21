#!/usr/bin/env python3
# Donnees du prototype du moteur (src/proto.s, docs/prototype.md) : scene du pire ecran du vol,
# tiree de la copie GOG (orig/gog/GAMEDAT) : cockpit avant de PCSHIP.V00, 6 vaisseaux (37 vues
# chacun), palette GAME.PAL, etoiles, scenario de 250 pas (position, echelle, vue de chaque
# vaisseau). Sortie : build/data/proto.bin (inclus par incbin : prototype de mesure, jamais
# diffuse) et build/data/proto.i (offsets et constantes).
#
# Formats (gros-boutiste) :
#   palette 8 bits : 256 mots longs du Videl ($RRGG00BB, 6 bits par composante) ;
#   palette 16 bits : 256 mots RGB565 ;
#   cockpit : 320x200 octets (index ; transparent = 0, noir) ;
#   cockpit dans la bande : nombre de segments (mot), puis par segment : y, x, longueur (mots),
#     pixels (octets, longueur paire) ;
#   image de vaisseau : largeur, hauteur, point chaud x, y (mots), table des lignes (hauteur mots :
#     offset depuis le debut de l'image), puis par ligne : nombre de segments (mot), segments :
#     x, longueur (mots), pixels (longueur arrondie a pair) ;
#   scenario : PAS x NV entrees de 8 octets : x, y (ecran du point chaud), echelle (8.8, 0x100 = 1,
#     comme SUPERTM.DRV), numero d'image (mots) ; angles : PAS x NV mots (roulis, -DROT=1) ;
#   trig : |cos| et |sin| de SUPERTM.DRV (2 x 360 octets) ; images aussi au format de src/echelle.i
#     (P_IMAGES_R).
import math
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent / "wc"))
from conteneur import blocs
from images import collection, image, palette_ilbm
import echelle
from test_echelle import image_preparee

G = Path(__file__).resolve().parents[1] / "orig/gog/GAMEDAT"
SORTIE = Path(sys.argv[1] if len(sys.argv) > 1 else "build/data")
BANDE_Y0, BANDE_Y1 = 10, 114            # lignes des vitres du cockpit avant (PCSHIP.V00, bloc 0)
VAISSEAUX = ["SHIP.V07", "SHIP.V04", "SHIP.V05", "SHIP.V06", "SHIP.V08", "SHIP.V15"]
VUES = 37
PAS = 250                                # 10 s a 25 pas/s
ETOILES = 100


def mots(*v):
    return b"".join(int(x).to_bytes(2, "big", signed=True) for x in v)


def image_segments(im, gx, gy):
    """Image (index, -1 = transparent) -> octets au format image de vaisseau."""
    h, l = im.shape
    lignes = []
    for y in range(h):
        segs = b""
        n = 0
        x = 0
        while x < l:
            if im[y, x] < 0:
                x += 1
                continue
            x0 = x
            while x < l and im[y, x] >= 0:
                x += 1
            px = bytes(im[y, x0:x].astype(np.uint8))
            segs += mots(x0, x - x0) + px + (b"\0" if len(px) & 1 else b"")
            n += 1
        lignes.append(mots(n) + segs)
    entete = 8 + 2 * h
    table, pos = [], entete
    for li in lignes:
        table.append(pos)
        pos += len(li)
    assert pos < 32768
    return mots(l, h, gx, gy) + mots(*table) + b"".join(lignes)


def main():
    SORTIE.mkdir(parents=True, exist_ok=True)
    pal = [tuple(int(c) for c in p) for p in palette_ilbm(G / "GAME.PAL")]
    pal8 = b"".join((((r & 0xFC) << 24) | ((g & 0xFC) << 16) | (b & 0xFC)).to_bytes(4, "big")
                    for r, g, b in pal)
    pal16 = b"".join((((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)).to_bytes(2, "big")
                     for r, g, b in pal)

    b0 = blocs((G / "PCSHIP.V00").read_bytes())[0][3]
    cock = image(b0, collection(b0)[0])[0]
    assert cock.shape == (200, 320)
    tr = cock < 0
    assert not tr[:BANDE_Y0].any() and not tr[BANDE_Y1 + 1:].any()
    cockpit = bytes(np.where(tr, 0, cock).astype(np.uint8))
    segs, nseg = b"", 0
    for y in range(BANDE_Y0, BANDE_Y1 + 1):
        x = 0
        while x < 320:
            if tr[y, x]:
                x += 1
                continue
            x0 = x
            while x < 320 and not tr[y, x]:
                x += 1
            px = bytes(cock[y, x0:x].astype(np.uint8))
            segs += mots(y, x0, x - x0) + px + (b"\0" if len(px) & 1 else b"")
            nseg += 1
    cock_bande = mots(nseg) + segs

    images, tailles, images_r = [], [], []
    for f in VAISSEAUX:
        bl = blocs((G / f).read_bytes())
        for v in range(VUES):
            b = bl[v][3]
            im, gx, gy, _ = image(b, collection(b)[0])
            images.append(image_segments(im, gx, gy))
            images_r.append(image_preparee(b, collection(b)[0]))
            tailles.append(im.shape)

    # scenario : un vaisseau qui approche jusqu'a remplir la vue (pire cas), cinq autres autour
    rng = np.random.default_rng(1990)
    scen, angles = b"", b""
    pire_r, s_pire_r = 0, 0
    cx, cy = 160, (BANDE_Y0 + BANDE_Y1) // 2
    for t in range(PAS):
        a = 2 * math.pi * t / PAS
        for k in range(len(VAISSEAUX)):
            if k == 0:
                ech = 0.3 + 1.9 * (0.5 - 0.5 * math.cos(a))        # 0,3 -> 2,2 -> 0,3
                x, y = cx + 40 * math.sin(a), cy + 10 * math.sin(2 * a)
            else:
                ph = a * (1 + 0.3 * k) + k
                ech = 0.25 + 0.5 * (0.5 + 0.5 * math.sin(ph + k))
                x = cx + (60 + 15 * k) * math.cos(ph)
                y = cy + (25 + 3 * k) * math.sin(1.3 * ph)
            vue = (t // 4 + 7 * k) % VUES
            scen += mots(round(x), round(y), round(ech * 256), k * VUES + vue)
            ang = (37 * k + 20 + t * (2 + k)) % 360        # roulis (ROT=1)
            if ang % 90 == 0:
                ang += 1
            angles += mots(ang)
            if k == 0 and s_pire_r < round(ech * 256) < 0x100:
                pire_r, s_pire_r = t, round(ech * 256)
    etoiles, n_etoiles = b"", 0
    for _ in range(ETOILES):
        x, y = rng.integers(0, 320), rng.integers(BANDE_Y0, BANDE_Y1 + 1)
        c = rng.choice([15, 14, 13, 12])
        if tr[y, x]:                    # (sous le cockpit opaque : jamais visible, retiree)
            etoiles += mots(x, y, c)
            n_etoiles += 1

    # rectangles sales (-DSALE=1) : par ligne de la bande, les vitres (x, n) et les segments
    # opaques du cockpit en RGB565 (x, n, n mots) ; table des lignes (offsets en mots)
    def par_ligne(lignes):
        table, corps = [], b""
        for li in lignes:
            table.append(2 * NLB + len(corps))
            corps += li
        return mots(*table) + corps
    NLB = BANDE_Y1 - BANDE_Y0 + 1
    pal16_l = [int.from_bytes(pal16[2 * i:2 * i + 2], "big") for i in range(256)]
    fen_l, c16_l = [], []
    for y in range(BANDE_Y0, BANDE_Y1 + 1):
        fen, c16, x = [], [], 0
        while x < 320:
            x0, t0 = x, tr[y, x]
            while x < 320 and tr[y, x] == t0:
                x += 1
            if t0:
                fen.append(mots(x0, x - x0))
            else:
                c16.append(mots(x0, x - x0) + b"".join(pal16_l[int(v)].to_bytes(2, "big")
                                                      for v in cock[y, x0:x]))
        fen_l.append(mots(len(fen)) + b"".join(fen))
        c16_l.append(mots(len(c16)) + b"".join(c16))
    fenetres, cock16 = par_ligne(fen_l), par_ligne(c16_l)
    assert len(cock16) < 32768

    morceaux = [("PAL8", pal8), ("PAL16", pal16), ("COCKPIT", cockpit),
                ("COCK_BANDE", cock_bande), ("SCENARIO", scen), ("ETOILES", etoiles),
                ("ANGLES", angles), ("TRIG", bytes(sum(echelle.tables_trigo(), []))),
                ("FENETRES", fenetres), ("COCK16", cock16)]
    donnees, consts, pos = b"", [], 0
    for nom, m in morceaux:
        consts.append(f"P_{nom}\tequ\t{pos}")
        donnees += m + (b"\0" if len(m) & 1 else b"")
        pos = len(donnees)
    consts.append(f"P_IMAGES\tequ\t{pos}")      # table des offsets (mots longs) des images
    table = b""
    pos_im = pos + 4 * len(images)
    corps = b""
    for im in images:
        table += (pos_im + len(corps)).to_bytes(4, "big")
        corps += im
    donnees += table + corps
    consts.append(f"P_IMAGES_R\tequ\t{len(donnees)}")   # images au format de src/echelle.i
    table, corps = b"", b""
    pos_im = len(donnees) + 4 * len(images_r)
    for im in images_r:
        table += (pos_im + len(corps)).to_bytes(4, "big")
        corps += im
    donnees += table + corps
    consts += [f"P_TAILLE\tequ\t{len(donnees)}", f"BANDE_Y0\tequ\t{BANDE_Y0}",
               f"BANDE_Y1\tequ\t{BANDE_Y1}", f"NV\t\tequ\t{len(VAISSEAUX)}", f"PAS\t\tequ\t{PAS}",
               f"NETOILES\tequ\t{n_etoiles}", f"PIRE_R\t\tequ\t{pire_r}"]
    (SORTIE / "proto.bin").write_bytes(donnees)
    (SORTIE / "proto.i").write_text("; proto.i - genere par tools-py/make_proto.py\n" +
                                    "\n".join(consts) + "\n")
    print(f"proto.bin : {len(donnees)} octets ; {len(images)} images, plus grande "
          f"{max(t[1] for t in tailles)}x{max(t[0] for t in tailles)} ; cockpit : {nseg} segments "
          f"dans la bande ; PIRE_R = {pire_r} (vaisseau 0 reduit le plus grand, s = {s_pire_r:#x})")


if __name__ == "__main__":
    main()
