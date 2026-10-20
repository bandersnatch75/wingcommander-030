#!/usr/bin/env python3
# Reimplementation de la mise a l'echelle, des miroirs et de la rotation des images de Wing
# Commander (SUPERTM.DRV, bloc 0, entree 0x15e9), comparee pixel par pixel au code original execute
# par supertm.py (Unicorn). Description : docs/analyse.md, "Mise a l'echelle des images".
#
# Domaines verifies (0 ecart) : angle 0 et 180 (tous drapeaux, toutes echelles), angle 90 et 270
# (tous drapeaux, toutes echelles), rotation 1-89 / 181-269 en reduction sans drapeau (hors coins
# du rectangle de decoupe). A faire : 91-179, agrandissement tourne, rotation avec drapeaux, trace
# decoupe exact de la rotation (NotImplementedError).
#
# Aiguillage de l'original : angle >= 180 -> angle - 180 et drapeaux ^ 0x30 (demi-tour = deux
# miroirs) ; drapeaux 0x10 = miroir horizontal, 0x20 = vertical ; s < 0x100 : reduction (un pixel
# ecrit par retenue d'un accumulateur 8 bits), sinon agrandissement ; s = 0x100 sans angle ni
# drapeau : copie directe (meme resultat que la regle).
#
# Etat : la rotation garde d'un appel a l'autre un indicateur (cs:[0x4aa] : pas secondaire de la
# ligne precedente) ; dessiner() le prend et le rend (etat).
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from conteneur import blocs
from images import collection, image, mot

L, H = 320, 200
_RACINE = Path(__file__).resolve().parents[2]
_TABLES = None


def tables_trigo():
    """|cos| et |sin| de l'original (octets, 255 = 1), lus dans SUPERTM.DRV du joueur."""
    global _TABLES
    if _TABLES is None:
        c = blocs((_RACINE / "orig/gog/GAMEDAT/SUPERTM.DRV").read_bytes())[0][3]
        _TABLES = ([c[0x10 + a] for a in range(360)], [c[0x6a + a] for a in range(360)])
    return _TABLES


# --- axes (angles 0 et 90) -------------------------------------------------------------------

def axe(p, e_avant, e_arriere, n, s, miroir):
    """Intervalles d'ecran [a, b[ des indices 0..n-1 d'un axe a 0 degre (reduction et agrandissement ;
    miroir : part de l'etendue opposee, ecrit depuis la borne, +1 en reduction, -1 en agrandissement)."""
    E = e_arriere if miroir else e_avant
    P = E * s
    d0, acc = p - (P >> 8), (-P) & 0xFF
    u = [((i * s + acc) >> 8, ((i + 1) * s + acc) >> 8) for i in range(n)]
    if not miroir:
        return [(d0 + a, d0 + b) for a, b in u]
    rb = d0 + ((n * s + acc) >> 8) + (1 if s < 0x100 else -1)
    return [(rb - b + 1, rb - a + 1) for a, b in u]


def axe_90_agrandi(p, E, n, s, plus1, recul):
    """Axe d'un quart de tour en agrandissement (preparation 0x11b5 et variantes : fraction non
    inversee, etendue + 1 pour x ; recul : trace depuis la borne vers l'arriere)."""
    P = (E + plus1) * s
    d0, acc = p - (P >> 8), P & 0xFF
    A = [(i * s + acc) >> 8 for i in range(n + 1)]
    if not recul:
        return [(d0 + A[i], d0 + A[i + 1]) for i in range(n)]
    S = d0 + ((n * s + acc) >> 8)
    return [(S - A[i + 1], S - A[i]) for i in range(n)]


# combinaisons trouvees par recherche systematique, verifiees contre l'original
# reduction : (x : etendues (haut,bas) ou (bas,haut), miroir ; y : (gauche,droite) ou inverse, miroir)
_Q_REDUC = {0x00: (0, 1, 0, 0), 0x10: (1, 1, 1, 1), 0x20: (1, 0, 1, 0), 0x30: (0, 0, 0, 1)}
# agrandissement : (x : etendue haut/bas, recul ; y : etendue gauche/droite, recul)
_Q_AGR = {0x00: (1, 1, 0, 0), 0x10: (0, 1, 0, 1), 0x20: (1, 0, 1, 0), 0x30: (0, 0, 1, 1)}


def _remplir(ecran, im, px, py, clip, transpose):
    cx0, cy0, cx1, cy1 = clip
    for r in range(im.shape[0]):
        for c in range(im.shape[1]):
            v = im[r, c]
            if v < 0:
                continue
            (xa, xb), (ya, yb) = (px[r], py[c]) if transpose else (px[c], py[r])
            xa, xb, ya, yb = max(xa, cx0), min(xb, cx1 + 1), max(ya, cy0), min(yb, cy1 + 1)
            if xa < xb and ya < yb:
                ecran[ya:yb, xa:xb] = v


