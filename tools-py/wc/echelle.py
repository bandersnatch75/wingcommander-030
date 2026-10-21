#!/usr/bin/env python3
# Reimplementation de la mise a l'echelle, des miroirs et de la rotation des images de Wing
# Commander (SUPERTM.DRV, bloc 0, entree 0x15e9), comparee pixel par pixel au code original execute
# par supertm.py (Unicorn). Description : docs/analyse.md, "Mise a l'echelle des images".
#
# Domaines verifies (0 ecart) : angle 0 et 180 (tous drapeaux, toutes echelles), angle 90 et 270
# (tous drapeaux, toutes echelles), rotation 1-89 / 181-269 en reduction (tous drapeaux, trace
# decoupe exact compris). A faire : 91-179, agrandissement tourne (NotImplementedError).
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


def _rotation_reduite(ecran, bloc, o, x, y, s, angle, f, clip, etat):
    """Angle 1..89, s < 0x100, drapeaux f (gestionnaires 0x1d55, 0x1d7f, 0x1e46, 0x1e70). Trace en
    avant par accumulateurs 8 bits, cos' = |cos|*s >> 8, sin' de meme :
    - preparation (0x9f8, 0xa76, 0xaf6, 0xb74) : coin de depart = point chaud +- haut*sin' +-
      gauche*cos' (x), +- haut*cos' +- gauche*sin' (y), produits tronques un a un, signes selon f ;
      boite englobante et rejet propres a chacune (etat inchange) ;
    - lignes de l'image (0x1da6 pour f 0/0x10 : x recule a la retenue de dl += sin', y avance a celle
      de dh += cos' ; 0x1e97 pour f 0x20/0x30 : x avance, y recule) ; ligne sautee sans retenue ;
      indicateur de pas secondaire (cs:[0x4aa]) : 1re boucle, comparaison SIGNEE des octets cos' et
      sin' ; 2e boucle, anticipation des retenues suivantes ;
    - dans une ligne (0x1f49 : x+, y+ ; 0x21e4 miroir pour f 0x10/0x30 : x-, y-) : premier pixel
      ecrit, puis un pixel par pas (x : retenue de cos', y : de sin') ; avec l'indicateur, le pixel
      precedent est aussi ecrit au coin d'un pas diagonal (0x2a09 : apres le pas en x ; miroir
      0x2d0d : apres le pas en y) ;
    - boite englobante dans le rectangle de decoupe : trace direct ; sinon trace decoupe
      (_ligne_tournee)."""
    COS, SIN = tables_trigo()
    dr, ga, ha, ba = (mot(bloc, o + 2 * j, True) for j in range(4))
    cl, ch = (COS[angle] * s) >> 8, (SIN[angle] * s) >> 8
    T, G = ha & 0xFF, ga & 0xFF
    tch, tcl, gcl, gch = (T * ch) >> 8, (T * cl) >> 8, (G * cl) >> 8, (G * ch) >> 8
    hn, wn = (ha + ba + 1) & 0xFF, (ga + dr + 1) & 0xFF

    def plafond(v):
        v &= 0xFFFF
        ah = v >> 8
        if v & 0xFF:
            ah = (ah + 1) & 0xFF
        return ah + 1
    hb, lb = plafond(hn * cl + wn * ch), plafond(hn * ch + wn * cl)
    cx0, cy0, cx1, cy1 = clip
    mx, my = bool(f & 0x10), bool(f & 0x20)
    if not mx and not my:                                   # 0x9f8
        bx, bp = x + tch - gcl, y - tcl - gch
        g = bx - (((hn * ch) & 0xFFFF) >> 8) - 1
        rejet = bp > cy1 or bp + hb < cy0 or g > cx1 or g + lb < cx0
        boite = (g, bp, g + lb, bp + hb)
    elif mx and not my:                                     # 0xa76
        bx, bp = x + tch + gcl, y - tcl + gch
        hh = bp - (((wn * ch) & 0xFFFF) >> 8) - 1
        rejet = bx < cx0 or bx - lb > cx1 or hh > cy1 or hh + hb < cy0
        boite = (bx - lb, hh, bx, hh + hb)
    elif my and not mx:                                     # 0xaf6
        bx, bp = x - tch - gcl, y + tcl - gch
        hh = bp - (((hn * cl) & 0xFFFF) >> 8) - 1
        rejet = bx > cx1 or bx + lb < cx0 or hh > cy1 or hh + hb < cy0
        boite = (bx, hh, bx + lb, hh + hb)
    else:                                                   # 0xb74
        bx, bp = x - tch + gcl, y + tcl + gch
        dd = bx + (((hn * ch) & 0xFFFF) >> 8) + 1
        rejet = bp < cy0 or bp - hb > cy1 or dd < cx0 or dd - lb > cx1
        boite = (dd - lb, bp - hb, dd, bp)
    if rejet:
        return etat
    # trace non decoupe si la boite tient dans le rectangle (0x6d8), sinon trace decoupe
    decoupe = not (boite[0] >= cx0 and boite[2] <= cx1 and boite[1] >= cy0 and boite[3] <= cy1)
    sb = lambda v: v - 256 if v >= 128 else v
    cl_lt_ch = sb(cl) < sb(ch)
    sx = -1 if mx else 1                  # sens dans une ligne (x et y)
    segs = lignes(bloc, o)
    dl = dh = 0
    r, nlig, e = -ha, ha + ba + 1, etat
    while True:
        for (yy, xx, px) in segs:
            if yy == r:
                _ligne_tournee(ecran, px, (xx + ga) & 0xFFFF, bx, bp, cl, ch, mx, e, decoupe, clip)
        while True:                       # ligne suivante de l'image
            r += 1
            nlig -= 1
            if nlig == 0:
                return e
            ax = 0
            if not my:                    # 0x1da6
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
            else:                         # 0x1e97 : pas, puis anticipation
                dl += ch
                cx, dl = dl >> 8, dl & 0xFF
                pas = False
                if cx:
                    bx += 1
                    dh += cl
                    cy, dh = dh >> 8, dh & 0xFF
                    if cy:
                        bp -= 1
                    pas = True
                else:
                    dh += cl
                    cy, dh = dh >> 8, dh & 0xFF
                    if cy:
                        bp -= 1
                        pas = True
                if pas:
                    a, b = dl, dh
                    while True:
                        if not cl_lt_ch:          # cl >= ch (signe) : dh d'abord
                            b += cl
                            if b >> 8:
                                ax = 2
                                break
                            b &= 0xFF
                            a += ch
                            if a >> 8:
                                break
                            a &= 0xFF
                        else:
                            a += ch
                            if a >> 8:
                                ax = 2
                                break
                            a &= 0xFF
                            b += cl
                            if b >> 8:
                                break
                            b &= 0xFF
                    break
        e = ax


