#!/usr/bin/env python3
# Reimplementation de la mise a l'echelle, des miroirs et de la rotation des images de Wing
# Commander (SUPERTM.DRV, bloc 0, entree 0x15e9), comparee pixel par pixel au code original execute
# par supertm.py (Unicorn). Description : docs/analysis.md, "Mise a l'echelle des images".
#
# Domaines verifies (0 ecart) : angle 0 et 180 (tous drapeaux, toutes echelles), angle 90 et 270
# (tous drapeaux, toutes echelles), rotation de tout angle en reduction (tous drapeaux, trace
# decoupe exact compris), rotation en agrandissement (tous drapeaux, traces decoupes compris :
# agrandi_decoupe.py). Etat garde d'un appel a l'autre compris.
#
# Aiguillage de l'original : angle >= 180 -> angle - 180 et drapeaux ^ 0x30 (demi-tour = deux
# miroirs) ; drapeaux 0x10 = miroir horizontal, 0x20 = vertical ; s < 0x100 : reduction (un pixel
# ecrit par retenue d'un accumulateur 8 bits), sinon agrandissement ; s = 0x100 without angle ni
# drapeau : copie directe (meme resultat que la regle).
#
# Effacement (entree 1, 0x1532) : boite englobante de 0x708 (boite()) remplie ; TM.DRV (images without
# echelle de la poussiere et des objets lointains) : entree 6 = dessiner() a s = 0x100, entree 9 =
# effacer_tm() (verifier_effacements : 0 ecart).
#
# Etat : la rotation garde d'un appel a l'autre un indicateur (cs:[0x4aa] : pas secondaire de la
# ligne precedente) ; dessiner() le prend et le rend (etat).
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from conteneur import blocs
from images import collection, image, mot
from agrandi_decoupe import TRACES as TRACES_DECOUPES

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