# --- rotation 1..89 ---------------------------------------------------------------------------

def lignes(bloc, o):
    """Segments de l'image dans l'ordre du fichier : (y, x, pixels)."""
    i = o + 8
    out = []
    while True:
        cle = mot(bloc, i)
        if cle == 0:
            break
        x, y = mot(bloc, i + 2, True), mot(bloc, i + 4, True)
        i += 6
        n = cle >> 1
        if cle & 1:
            px = bytearray()
            while len(px) < n:
                c = bloc[i]
                i += 1
                if c & 1:
                    px += bytes([bloc[i]]) * (c >> 1)
                    i += 1
                else:
                    px += bloc[i:i + (c >> 1)]
                    i += c >> 1
        else:
            px = bloc[i:i + n]
            i += n
        out.append((y, x, bytes(px[:n])))
    return out


class _Decoupe:
    def __init__(self, ecran, clip):
        self.e, self.c = ecran, clip

    def __setitem__(self, k, v):
        y, x = k
        x0, y0, x1, y1 = self.c
        if x0 <= x <= x1 and y0 <= y <= y1:
            self.e[y, x] = v


def _rotation_reduite(ecran, bloc, o, x, y, s, angle, clip, etat):
    """Angle 1..89, s < 0x100, sans drapeau (gestionnaire 0x1d55 ; 0x986, 0x9f8, 0x1f49, 0x29a7,
    0x2a09). Trace en avant : le depart de chaque ligne de l'image avance par deux accumulateurs
    8 bits (x recule a la retenue de dl += sin', y avance a celle de dh += cos', ligne sautee sans
    retenue) ; dans une ligne, x avance a la retenue de cos', y a celle de sin', un pixel ecrit par
    pas ; le pas secondaire de la ligne (comparaison SIGNEE des octets cos' et sin') fait boucher
    les trous. Trace decoupe : approche (ecritures hors du rectangle ignorees ; l'original differe
    d'un pixel dans quelques coins)."""
    COS, SIN = tables_trigo()
    dr, ga, ha, ba = (mot(bloc, o + 2 * j, True) for j in range(4))
    cl, ch = (COS[angle] * s) >> 8, (SIN[angle] * s) >> 8
    bx = x + ((ha * ch) >> 8) - ((ga * cl) >> 8)
    bp = y - ((ha * cl) >> 8) - ((ga * ch) >> 8)
    hn, wn = (ha + ba + 1) & 0xFF, (ga + dr + 1) & 0xFF

    def plafond(v):
        v &= 0xFFFF
        ah = v >> 8
        if v & 0xFF:
            ah = (ah + 1) & 0xFF
        return ah + 1
    cx0, cy0, cx1, cy1 = clip                       # rejet par la boite englobante (etat garde)
    if bp > cy1 or bp + plafond(hn * cl + wn * ch) < cy0:
        return etat
    g = bx - (((hn * ch) & 0xFFFF) >> 8) - 1
    if g > cx1 or g + plafond(hn * ch + wn * cl) < cx0:
        return etat
    ecran = _Decoupe(ecran, clip)
    sb = lambda v: v - 256 if v >= 128 else v
    cl_lt_ch = sb(cl) < sb(ch)
    segs = lignes(bloc, o)
    dl = dh = 0
    r, nlig, e = -ha, ha + ba + 1, etat
    while True:
        for (yy, xx, px) in segs:
            if yy != r:
                continue
            c0 = (xx + ga) & 0xFF
            p, q = c0 * cl, c0 * ch
            X, fx, Y, fy = bx + (p >> 8), p & 0xFF, bp + (q >> 8), q & 0xFF
            n = len(px) & 0xFF
            if n == 0:
                continue
            ecran[Y, X] = px[0]
            al = px[0]
            for i in range(1, n):
                fx += cl
                cx, fx = fx >> 8, fx & 0xFF
                if cx:
                    X += 1
                    fy += ch
                    cy, fy = fy >> 8, fy & 0xFF
                    if cy:
                        if e == 2:
                            ecran[Y, X] = al
                        Y += 1
                    ecran[Y, X] = px[i]
                    al = px[i]
                else:
                    fy += ch
                    cy, fy = fy >> 8, fy & 0xFF
                    if cy:
                        Y += 1
                        ecran[Y, X] = px[i]
                        al = px[i]
                    elif e == 2:
                        al = px[i]
        while True:
            r += 1
            nlig -= 1
            if nlig == 0:
                return e
            ax = 0
            dl += ch
            cx, dl = dl >> 8, dl & 0xFF
            if cx:
                bx -= 1
                ax = 0 if cl_lt_ch else 2
                dh += cl
                cy, dh = dh >> 8, dh & 0xFF
                if cy:
                    bp += 1
                    if cl_lt_ch:
                        ax = 2
                break
            dh += cl
            cy, dh = dh >> 8, dh & 0xFF
            if cy:
                bp += 1
                if cl_lt_ch:
                    ax = 2
                break
        e = ax


