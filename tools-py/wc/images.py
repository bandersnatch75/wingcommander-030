#!/usr/bin/env python3
# Images de Wing Commander (blocs "02" des conteneurs .VGA / .Vnn, voir docs/analysis.md) :
# un bloc = collection : taille (32 bits), table d'offsets 32 bits (jusqu'au premier offset) ;
# une image = 4 mots (droite, gauche, haut, bas : etendue autour du point chaud), puis des
# lignes : cle (16 bits ; 0 = fin ; longueur = cle >> 1 ; bit 0 = ligne RLE), x, y (16 bits
# signes, relatifs au point chaud), puis les pixels : bruts (longueur octets), ou RLE : octet b,
# b impair -> b >> 1 fois l'octet suivant, b pair -> b >> 1 octets litteraux.
# Usage : images.py FICHIER [sortie.png] : planche de toutes les images (palette GAME.PAL).
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
from conteneur import blocs

def mot(d, i, signe=False):
    return int.from_bytes(d[i:i + 2], "little", signed=signe)

def collection(b):
    """Offsets des elements d'un bloc collection, ou None si ce n'en est pas un."""
    if len(b) < 8 or int.from_bytes(b[:4], "little") != len(b):
        return None
    premier = int.from_bytes(b[4:8], "little")
    if premier < 8 or premier > len(b) or premier % 4:
        return None
    offs = [int.from_bytes(b[i:i + 4], "little") for i in range(4, premier, 4)]
    return offs if all(o <= len(b) for o in offs) else None

def image(b, o):
    """Decode l'image a l'offset o : (tableau d'index, -1 = transparent ; point chaud x, y)."""
    dr, ga, ha, ba = (mot(b, o + 2 * k, True) for k in range(4))
    l, h = ga + dr + 1, ha + ba + 1
    if not (0 < l <= 640 and 0 < h <= 480):
        raise ValueError(f"etendue {dr},{ga},{ha},{ba}")
    img = np.full((h, l), -1, np.int16)
    i = o + 8
    while True:
        cle = mot(b, i)
        if cle == 0:
            break
        x, y = mot(b, i + 2, True), mot(b, i + 4, True)
        i += 6
        n = cle >> 1
        if cle & 1:
            px = bytearray()
            while len(px) < n:
                c = b[i]; i += 1
                if c & 1:
                    px += bytes([b[i]]) * (c >> 1); i += 1
                else:
                    px += b[i:i + (c >> 1)]; i += c >> 1
        else:
            px = b[i:i + n]; i += n
        img[y + ha, x + ga:x + ga + n] = np.frombuffer(bytes(px[:n]), np.uint8)
    return img, ga, ha, i

def palette_ilbm(chemin):
    d = Path(chemin).read_bytes()
    i = d.index(b"CMAP")
    n = int.from_bytes(d[i + 4:i + 8], "big")
    return np.frombuffer(d[i + 8:i + 8 + n], np.uint8).reshape(-1, 3)

def planche(imgs, pal, largeur=640):
    from PIL import Image
    x = y = hl = 0
    places = []
    for im in imgs:
        h, l = im.shape
        if x + l > largeur:
            x, y, hl = 0, y + hl + 2, 0
        places.append((x, y)); x += l + 2; hl = max(hl, h)
    H = y + hl
    rgb = np.zeros((max(H, 1), largeur, 3), np.uint8); rgb[:] = (40, 0, 40)
    for im, (x, y) in zip(imgs, places):
        m = im >= 0
        zone = rgb[y:y + im.shape[0], x:x + im.shape[1]]
        zone[m] = pal[im[m]]
    return Image.fromarray(rgb)

if __name__ == "__main__":
    f = Path(sys.argv[1])
    pal = palette_ilbm(f.parent / "GAME.PAL")
    imgs, err = [], 0
    for n, (off, ind, lb, b, ok) in enumerate(blocs(f.read_bytes())):
        offs = collection(b) if b else None
        if not offs:
            print(f"bloc {n}: pas une collection ({len(b)} octets, debut {b[:12].hex()})"); continue
        for o in offs:
            try:
                imgs.append(image(b, o)[0])
            except Exception as e:
                err += 1
                if err < 4: print(f"bloc {n} image a {o:#x}: {e}")
    print(f"{len(imgs)} images, {err} erreurs")
    if len(sys.argv) > 2 and imgs:
        planche(imgs, pal).save(sys.argv[2])