def axis(p, e_avant, e_arriere, n, s, miroir):
    """Intervalles d'ecran [a, b[ des indices 0..n-1 d'un axis a 0 degre (reduction et agrandissement ;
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


def _quart_agrandi_decoupe(ecran, bloc, o, px, py, acc, s, recul, clip):
    """Quart de tour en agrandissement, image hors du rectangle (traces 0x5860, vers le bas, et
    0x5a02, vers le haut) : comme _remplir, sauf que le nombre de pixels d'un segment restant apres
    la decoupe est teste comme un octet signe (or ah,ah / jle) : a 128 et plus, le segment n'est pas
    trace ; seul le pixel coupe par le bord d'arrivee l'est (s'il y en a un), avec la valeur du
    premier pixel, depuis le debut du segment. Calculs dans le sens du trace (t = y ou -y)."""
    cx0, cy0, cx1, cy1 = clip
    ga, ha = mot(bloc, o + 2, True), mot(bloc, o + 4, True)
    proche, loin = (-cy1, -cy0) if recul else (cy0, cy1)
    for yy, xx, pix in lignes(bloc, o):
        r, c0, n = yy + ha, xx + ga, len(pix)
        xa, xb = max(px[r][0], cx0), min(px[r][1], cx1 + 1)
        if xa >= xb:
            continue
        if recul:
            st = [1 - py[c0 + j][1] for j in range(n)] + [1 - py[c0 + n - 1][0]]
        else:
            st = [py[c0 + j][0] for j in range(n)] + [py[c0 + n - 1][1]]
        y0, cl = st[0], (c0 * s + acc) & 0xFF
        if y0 > loin or st[n] < proche:
            continue
        k, partiel = n, False
        if st[n] > loin:
            k, reste = divmod(((loin + 1 - y0) << 8) - cl, s)
            partiel = reste != 0
        q = ((proche - y0) << 8) - cl
        q = q // s if y0 < proche else 0
        reste_px = (k - q) & 0xFF
        if reste_px and reste_px < 128:
            j0, j1 = q, k + (1 if partiel else 0)
            for j in range(j0, j1):
                a, b = max(st[j], proche), min(st[j + 1], loin + 1)
                for t in range(a, b):
                    ecran[-t if recul else t, xa:xb] = pix[j]
        elif partiel:
            nb = ((loin + 1 - st[k]) & 0xFF) or 256
            t0 = max(y0, proche)
            for t in range(t0, t0 + nb):
                yv = -t if recul else t
                if 0 <= yv < H:
                    ecran[yv, xa:xb] = pix[q]


# --- rotation en reduction ----------------------------------------------------------------------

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


# Gestionnaires de la rotation en reduction (table cs:0x4ac) : par (quadrant, drapeaux) :
# preparation, boucle des lignes de l'image (pas en x, pas en y, choix de l'indicateur), sens du
# trace dans une ligne (sx, sy).
#   quadrant 1 = 1..89 (0x1d55, 0x1d7f, 0x1e46, 0x1e70), 2 = 91..179 (0x3403, 0x342d, 0x3506, 0x3530)
_ROT = {
    (1, 0x00): ("9f8", (-1, +1, "cmp"), (+1, +1)),
    (1, 0x10): ("a76", (-1, +1, "cmp"), (-1, -1)),
    (1, 0x20): ("af6", (+1, -1, "anticipe"), (+1, +1)),
    (1, 0x30): ("b74", (+1, -1, "anticipe"), (-1, -1)),
    (2, 0x00): ("bf2", (-1, -1, "anticipe"), (-1, +1)),
    (2, 0x10): ("c72", (-1, -1, "anticipe"), (+1, -1)),
    (2, 0x20): ("cf0", (+1, +1, "cmp"), (-1, +1)),
    (2, 0x30): ("d6c", (+1, +1, "cmp"), (+1, -1)),
}


def _rotation_reduite(ecran, bloc, o, x, y, s, angle, f, clip, etat, boite_seule=False):
    """Angle 1..89 ou 91..179, s < 0x100, drapeaux f. Trace en avant par accumulateurs 8 bits,
    cos' = |cos|*s >> 8, sin' de meme :
    - preparation (0x9f8 ... 0xd6c) : coin de depart = point chaud +- haut*sin' +- gauche*cos' (x),
      +- haut*cos' +- gauche*sin' (y), produits tronques un a un, signes propres a chacune ; boite
      englobante et rejet (etat inchange) ;
    - lignes de l'image : a la retenue de dl += sin', x avance de rx ; a celle de dh += cos', y de
      ry ; ligne sautee without retenue ; indicateur de pas secondaire (cs:[0x4aa]) : "cmp" =
      comparaison SIGNEE des octets cos' et sin' (cmp cl,ch / jl), "anticipe" = laquelle des deux
      retenues suivantes vient d'abord ;
    - dans une ligne : _ligne_tournee (sens sx, sy).
    Boite dans le rectangle de decoupe : trace direct ; sinon trace decoupe."""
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

    def m8(a, b):
        return ((a * b) & 0xFFFF) >> 8
    hb, lb = plafond(hn * cl + wn * ch), plafond(hn * ch + wn * cl)
    cx0, cy0, cx1, cy1 = clip
    prep, (rx, ry, mode), (sx, sy) = _ROT[(1 if angle < 90 else 2, f)]
    if prep == "9f8":
        bx, bp = x + tch - gcl, y - tcl - gch
        g = bx - m8(hn, ch) - 1
        boite = (g, bp, g + lb, bp + hb)
        rejet = bp > cy1 or bp + hb < cy0 or g > cx1 or g + lb < cx0
    elif prep == "a76":
        bx, bp = x + tch + gcl, y - tcl + gch
        hh = bp - m8(wn, ch) - 1
        boite = (bx - lb, hh, bx, hh + hb)
        rejet = bx < cx0 or bx - lb > cx1 or hh > cy1 or hh + hb < cy0
    elif prep == "af6":
        bx, bp = x - tch - gcl, y + tcl - gch
        hh = bp - m8(hn, cl) - 1
        boite = (bx, hh, bx + lb, hh + hb)
        rejet = bx > cx1 or bx + lb < cx0 or hh > cy1 or hh + hb < cy0
    elif prep == "b74":
        bx, bp = x - tch + gcl, y + tcl + gch
        dd = bx + m8(hn, ch) + 1
        boite = (dd - lb, bp - hb, dd, bp)
        rejet = bp < cy0 or bp - hb > cy1 or dd < cx0 or dd - lb > cx1
    elif prep == "bf2":
        bx, bp = x + tch + gcl, y + tcl - gch
        hh = bp - m8(hn, cl) - 1
        boite = (bx - lb, hh, bx, hh + hb)
        rejet = bx < cx0 or bx - lb > cx1 or hh > cy1 or hh + hb < cy0
    elif prep == "c72":
        bx, bp = x + tch - gcl, y + tcl + gch
        dd = bx + m8(wn, cl) + 1
        boite = (dd - lb, bp - hb, dd, bp)
        rejet = bp < cy0 or bp - hb > cy1 or dd < cx0 or dd - lb > cx1
    elif prep == "cf0":
        bx, bp = x - tch + gcl, y - tcl - gch
        dd = bx + m8(hn, ch) + 1
        boite = (dd - lb, bp, dd, bp + hb)
        rejet = bp > cy1 or bp + hb < cy0 or dd < cx0 or dd - lb > cx1
    else:                                                   # d6c
        bx, bp = x - tch - gcl, y - tcl + gch
        hh = bp - m8(wn, ch) - 1
        boite = (bx, hh, bx + lb, hh + hb)
        rejet = bx > cx1 or bx + lb < cx0 or hh > cy1 or hh + hb < cy0
    if boite_seule:
        return None if rejet else boite
    if rejet:
        return etat
    decoupe = not (boite[0] >= cx0 and boite[2] <= cx1 and boite[1] >= cy0 and boite[3] <= cy1)
    sb = lambda v: v - 256 if v >= 128 else v
    cl_lt_ch = sb(cl) < sb(ch)
    segs = lignes(bloc, o)
    dl = dh = 0
    r, nlig, e = -ha, ha + ba + 1, etat
    while True:
        for (yy, xx, px) in segs:
            if yy == r:
                _ligne_tournee(ecran, px, (xx + ga) & 0xFFFF, bx, bp, cl, ch, sx, sy, e, decoupe, clip)
        while True:                       # ligne suivante de l'image
            r += 1
            nlig -= 1
            if nlig == 0:
                return e
            ax = 0
            dl += ch
            cx, dl = dl >> 8, dl & 0xFF
            pas = False
            if cx:
                bx += rx
                if mode == "cmp" and not cl_lt_ch:
                    ax = 2
                dh += cl
                cy, dh = dh >> 8, dh & 0xFF
                if cy:
                    bp += ry
                    if mode == "cmp" and cl_lt_ch:
                        ax = 2
                pas = True
            else:
                dh += cl
                cy, dh = dh >> 8, dh & 0xFF
                if cy:
                    bp += ry
                    if mode == "cmp" and cl_lt_ch:
                        ax = 2
                    pas = True
            if not pas:
                continue
            if mode == "anticipe":
                a, b = dl, dh
                while True:
                    if not cl_lt_ch:              # cl >= ch (signe) : dh d'abord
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


def _ligne_tournee(ecran, px, c0, bx, bp, cl, ch, sx, sy, e, decoupe, clip):
    """Une ligne de l'image tournee, dans le sens (sx, sy) : traces 0x1f49 (+,+), 0x21e4 (-,-),
    0x2479 (-,+), 0x2713 (+,-), decoupes 0x1fe3, 0x227e, 0x2515, 0x27af ; routines de pixels
    (0x29a7/0x2a09, 0x2cab/0x2d0d, 0x2bb4/0x2c16, 0x2aa4/0x2b05 et leurs versions decoupees).
    Premier pixel ecrit, puis un pixel par pas (x : retenue de dl += cos', y : de dh += sin').
    Avec l'indicateur (e = 2), le pixel precedent est aussi ecrit au coin d'un pas diagonal : pas en
    x d'abord si sy = +1, en y d'abord si sy = -1.
    Decoupe (cotes : 1 gauche, 2 haut, 4 droite, 8 bas) : entree par le cote de depart de chaque
    axis : saut de k pixels, k = plafond((d*256 - fraction) / max(pas, 1)) ; sortie par le cote
    d'arrivee : compteurs de colonnes / lignes restantes qui arretent la ligne ; avec l'indicateur,
    entree par le cote de l'axis qui bouge d'abord : on remonte les pixels sautes pour reboucher le
    coin d'entree (sauf au bord : Y = haut pour sy = +1 ; X = gauche (+,-) ; X >= droite (-,-))."""
    p, q = (c0 & 0xFF) * cl, (c0 & 0xFF) * ch
    X, fx, Y, fy = bx + sx * (p >> 8), p & 0xFF, bp + sy * (q >> 8), q & 0xFF
    n = len(px)
    i0 = 0
    cpt = None
    retro = False
    xd = sy == 1                                 # remplissage : pas en x d'abord
    if decoupe:
        cx0, cy0, cx1, cy1 = clip
        dra = 0

        def saut(d, f_, div):
            num = (d << 8) - f_
            return num // div + (1 if num % div else 0)
        # axis x
        if sx > 0:
            if X > cx1:
                return
            dx_ent = cx0 - X if X < cx0 else 0
        else:
            if X < cx0:
                return
            dx_ent = X - cx1 if X > cx1 else 0
        if dx_ent > 0:
            dra |= 1 if sx > 0 else 4
            k = saut(dx_ent, fx, max(cl, 1))
            i0 += k
            n -= k
            if n <= 0:
                return
            a, b = (k & 0xFF) * cl + fx, (k & 0xFF) * ch + fy
            X, fx, Y, fy = X + sx * (a >> 8), a & 0xFF, Y + sy * (b >> 8), b & 0xFF
        # axis y
        if sy > 0:
            if Y > cy1:
                return
            dy_ent = cy0 - Y if Y < cy0 else 0
        else:
            if Y < cy0:
                return
            dy_ent = Y - cy1 if Y > cy1 else 0
        if dy_ent > 0:
            k = saut(dy_ent, fy, max(ch, 1))
            i0 += k
            n -= k
            if n <= 0:
                return
            b = (k & 0xFF) * ch + fy
            Y, fy = Y + sy * (b >> 8), b & 0xFF
            a = (k & 0xFF) * cl + fx
            X, fx = X + sx * (a >> 8), a & 0xFF
            dra |= 2 if sy > 0 else 8
        # sorties
        c56f = cx1 + 1 - X if sx > 0 else X + 1 - cx0
        if c56f <= 0:
            return
        fin_x = X + sx * ((((n & 0xFF) * cl + fx) & 0xFFFF) >> 8)
        if (sx > 0 and fin_x < cx0) or (sx < 0 and fin_x > cx1):
            return
        if sx > 0 and fin_x > cx1:
            dra |= 4
        if sx < 0 and fin_x < cx0:
            dra |= 1
        c571 = cy1 + 1 - Y if sy > 0 else Y + 1 - cy0
        if c571 <= 0:
            return
        fin_y = Y + sy * ((((n & 0xFF) * ch + fy) & 0xFFFF) >> 8)
        if (sy > 0 and fin_y < cy0) or (sy < 0 and fin_y > cy1):
            return
        if sy > 0 and fin_y > cy1:
            dra |= 8
        if sy < 0 and fin_y < cy0:
            dra |= 2
        sortie = dra & ((4 if sx > 0 else 1) | (8 if sy > 0 else 2))
        if e == 2:
            ent = (1 if sx > 0 else 4) if xd else 8
            if dra & ent:
                if (sx, sy) in ((1, 1), (-1, 1)):
                    retro = Y != cy0
                elif (sx, sy) == (1, -1):
                    retro = X != cx0
                else:
                    retro = X < cx1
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
                    if xd:
                        ecran[Y - sy, X] = px[j]
                    else:
                        ecran[Y, X - sx] = px[j]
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
            if xd or e != 2:
                if cpt is not None:
                    cpt[0] -= 1
                    if cpt[0] <= 0:
                        return
                X += sx
                if cy:
                    if e == 2:
                        ecran[Y, X] = al
                    if cpt is not None:
                        cpt[1] -= 1
                        if cpt[1] <= 0:
                            return
                    Y += sy
            else:                                # pas en y d'abord
                if cy:
                    if cpt is not None:
                        cpt[1] -= 1
                        if cpt[1] <= 0:
                            return
                    Y += sy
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
                Y += sy
                ecran[Y, X] = px[i]
                al = px[i]
            elif e == 2:
                al = px[i]


# --- rotation en agrandissement ---------------------------------------------------------------
# s >= 0x100 avec un angle (s = 0x100 compris) : autre algorithme (preparation 0xeb4 + 0xf43 ...
# 0x1450 ; boucles 0x3ea3, 0x4023, 0x5fbf, 0x60d3 ; traces 0x411f, 0x4298, 0x5cc1, 0x5e40) :
# cos' = |cos|*s >> 8 et sin' sur 16 bits ; chaque ligne de l'image deplace le depart d'un nombre
# entier de pas (partie entiere + retenue de la fraction, avant ou apres son trace selon la
# boucle) ; dans une ligne, chaque pixel devient un petit parallelogramme : segments horizontaux
# (|cos| < |sin| brut) ou colonnes verticales vers le haut (sinon), dont la longueur et le depart
# avancent par les octets bruts |cos| et |sin| (pas mis a l'echelle). Transcription au niveau des
# registres : retenues, emprunts, sauts signes (jg, jle) et une valeur de registre heritee (octet
# haut de x dans 0x4172) compris. Verifie sur ~440 cas (16 gestionnaires) without decoupe.
# Boite hors du rectangle : traces decoupes (agrandi_decoupe.py), qui ne sont pas "le trace
# entier restreint au rectangle" (entree par un bord le long de la ligne, arrets propres).


def _s8(v):
    v &= 0xFF
    return v - 256 if v >= 128 else v


# (quadrant, drapeaux) -> (preparation, boucle, trace)
AGR = {
    (1, 0x00): ("f43", "A", "41"), (1, 0x10): ("fdf", "A", "42"),
    (1, 0x20): ("107d", "B", "41"), (1, 0x30): ("1119", "B", "42"),
    (2, 0x00): ("127c", "C", "5c"), (2, 0x10): ("131a", "C", "5e"),
    (2, 0x20): ("13b6", "D", "5c"), (2, 0x30): ("1450", "D", "5e"),
}
# trace : (signe de x, signe de y du decalage de depart), routine segments (bl < bh), colonnes
TRACES = {"41": ((+1, +1), "4172", "41fe"), "42": ((-1, -1), "42ef", "438a"),
          "5c": ((-1, +1), "5d16", "5da4"), "5e": ((+1, -1), "5e95", "5f23")}
# routines "segments" (horizontaux vers la droite, une ligne d'ecran apres l'autre) :
#   ah0 : 'X' (octet haut de x : reste de registre) ou 'f' (fraction y) ;
#   ini : (signe des operations, compteur 'ch' ou 'al', arret 'jne' ou 'jg', ch de depart 'f' ou 'al')
#   dy : ligne suivante ; dx : sens du decalage du depart (retenue de dl) ; cl en boucle B : +1/-1
SEG = {
    "4172": dict(ah0="X", ops=+1, cpt="ch", arret="jne", ch0="f", dy=+1, dx=+1, clB=+1),
    "42ef": dict(ah0="f", ops=-1, cpt="al", arret="jg", ch0="al", dy=-1, dx=-1, clB=-1),
    "5d16": dict(ah0="f", ops=-1, cpt="ch", arret="jg", ch0="f", dy=+1, dx=-1, clB=-1),
    "5e95": dict(ah0="f", ops=+1, cpt="ch", arret="jg", ch0="f", dy=-1, dx=+1, clB=+1),
}
# routines "colonnes" (verticales vers le haut, une colonne apres l'autre) :
#   ops : signe des operations d'initialisation ; arret ; dx : colonne suivante ; dyA : sur la
#   retenue de ch (cl += dyA, y += dyA) ; clB
COL = {
    "41fe": dict(ops=-1, arret="jne", dx=+1, dyA=+1, clB=-1),
    "438a": dict(ops=+1, arret="jg", dx=-1, dyA=-1, clB=+1),
    "5da4": dict(ops=-1, arret="jne", dx=-1, dyA=+1, clB=-1),
    "5f23": dict(ops=+1, arret="jne", dx=+1, dyA=-1, clB=+1),
}


def _rotation_agrandie(ecran, bloc, o, x, y, s, angle, f, clip, etat, boite_seule=False):
    """Angle 1..89 ou 91..179, s >= 0x100 : voir l'en-tete de la section."""
    COS, SIN = tables_trigo()
    dr, ga, ha, ba = (mot(bloc, o + 2 * j, True) for j in range(4))
    bl, bh = COS[angle], SIN[angle]
    Cp, Sp = ((bl * s) >> 8) & 0xFFFF, ((bh * s) >> 8) & 0xFFFF
    T, G = ha & 0xFFFF, ga & 0xFFFF
    m16 = lambda a_, b_: ((a_ * b_) >> 8) & 0xFFFF
    tS, tC, gC, gS = m16(T, Sp), m16(T, Cp), m16(G, Cp), m16(G, Sp)
    Hn, Wn = (ha + ba + 1) & 0xFFFF, (ga + dr + 1) & 0xFFFF
    plaf = lambda v: ((v + 0xFF) >> 8) & 0xFFFF
    hb, lb = plaf(Hn * Cp + Wn * Sp), plaf(Hn * Sp + Wn * Cp)
    cx0, cy0, cx1, cy1 = clip
    prep, boucle, trace = AGR[(1 if angle < 90 else 2, f)]
    if prep == "f43":
        bx, bp = x + tS - gC, y - tC - gS
        g = bx - m16(Hn, Sp) - 1
        boite = (g, bp, g + lb, bp + hb)
    elif prep == "fdf":
        bx, bp = x + tS + gC, y - tC + gS
        hh = bp - m16(Wn, Sp) - 1
        boite = (bx - lb, hh, bx, hh + hb)
    elif prep == "107d":
        bx, bp = x - tS - gC, y + tC - gS
        hh = bp - m16(Hn, Cp) - 1
        boite = (bx, hh, bx + lb, hh + hb)
    elif prep == "1119":
        bx, bp = x - tS + gC, y + tC + gS
        dd = bx + m16(Hn, Sp) + 1
        boite = (dd - lb, bp - hb, dd, bp)
    elif prep == "127c":
        bx, bp = x + tS + gC, y + tC - gS
        hh = bp - m16(Hn, Cp) - 1
        boite = (bx - lb, hh, bx, hh + hb)
    elif prep == "131a":
        bx, bp = x + tS - gC, y + tC + gS
        dd = bx + m16(Wn, Cp) + 1
        boite = (dd - lb, bp - hb, dd, bp)
    elif prep == "13b6":
        bx, bp = x - tS + gC, y - tC - gS
        dd = bx + m16(Hn, Sp) + 1
        boite = (dd - lb, bp, dd, bp + hb)
    else:                                       # 1450
        bx, bp = x - tS - gC, y - tC + gS
        hh = bp - m16(Wn, Sp) - 1
        boite = (bx, hh, bx + lb, hh + hb)
    # rejet : la boite est entierement hors du rectangle (meme test que chaque preparation)
    rejet = boite[0] > cx1 or boite[2] < cx0 or boite[1] > cy1 or boite[3] < cy0
    if boite_seule:
        return None if rejet else boite
    if rejet:
        return etat
    decoupe = not (boite[0] >= cx0 and boite[2] <= cx1 and boite[1] >= cy0 and boite[3] <= cy1)
    (sgx, sgy), rseg, rcol = TRACES[trace]
    segs = lignes(bloc, o)
    p548, p54a = bx, bp
    acc_x = acc_y = 0
    r, nlig = -ha, ha + ba + 1
    avant = {"A": True, "B": False, "C": bl < bh, "D": bl >= bh}[boucle]
    mvx, mvy = {"A": (-1, +1), "B": (+1, -1), "C": (-1, -1), "D": (+1, +1)}[boucle]
    if boucle == "D" and bl >= bh:
        p54a -= 1

    plat = ecran.reshape(-1)

    def ecrire(X, Y, v):            # adresse lineaire, comme l'original (x = -1 : fin de la ligne
        a = Y * L + X               # precedente ; hors du tampon : ignore)
        if 0 <= a < L * H:
            plat[a] = v
    while True:
        a = acc_x + (Sp & 0xFF)
        xs = ((Sp >> 8) + (a >> 8)) & 0xFF
        acc_x = a & 0xFF
        b = acc_y + (Cp & 0xFF)
        ys = ((Cp >> 8) + (b >> 8)) & 0xFF
        acc_y = b & 0xFF
        if avant:
            p548 += mvx * xs
            p54a += mvy * ys
        if xs or ys:
            for (yy, xx, px) in segs:
                if yy != r:
                    continue
                c0 = (xx + ga) & 0xFFFF
                u = ((c0 * s) >> 8) & 0xFFFF
                t = u * bh
                f4a7 = t & 0xFF
                Y = p54a + sgy * ((t >> 8) & 0xFFFF)
                t = u * bl
                f4a6 = t & 0xFF
                X = p548 + sgx * ((t >> 8) & 0xFFFF)
                if decoupe:
                    TRACES_DECOUPES[(trace, bl < bh)](ecrire, clip).tracer(
                        px, c0, s, bl, bh, Cp, Sp, p548, p54a, xs, ys)
                elif bl < bh:
                    _segments(ecrire, px, X, Y, f4a6, f4a7, bl, bh, Sp, xs, ys, SEG[rseg])
                else:
                    _colonnes(ecrire, px, X, Y, f4a6, f4a7, bl, bh, Cp, xs, ys, COL[rcol])
        r += 1
        nlig -= 1
        if nlig == 0:
            return etat
        if not avant:
            p548 += mvx * xs
            p54a += mvy * ys


def _ini(cl, ch_or_al, reg_a, reg_d, bl, bh, ops, arret, ordre):
    """Boucle d'initialisation : ordre 'dh' (segments : dh puis ah) ou 'ah' (colonnes)."""
    cpt = ch_or_al
    a, d = reg_a, reg_d
    while True:
        if ordre == "dh":
            v = d + ops * bl
            d = v & 0xFF
            cl = (cl + (1 if (v >> 8) or v < 0 else 0)) & 0xFF
            v = a + ops * bh
            a = v & 0xFF
            c = 1 if (v >> 8) or v < 0 else 0
        else:
            v = a + ops * bh
            a = v & 0xFF
            cl = (cl + (1 if (v >> 8) or v < 0 else 0)) & 0xFF
            v = d + ops * bl
            d = v & 0xFF
            c = 1 if (v >> 8) or v < 0 else 0
        ancien = cpt
        cpt = (cpt - c) & 0xFF
        if arret == "jne":
            if cpt == 0:
                break
        else:
            if not (_s8(ancien) - c > 0):
                break
    return cl, cpt, a, d


def _segments(ecrire, px, X, Y, dl, f4a7, bl, bh, Sp, xs, ys, R):
    n = len(px)
    i = 0
    f55f = f4a7
    a = f55f + (Sp & 0xFF)
    f55f = a & 0xFF
    c559 = ((Sp >> 8) + (a >> 8)) & 0xFF
    ah = ((X >> 8) & 0xFF) if R["ah0"] == "X" else f4a7
    dh = dl
    cl = xs
    cpt = ys
    if cpt:
        cl, cpt, ah, dh = _ini(cl, cpt, ah, dh, bl, bh, R["ops"], R["arret"], "dh")
    ch = f4a7 if R["ch0"] == "f" else cpt
    premier = True
    while True:
        if not premier or _s8(c559) > 0:
            while True:
                v_px = px[i]
                for k in range(cl):
                    ecrire(X + k, Y, v_px)
                Y += R["dy"]
                while True:
                    v = dl + bl
                    dl = v & 0xFF
                    if v >> 8:
                        cl = (cl - R["dx"]) & 0xFF
                        X += R["dx"]
                    v = ch + bh
                    ch = v & 0xFF
                    if v >> 8:
                        break
                while True:
                    v = dh + bl
                    dh = v & 0xFF
                    cl = (cl + R["clB"] * (v >> 8)) & 0xFF
                    v = ah + bh
                    ah = v & 0xFF
                    if v >> 8:
                        break
                c559 = (c559 - 1) & 0xFF
                if c559 == 0:
                    break
        premier = False
        while True:
            i += 1
            a = f55f + (Sp & 0xFF)
            f55f = a & 0xFF
            chv = ((Sp >> 8) + (a >> 8)) & 0xFF
            n -= 1
            if n <= 0:
                return
            if chv != 0:
                break
        c559 = chv


def _colonnes(ecrire, px, X, Y, dl, f4a7, bl, bh, Cp, xs, ys, R):
    n = len(px)
    i = 0
    f55e = dl
    a = f55e + (Cp & 0xFF)
    f55e = a & 0xFF
    c558 = ((Cp >> 8) + (a >> 8)) & 0xFF
    cl, ch = ys, xs
    ah = f4a7
    dh = dl
    if ch:
        cl, ch, ah, dh = _ini(cl, ch, ah, dh, bl, bh, R["ops"], R["arret"], "ah")
    ch = f4a7
    while True:
        if c558 != 0:
            while True:
                al = px[i]
                k, YY = cl, Y
                while True:
                    ecrire(X, YY, al)
                    YY -= 1
                    k = (k - 1) & 0xFF
                    if not _s8(k) > 0:
                        break
                X += R["dx"]
                while True:
                    v = ch + bh
                    ch = v & 0xFF
                    if v >> 8:
                        cl = (cl + R["dyA"]) & 0xFF
                        Y += R["dyA"]
                    v = dl + bl
                    dl = v & 0xFF
                    if v >> 8:
                        break
                while True:
                    v = ah + bh
                    ah = v & 0xFF
                    cl = (cl + R["clB"] * (v >> 8)) & 0xFF
                    v = dh + bl
                    dh = v & 0xFF
                    if v >> 8:
                        break
                c558 = (c558 - 1) & 0xFF
                if c558 == 0:
                    break
        while True:
            i += 1
            a = f55e + (Cp & 0xFF)
            f55e = a & 0xFF
            chv = ((Cp >> 8) + (a >> 8)) & 0xFF
            n -= 1
            if n <= 0:
                return
            if _s8(chv) > 0:
                break
        c558 = chv


# --- point d'entree -----------------------------------------------------------------------------

def dessiner(ecran, bloc, index, x, y, s, angle=0, drapeaux=0, clip=(0, 0, L - 1, H - 1), etat=0):
    """Comme l'entree 0x15e9 de SUPERTM.DRV. Rend l'etat (indicateur de la rotation)."""
    o = collection(bloc)[index]
    dr, ga, ha, ba = (mot(bloc, o + 2 * k, True) for k in range(4))
    a = angle + 360 if angle < 0 else angle
    if a >= 360:                         # (360 : tables de l'original lues au-dela, cos 255, sin 0,
        a -= 360                         #  quadrant 0 : comme 0 ; angle d'une planete de la campagne)
    f = drapeaux & 0x30
    if a >= 180:
        a -= 180
        f ^= 0x30
    if a == 0 or a == 90:
        im = image(bloc, o)[0]
        if a == 0:
            px = axis(x, ga, dr, im.shape[1], s, bool(f & 0x10))
            py = axis(y, ha, ba, im.shape[0], s, bool(f & 0x20))
            _remplir(ecran, im, px, py, clip, False)
        elif s < 0x100:
            ex, mx, ey, my = _Q_REDUC[f]
            A, B = (ha, ba) if ex == 0 else (ba, ha)
            C, D = (ga, dr) if ey == 0 else (dr, ga)
            px = axis(x, A, B, im.shape[0], s, bool(mx))
            py = axis(y, C, D, im.shape[1], s, bool(my))
            _remplir(ecran, im, px, py, clip, True)
        else:
            ex, rx, ey, ry = _Q_AGR[f]
            px = axe_90_agrandi(x, (ha, ba)[ex], im.shape[0], s, 1, rx)
            py = axe_90_agrandi(y, (ga, dr)[ey], im.shape[1], s, 0, ry)
            cx0, cy0, cx1, cy1 = clip
            if (min(u for u, _ in px) >= cx0 and max(v for _, v in px) - 1 <= cx1 and
                    min(u for u, _ in py) >= cy0 and max(v for _, v in py) - 1 <= cy1):
                _remplir(ecran, im, px, py, clip, True)
            else:
                _quart_agrandi_decoupe(ecran, bloc, o, px, py, ((ga, dr)[ey] * s) & 0xFF, s, ry, clip)
        return etat
    if s < 0x100:
        return _rotation_reduite(ecran, bloc, o, x, y, s, a, f, clip, etat)
    return _rotation_agrandie(ecran, bloc, o, x, y, s, a, f, clip, etat)


def boite(bloc, index, x, y, s, angle=0, drapeaux=0, clip=(0, 0, L - 1, H - 1)):
    """Boite englobante (x0, y0, x1, y1, bornes comprises) calculee par 0x708 de SUPERTM.DRV (table
    cs:0x4ec), ou None si elle est hors du rectangle de decoupe (rejet). Angles 0 et 90 : 0x7f8,
    0x8be (reduction : produits 8 bits), 0xdea, 0x11b5 (agrandissement) ; rotations : les
    preparations du trace (_rotation_reduite, _rotation_agrandie)."""
    o = collection(bloc)[index]
    dr, ga, ha, ba = (mot(bloc, o + 2 * k, True) for k in range(4))
    a = angle + 360 if angle < 0 else angle
    if a >= 360:                         # (360 : tables de l'original lues au-dela, cos 255, sin 0,
        a -= 360                         #  quadrant 0 : comme 0 ; angle d'une planete de la campagne)
    f = drapeaux & 0x30
    if a >= 180:
        a -= 180
        f ^= 0x30
    if a not in (0, 90):
        r = _rotation_reduite if s < 0x100 else _rotation_agrandie
        return r(None, bloc, o, x, y, s, a, f, clip, 0, boite_seule=True)
    cx0, cy0, cx1, cy1 = clip
    W, Hh = (dr + ga + 1) & 0xFFFF, (ha + ba + 1) & 0xFFFF
    s16 = lambda v: (v & 0xFFFF) - 0x10000 if v & 0x8000 else v & 0xFFFF
    if a == 0:      # (etendue x, etendue y, longueur x, longueur y)
        ex, ey = (dr if f & 0x10 else ga), (ba if f & 0x20 else ha)
        lx, ly = W, Hh
    else:
        ex = {0: ba, 0x10: ha, 0x20: ba, 0x30: ha}[f]
        ey = {0: ga, 0x10: ga, 0x20: dr, 0x30: dr}[f]
        lx, ly = Hh, W
    if s < 0x100:
        def bord(p, e):
            m = (e & 0xFF) * s
            return s16(p - (m >> 8)), (-m) & 0xFF

        def long_(n, fr):
            v = (n & 0xFF) * s
            ah = ((v >> 8) + (((v & 0xFF) + fr) >> 8)) & 0xFF
            return ah + 1
        x0, fx = bord(x, ex)
        if x0 > cx1:
            return None
        y0, fy = bord(y, ey)
        if y0 > cy1:
            return None
        if a == 0:
            x1 = s16(x0 + long_(lx, fx))
            if x1 < cx0:
                return None
            y1 = s16(y0 + long_(ly, fy))
            if y1 < cy0:
                return None
        else:       # 0x8be : y d'abord, avec la fraction de x (4a7 vient de y : voir 0x940)
            y1 = s16(y0 + long_(ly, fy))
            if y1 < cy0:
                return None
            x1 = s16(x0 + long_(lx, fx))
            if x1 < cx0:
                return None
        return (x0, y0, x1, y1)
    if a == 0:      # 0xdea
        def bord(p, e):
            m = (e & 0xFFFF) * s
            return s16(p - ((m >> 8) & 0xFFFF)), (-m) & 0xFF
    else:           # 0x11b5 : etendue x + 1, fraction non inversee
        def bord(p, e):
            m = (e & 0xFFFF) * s
            return s16(p - ((m >> 8) & 0xFFFF)), m & 0xFF
        ex += 1

    def long_(n, fr):
        return s16((((n & 0xFFFF) * s + fr) >> 8) - 1)
    x0, fx = bord(x, ex)
    if x0 > cx1:
        return None
    y0, fy = bord(y, ey)
    if y0 > cy1:
        return None
    n = long_(lx, fx)
    if n < 0:
        return None
    x1 = s16(x0 + n)
    if x1 < cx0:
        return None
    n = long_(ly, fy)
    if n < 0:
        return None
    y1 = s16(y0 + n)
    if y1 < cy0:
        return None
    return (x0, y0, x1, y1)


def effacer(ecran, bloc, index, x, y, s, angle=0, drapeaux=0, clip=(0, 0, L - 1, H - 1), couleur=0):
    """Comme l'entree 0x1532 de SUPERTM.DRV : la boite englobante, decoupee, remplie de couleur."""
    b = boite(bloc, index, x, y, s, angle, drapeaux, clip)
    if b is None:
        return
    x0, y0, x1, y1 = b
    x0, x1 = max(x0, clip[0]), min(x1, clip[2])
    y0, y1 = max(y0, clip[1]), min(y1, clip[3])
    ecran[y0:y1 + 1, x0:x1 + 1] = couleur


def effacer_tm(ecran, bloc, index, x, y, clip=(0, 0, L - 1, H - 1), couleur=0):
    """Comme l'entree 9 de TM.DRV (0x17cc) : rectangle de l'image without echelle (etendues de son
    en-tete autour du point chaud), decoupe, rempli de couleur. (L'image without echelle, entree 6,
    0xe86 : dessiner() avec s = 0x100, angle 0, drapeaux 0.)"""
    o = collection(bloc)[index]
    dr, ga, ha, ba = (mot(bloc, o + 2 * k, True) for k in range(4))
    x0, y0, x1, y1 = max(x - ga, clip[0]), max(y - ha, clip[1]), min(x + dr, clip[2]), min(y + ba, clip[3])
    if x0 <= x1 and y0 <= y1:
        ecran[y0:y1 + 1, x0:x1 + 1] = couleur


# --- verification -------------------------------------------------------------------------------

DOMAINES = {   # nom : (echelles, angles, drapeaux) ; "bords" : rectangle et position pres d'un bord
    "0 degre": ((1, 1024), [0], [0]),
    "miroirs a 0 degre": ((1, 1024), [0], [0x10, 0x20, 0x30]),
    "180 degres": ((1, 1024), [180], [0, 0x10, 0x20, 0x30]),
    "90 et 270 degres": ((1, 1024), [90, 270], [0, 0x10, 0x20, 0x30]),
    "rotation reduite 1-89": ((1, 256), list(range(1, 90)), [0]),
    "rotation reduite 1-89, miroirs": ((2, 256), list(range(1, 90)) + list(range(181, 270)), [0, 0x10, 0x20, 0x30]),
    "rotation reduite 91-179, miroirs": ((2, 256), list(range(91, 180)) + list(range(271, 360)), [0, 0x10, 0x20, 0x30]),
    "rotation agrandie, miroirs": ((0x100, 0x1c0), [a for a in range(1, 360) if a % 90], [0, 0x10, 0x20, 0x30]),
    "tous angles pres des bords": ((2, 0x400), list(range(360)), [0, 0x10, 0x20, 0x30]),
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
    hors = 0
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
        if "bords" in nom:
            clip = (int(rng.integers(20, 150)), int(rng.integers(10, 90)), int(rng.integers(160, 300)),
                    int(rng.integers(100, 190)))
            x = int(rng.choice([clip[0], clip[2]]) + rng.integers(-40, 40))
            y = int(rng.choice([clip[1], clip[3]]) + rng.integers(-40, 40))
        ref = pil.dessiner(b, idx, x, y, echelle=s, angle=a, drapeaux=f, clip=clip, etat=e)
        moi = np.full((H, L), 0xFF, np.uint8)
        try:
            e2 = dessiner(moi, b, idx, x, y, s, a, f, clip, e)
        except NotImplementedError:
            hors += 1
            continue
        d = int((ref != moi).sum())
        if d or e2 != pil.etat:
            faux.append((s, a, f, x, y, clip, d))
    print(f"{nom} : {n} cas, {hors} hors domaine, {len(faux)} avec un ecart" + (f" (ex. {faux[0]})" if faux else ""))
    return faux


def verifier_effacements(n=100, graine=1):
    """effacer() contre SUPERTM entree 1 (0x1532), dessiner() (s = 0x100) et effacer_tm() contre
    TM.DRV entrees 6 (0xe86) et 9 (0x17cc) : tirages au hasard, positions hors de la vue comprises."""
    from supertm import Pilote
    G = _RACINE / "orig/gog/GAMEDAT"
    sup, tm = Pilote(G / "SUPERTM.DRV"), Pilote(G / "TM.DRV", rappel=0x2E)
    bls = [b for f in ["SHIP.V04", "SHIP.V07", "SHIP.V15", "SHIP.V05", "OBJECTS.VGA", "PLANETS.VGA"]
           for _, _, _, b, _ in blocs((G / f).read_bytes())
           if b and collection(b) and all(image(b, o)[0].shape[1] < 256 for o in collection(b))]
    rng = np.random.default_rng(graine)
    faux = [0, 0, 0]
    for k in range(n):
        b = bls[rng.integers(len(bls))]
        idx = int(rng.integers(len(collection(b))))
        s = int(rng.choice([rng.integers(1, 256), rng.integers(256, 0x600)]))
        a = int(rng.choice([0, 90, 180, 270, int(rng.integers(0, 360))]))
        f = int(rng.choice([0, 0x10, 0x20, 0x30]))
        clip = (int(rng.integers(0, 100)), int(rng.integers(0, 60)), int(rng.integers(200, 320)),
                int(rng.integers(120, 200)))
        x, y = int(rng.integers(-60, 380)), int(rng.integers(-60, 260))
        cas = ((sup.dessiner(b, idx, x, y, echelle=s, angle=a, drapeaux=f, clip=clip, fond=0, couleur=7),
                lambda e: effacer(e, b, idx, x, y, s, a, f, clip, 7)),
               (tm.dessiner(b, idx, x, y, clip=clip, fond=0, tm=0xE86),
                lambda e: dessiner(e, b, idx, x, y, 0x100, 0, 0, clip)),
               (tm.dessiner(b, idx, x, y, clip=clip, fond=0, tm=0x17CC, couleur=9),
                lambda e: effacer_tm(e, b, idx, x, y, clip, 9)))
        for j, (ref, moi) in enumerate(cas):
            e = np.zeros((H, L), np.uint8)
            moi(e)
            faux[j] += bool((ref != e).any())
    print(f"effacements et images without echelle : {n} cas, ecarts : SUPERTM 1 {faux[0]}, "
          f"TM 6 {faux[1]}, TM 9 {faux[2]}")
    return faux


if __name__ == "__main__":
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 100
    for nom in DOMAINES:
        verifier(nom, n=n)
    verifier_effacements(n)