def _ligne_tournee(ecran, px, c0, bx, bp, cl, ch, miroir, e, decoupe, clip):
    """Une ligne de l'image tournee (0x1f49 / 0x21e4, decoupes 0x1fe3 / 0x227e ; pixels : 0x29a7,
    0x2a09, 0x2cab, 0x2d0d ; decoupes 0x29cd, 0x2a32, 0x2cd1, 0x2d41). sx = +1 (x+, y+) ou -1 (miroir)."""
    sx = -1 if miroir else 1
    p, q = (c0 & 0xFF) * cl, (c0 & 0xFF) * ch
    X, fx, Y, fy = bx + sx * (p >> 8), p & 0xFF, bp + sx * (q >> 8), q & 0xFF
    n = len(px)
    i0 = 0
    cpt = None                                   # compteurs colonnes / lignes restantes (decoupe)
    retro = False                                # remonter les pixels sautes (coin d'entree)
    if decoupe:
        cx0, cy0, cx1, cy1 = clip
        d552, d554 = max(cl, 1), max(ch, 1)
        dra = 0

        def avance(k, X, fx, Y, fy):
            a = (k & 0xFF) * cl + fx
            b = (k & 0xFF) * ch + fy
            return X + sx * (a >> 8), a & 0xFF, Y + sx * (b >> 8), b & 0xFF

        def saut(d, f, div):
            num = (d << 8) - f
            k = num // div
            return k + (1 if num % div else 0)
        if not miroir:
            if X > cx1:
                return
            if X < cx0:
                dra |= 1
                k = saut(cx0 - X, fx, d552)
                i0 += k
                n -= k
                if n <= 0:
                    return
                X, fx, Y, fy = avance(k, X, fx, Y, fy)
            if Y > cy1:
                return
            if Y < cy0:
                k = saut(cy0 - Y, fy, d554)
                i0 += k
                n -= k
                if n <= 0:
                    return
                b = (k & 0xFF) * ch + fy
                Y, fy = Y + (b >> 8), b & 0xFF
                a = (k & 0xFF) * cl + fx
                X, fx = X + (a >> 8), a & 0xFF
                dra |= 2
            c56f = cx1 + 1 - X
            if c56f <= 0:
                return
            fin_x = X + ((((n & 0xFF) * cl) + fx) & 0xFFFF) // 256
            if fin_x < cx0:
                return
            if fin_x > cx1:
                dra |= 4
            c571 = cy1 + 1 - Y
            if c571 <= 0:
                return
            fin_y = Y + ((((n & 0xFF) * ch) + fy) & 0xFFFF) // 256
            if fin_y < cy0:
                return
            if fin_y > cy1:
                dra |= 8
            sortie = dra & 0xC
            if e == 2:
                if dra & 1:
                    retro = Y != cy0
                    cpt = [c56f, c571]
                elif sortie:
                    cpt = [c56f, c571]
            elif sortie:
                cpt = [c56f, c571]
        else:
            if X < cx0:
                return
            if X > cx1:
                dra |= 4
                k = saut(X - cx1, fx, d552)
                i0 += k
                n -= k
                if n <= 0:
                    return
                X, fx, Y, fy = avance(k, X, fx, Y, fy)
            if Y < cy0:
                return
            if Y > cy1:
                k = saut(Y - cy1, fy, d554)
                i0 += k
                n -= k
                if n <= 0:
                    return
                b = (k & 0xFF) * ch + fy
                Y, fy = Y - (b >> 8), b & 0xFF
                a = (k & 0xFF) * cl + fx
                X, fx = X - (a >> 8), a & 0xFF
                dra |= 8
            c56f = X + 1 - cx0
            if c56f <= 0:
                return
            fin_x = X - ((((n & 0xFF) * cl) + fx) & 0xFFFF) // 256
            if fin_x > cx1:
                return
            if fin_x < cx0:
                dra |= 1
            c571 = Y + 1 - cy0
            if c571 <= 0:
                return
            fin_y = Y - ((((n & 0xFF) * ch) + fy) & 0xFFFF) // 256
            if fin_y > cy1:
                return
            if fin_y < cy0:
                dra |= 2
            sortie = dra & 3
            if e == 2:
                if dra & 8:
                    retro = X < cx1                       # (bp = x dans le trace miroir)
                    cpt = [c56f, c571]
                elif sortie:
                    cpt = [c56f, c571]
            elif sortie:
                cpt = [c56f, c571]
    n &= 0xFF
    if n == 0:
        return
    if retro:                                    # le pas d'entree etait-il diagonal ?
        a, b, j = fx, fy, i0
        while True:
            j -= 1
            a -= cl
            if a < 0:
                a &= 0xFF
                b -= ch
                if b < 0:
                    if miroir:
                        ecran[Y, X + 1] = px[j]
                    else:
                        ecran[Y - 1, X] = px[j]
                break
            b -= ch
            if b < 0:
                break
    ecran[Y, X] = px[i0]
    al = px[i0]
    for i in range(i0 + 1, i0 + n):
        fx += cl
        cx, fx = fx >> 8, fx & 0xFF
        if cx:
            fy += ch
            cy, fy = fy >> 8, fy & 0xFF
            if not miroir or e != 2:
                if cpt is not None:
                    cpt[0] -= 1
                    if cpt[0] <= 0:
                        return
                X += sx
                if cy:
                    if e == 2:
                        ecran[Y, X] = al
                    if cpt is not None and (e != 2 or True):
                        cpt[1] -= 1
                        if cpt[1] <= 0:
                            return
                    Y += sx
            else:                                # remplissage miroir : pas en y d'abord
                if cy:
                    if cpt is not None:
                        cpt[1] -= 1
                        if cpt[1] <= 0:
                            return
                    Y += sx
                    ecran[Y, X] = al
                if cpt is not None:
                    cpt[0] -= 1
                    if cpt[0] <= 0:
                        return
                X += sx
            ecran[Y, X] = px[i]
            al = px[i]
        else:
            fy += ch
            cy, fy = fy >> 8, fy & 0xFF
            if cy:
                if cpt is not None:
                    cpt[1] -= 1
                    if cpt[1] <= 0:
                        return
                Y += sx
                ecran[Y, X] = px[i]
                al = px[i]
            elif e == 2:
                al = px[i]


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
    if a < 90 and s < 0x100:
        return _rotation_reduite(ecran, bloc, o, x, y, s, a, f, clip, etat)
    raise NotImplementedError(f"angle {angle}, echelle {s:#x}, drapeaux {drapeaux:#x}")


# --- verification -------------------------------------------------------------------------------

DOMAINES = {   # nom : (echelles, angles, drapeaux)
    "0 degre": ((1, 1024), [0], [0]),
    "miroirs a 0 degre": ((1, 1024), [0], [0x10, 0x20, 0x30]),
    "180 degres": ((1, 1024), [180], [0, 0x10, 0x20, 0x30]),
    "90 et 270 degres": ((1, 1024), [90, 270], [0, 0x10, 0x20, 0x30]),
    "rotation reduite 1-89": ((1, 256), list(range(1, 90)), [0]),
    "rotation reduite 1-89, miroirs": ((1, 256), list(range(1, 90)) + list(range(181, 270)), [0, 0x10, 0x20, 0x30]),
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