# --- point d'entree -----------------------------------------------------------------------------

def dessiner(ecran, bloc, index, x, y, s, angle=0, drapeaux=0, clip=(0, 0, L - 1, H - 1), etat=0):
    """Comme l'entree 0x15e9 de SUPERTM.DRV. Rend l'etat (indicateur de la rotation)."""
    o = collection(bloc)[index]
    dr, ga, ha, ba = (mot(bloc, o + 2 * k, True) for k in range(4))
    a = angle + 360 if angle < 0 else angle
    f = drapeaux & 0x30
    if a >= 180:
        a -= 180
        f ^= 0x30
    if a == 0 or a == 90:
        im = image(bloc, o)[0]
        if a == 0:
            px = axe(x, ga, dr, im.shape[1], s, bool(f & 0x10))
            py = axe(y, ha, ba, im.shape[0], s, bool(f & 0x20))
            _remplir(ecran, im, px, py, clip, False)
        elif s < 0x100:
            ex, mx, ey, my = _Q_REDUC[f]
            A, B = (ha, ba) if ex == 0 else (ba, ha)
            C, D = (ga, dr) if ey == 0 else (dr, ga)
            px = axe(x, A, B, im.shape[0], s, bool(mx))
            py = axe(y, C, D, im.shape[1], s, bool(my))
            _remplir(ecran, im, px, py, clip, True)
        else:
            ex, rx, ey, ry = _Q_AGR[f]
            px = axe_90_agrandi(x, (ha, ba)[ex], im.shape[0], s, 1, rx)
            py = axe_90_agrandi(y, (ga, dr)[ey], im.shape[1], s, 0, ry)
            _remplir(ecran, im, px, py, clip, True)
        return etat
    if a < 90 and s < 0x100 and f == 0:
        return _rotation_reduite(ecran, bloc, o, x, y, s, a, clip, etat)
    raise NotImplementedError(f"angle {angle}, echelle {s:#x}, drapeaux {drapeaux:#x}")


# --- verification -------------------------------------------------------------------------------

DOMAINES = {   # nom : (echelles, angles, drapeaux)
    "0 degre": ((1, 1024), [0], [0]),
    "miroirs a 0 degre": ((1, 1024), [0], [0x10, 0x20, 0x30]),
    "180 degres": ((1, 1024), [180], [0, 0x10, 0x20, 0x30]),
    "90 et 270 degres": ((1, 1024), [90, 270], [0, 0x10, 0x20, 0x30]),
    "rotation reduite 1-89": ((1, 256), list(range(1, 90)), [0]),
    "rotation reduite 181-269 (= 1-89 + 0x30)": ((1, 256), list(range(181, 270)), [0x30]),
}


def verifier(nom, n=100, graine=1, decoupe=True):
    from supertm import Pilote
    pil = Pilote(_RACINE / "orig/gog/GAMEDAT/SUPERTM.DRV")
    G = _RACINE / "orig/gog/GAMEDAT"
    bls = []
    for f in ["SHIP.V04", "SHIP.V07", "SHIP.V15", "SHIP.V05", "OBJECTS.VGA"]:
        for _, _, _, b, _ in blocs((G / f).read_bytes()):
            # moins de 256 pixels de large : le pilote compte les pixels d'une ligne sur 8 bits
            if b and collection(b) and all(image(b, o)[0].shape[1] < 256 for o in collection(b)):
                bls.append(b)
    echelles, angles, drapeaux = DOMAINES[nom]
    rng = np.random.default_rng(graine)
    faux = []
    for k in range(n):
        b = bls[rng.integers(len(bls))]
        idx = int(rng.integers(len(collection(b))))
        s = int(rng.integers(*echelles))
        a = int(angles[rng.integers(len(angles))])
        f = int(drapeaux[rng.integers(len(drapeaux))])
        e = int(rng.choice([0, 2]))
        x, y = int(rng.integers(40, 280)), int(rng.integers(30, 170))
        clip = (int(rng.integers(0, 100)), int(rng.integers(0, 60)), int(rng.integers(200, 320)),
                int(rng.integers(120, 200))) if decoupe and rng.random() < 0.5 else (0, 0, L - 1, H - 1)
        ref = pil.dessiner(b, idx, x, y, echelle=s, angle=a, drapeaux=f, clip=clip, etat=e)
        moi = np.full((H, L), 0xFF, np.uint8)
        e2 = dessiner(moi, b, idx, x, y, s, a, f, clip, e)
        d = int((ref != moi).sum())
        if d or e2 != pil.etat:
            faux.append((s, a, f, x, y, clip, d))
    print(f"{nom} : {n} cas, {len(faux)} avec un ecart" + (f" (ex. {faux[0]})" if faux else ""))
    return faux


if __name__ == "__main__":
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 100
    for nom in DOMAINES:
        verifier(nom, n=n)
