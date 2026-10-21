#!/usr/bin/env python3
# Test de src/echelle.i (68030) contre le modele echelle.py (lui-meme verifie contre l'original) :
#   test_echelle.py cas [N] [GRAINE] [SMIN SMAX [DROITS]] : tire N cas (echelles de SMIN a SMAX - 1 ;
#     DROITS = 1 : 30 % d'angles 0, 90, 180, 270) de reduction tournee (images de la copie GOG,
#     echelles, angles, miroirs, decoupes, etat) -> build/data/echt.bin (inclus par ECHT.PRG,
#     jamais diffuse) et build/data/echt_cas.json ;
#   test_echelle.py comparer [BPP] : lit emu/hd/ECHT.BIN (ecrit par ECHT.PRG : par cas, le tampon
#     puis l'etat) et compare cas par cas au modele.
# Format de echt.bin (gros-boutiste) : nombre de cas (mot), |cos| puis |sin| (2 x 360 octets),
# cas (24 octets : offset de l'image (long), x, y, s, angle, drapeaux, x0, y0, x1, y1, etat),
# images au format prepare de echelle.i (etendues droite, gauche, haut, bas ; segments n, x, y,
# pixels arrondis a pair ; 0).
import json
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import echelle
from conteneur import blocs
from images import collection, image, mot

RACINE = echelle._RACINE
G = RACINE / "orig/gog/GAMEDAT"
DATA = RACINE / "build/data"
L, H = 320, 200


def mots(*v):
    return b"".join(int(x).to_bytes(2, "big", signed=x < 0) for x in v)


def image_preparee(bloc, o):
    """Format prepare (echelle.i) : segments dans l'ordre des lignes, sans RLE."""
    segs = echelle.lignes(bloc, o)
    ys = [y for y, _, _ in segs]
    assert ys == sorted(ys), "segments hors de l'ordre des lignes"
    out = mots(*(mot(bloc, o + 2 * j, True) for j in range(4)))
    for y, x, px in segs:
        out += mots(len(px), x, y) + px + (b"\0" if len(px) & 1 else b"")
    return out + mots(0)


def images():
    bls = []
    for f in ["SHIP.V04", "SHIP.V07", "SHIP.V15", "SHIP.V05", "OBJECTS.VGA"]:
        for _, _, _, b, _ in blocs((G / f).read_bytes()):
            if b and collection(b) and all(image(b, o)[0].shape[1] < 256 for o in collection(b)):
                bls.append((f, b))
    return bls


def tirer(n, graine, smin=2, smax=256, droits=0):
    rng = np.random.default_rng(graine)
    bls = images()
    cas = []
    for k in range(n):
        j = int(rng.integers(len(bls)))
        idx = int(rng.integers(len(collection(bls[j][1]))))
        a = int(rng.choice([a for a in range(1, 360) if a % 90]))
        if droits and rng.random() < 0.3:      # angles 0, 90, 180, 270
            a = int(rng.choice([0, 90, 180, 270]))
        c = dict(bloc=j, index=idx, s=int(rng.integers(smin, smax)), angle=a,
                 drap=int(rng.choice([0, 0x10, 0x20, 0x30])), etat=int(rng.choice([0, 2])))
        r = rng.random()
        if r < 0.3:                             # sans decoupe (plein ecran)
            c["clip"] = [0, 0, L - 1, H - 1]
            c["x"], c["y"] = int(rng.integers(40, 280)), int(rng.integers(30, 170))
        else:                                   # rectangle quelconque, position pres d'un bord
            cl = [int(rng.integers(20, 150)), int(rng.integers(10, 90)), int(rng.integers(160, 300)),
                  int(rng.integers(100, 190))]
            c["clip"] = cl
            c["x"] = int(rng.choice([cl[0], cl[2]]) + rng.integers(-40, 40))
            c["y"] = int(rng.choice([cl[1], cl[3]]) + rng.integers(-40, 40))
        cas.append(c)
    return cas


def ecrire_cas(n, graine, smin=2, smax=256, droits=0):
    cas = tirer(n, graine, smin, smax, droits)
    bls = images()
    COS, SIN = echelle.tables_trigo()
    tete = mots(len(cas)) + bytes(COS) + bytes(SIN)
    imgs, offs = b"", {}
    for c in cas:
        cle = (c["bloc"], c["index"])
        if cle not in offs:
            offs[cle] = len(imgs)
            b = bls[c["bloc"]][1]
            imgs += image_preparee(b, collection(b)[c["index"]])
    base = len(tete) + 24 * len(cas)
    corps = b""
    for c in cas:
        corps += (base + offs[(c["bloc"], c["index"])]).to_bytes(4, "big")
        corps += mots(c["x"], c["y"], c["s"], c["angle"], c["drap"], *c["clip"], c["etat"])
    DATA.mkdir(parents=True, exist_ok=True)
    (DATA / "echt.bin").write_bytes(tete + corps + imgs)
    (DATA / "echt_cas.json").write_text(json.dumps(cas))
    print(f"{len(cas)} cas, {len(offs)} images, {len(tete + corps + imgs)} octets")


def attendu(c, bls):
    b = bls[c["bloc"]][1]
    ecran = np.full((H, L), 0xFF, np.uint8)
    e = echelle.dessiner(ecran, b, c["index"], c["x"], c["y"], c["s"], c["angle"], c["drap"],
                         tuple(c["clip"]), c["etat"])
    return ecran, e


def comparer(bpp=1):
    cas = json.loads((DATA / "echt_cas.json").read_text())
    bls = images()
    brut = (RACINE / "emu/hd/ECHT.BIN").read_bytes()
    taille = L * H * bpp + 2
    if len(brut) != taille * len(cas):
        print(f"ECHT.BIN : {len(brut)} octets, {taille * len(cas)} attendus (programme interrompu ?)")
    faux = 0
    n = min(len(cas), len(brut) // taille)
    for k in range(n):
        bloc = brut[k * taille:(k + 1) * taille]
        if bpp == 1:
            moi = np.frombuffer(bloc[:-2], np.uint8).reshape(H, L)
        else:
            moi = np.frombuffer(bloc[:-2], ">u2").reshape(H, L).astype(np.int32)
        e68 = int.from_bytes(bloc[-2:], "big")
        ref, e = attendu(cas[k], bls)
        d = int((moi != ref).sum())
        if d or e68 != e:
            faux += 1
            if faux <= 5:
                ys, xs = np.nonzero(moi != ref)
                c = cas[k]
                print(f"  cas {k} : {d} pixels, etat {e68} (attendu {e}) ; {c}" +
                      (f" ; zone x {xs.min()}-{xs.max()} y {ys.min()}-{ys.max()}" if d else ""))
    print(f"{n} cas compares, {faux} avec un ecart")
    return faux


if __name__ == "__main__":
    if sys.argv[1] == "cas":
        a = [int(v) for v in sys.argv[2:]]
        ecrire_cas(*(a + [200, 1][len(a):]))
    else:
        sys.exit(1 if comparer(int(sys.argv[2]) if len(sys.argv) > 2 else 1) else 0)
