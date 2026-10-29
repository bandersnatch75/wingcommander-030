#!/usr/bin/env python3
# Reimplementation de la mise a l'scale, des miroirs et de la rotation des images de Wing
# Commander (SUPERTM.DRV, block 0, entree 0x15e9), comparee pixel par pixel au code original execute
# par supertm.py (Unicorn). Description : docs/analysis.md, "Mise a l'scale des images".
#
# Domaines verifies (0 gap) : angle 0 et 180 (every flags, toutes scales), angle 90 et 270
# (every flags, toutes scales), rotation de whole angle en reduction (every flags, trace
# cut exact compris), rotation en agrandissement (every flags, traces decoupes compris :
# enlarged_cut.py). Etat kept d'un call a l'other compris.
#
# Aiguillage de l'original : angle >= 180 -> angle - 180 et flags ^ 0x30 (demi-turn = deux
# miroirs) ; flags 0x10 = mirror horizontal, 0x20 = vertical ; s < 0x100 : reduction (un pixel
# written par retenue d'un accumulateur 8 bits), sinon agrandissement ; s = 0x100 without angle ni
# flag : copy directe (meme resultat que la regle).
#
# Effacement (entree 1, 0x1532) : box englobante de 0x708 (box()) remplie ; TM.DRV (images without
# scale de la poussiere et des objects lointains) : entree 6 = draw() a s = 0x100, entree 9 =
# erase_tm() (check_erasures : 0 gap).
#
# Etat : la rotation kept d'un call a l'other un indicateur (cs:[0x4aa] : step secondaire de la
# line precedente) ; draw() le prend et le rend (state).
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from container import blocks
from images import collection, image, word
from enlarged_cut import TRACES as TRACES_CUTS

L, H = 320, 200
_ROOT = Path(__file__).resolve().parents[2]
_TABLES = None


def tables_trigo():
    """|cos| et |sin| de l'original (raw, 255 = 1), read inside SUPERTM.DRV du player."""
    global _TABLES
    if _TABLES is None:
        c = blocks((_ROOT / "orig/gog/GAMEDAT/SUPERTM.DRV").read_bytes())[0][3]
        _TABLES = ([c[0x10 + a] for a in range(360)], [c[0x6a + a] for a in range(360)])
    return _TABLES


# --- axes (angles 0 et 90) -------------------------------------------------------------------

def axis(p, e_front, e_back, n, s, mirror):
    """Intervalles d'scrn [a, b[ des indices 0..n-1 d'un axis a 0 degre (reduction et agrandissement ;
    mirror : part de l'etendue opposee, written depuis la borne, +1 en reduction, -1 en agrandissement)."""
    E = e_back if mirror else e_front
    P = E * s
    d0, acc = p - (P >> 8), (-P) & 0xFF
    u = [((i * s + acc) >> 8, ((i + 1) * s + acc) >> 8) for i in range(n)]
    if not mirror:
        return [(d0 + a, d0 + b) for a, b in u]
    rb = d0 + ((n * s + acc) >> 8) + (1 if s < 0x100 else -1)
    return [(rb - b + 1, rb - a + 1) for a, b in u]


def axis_90_enlarged(p, E, n, s, plus1, back):
    """Axe d'un quart de turn en agrandissement (preparation 0x11b5 et variants : fraction non
    inversee, etendue + 1 pour x ; back : trace depuis la borne to l'arriere)."""
    P = (E + plus1) * s
    d0, acc = p - (P >> 8), P & 0xFF
    A = [(i * s + acc) >> 8 for i in range(n + 1)]
    if not back:
        return [(d0 + A[i], d0 + A[i + 1]) for i in range(n)]
    S = d0 + ((n * s + acc) >> 8)
    return [(S - A[i + 1], S - A[i]) for i in range(n)]


# combinaisons trouvees par recherche systematique, verifiees contre l'original
# reduction : (x : etendues (haut,bas) ou (bas,haut), mirror ; y : (gauche,droite) ou inverse, mirror)
_Q_REDUC = {0x00: (0, 1, 0, 0), 0x10: (1, 1, 1, 1), 0x20: (1, 0, 1, 0), 0x30: (0, 0, 0, 1)}
# agrandissement : (x : etendue haut/bas, back ; y : etendue gauche/droite, back)
_Q_ENL = {0x00: (1, 1, 0, 0), 0x10: (0, 1, 0, 1), 0x20: (1, 0, 1, 0), 0x30: (0, 0, 1, 1)}


def _fill(scrn, im, px, py, clip, transpose):
    cx0, cy0, cx1, cy1 = clip
    for r in range(im.shape[0]):
        for c in range(im.shape[1]):
            v = im[r, c]
            if v < 0:
                continue
            (xa, xb), (ya, yb) = (px[r], py[c]) if transpose else (px[c], py[r])
            xa, xb, ya, yb = max(xa, cx0), min(xb, cx1 + 1), max(ya, cy0), min(yb, cy1 + 1)
            if xa < xb and ya < yb:
                scrn[ya:yb, xa:xb] = v


def _quarter_enlarged_cut(scrn, block, o, px, py, acc, s, back, clip):
    """Quart de turn en agrandissement, image outside du rectangle (traces 0x5860, to le bas, et
    0x5a02, to le haut) : comme _fill, sauf que le number de pixels d'un segment restant after
    la cut est teste comme un octet sign (or ah,ah / jle) : a 128 et plus, le segment n'est step
    trace ; seul le pixel coupe par le border d'arrivee l'est (s'il y en a un), avec la value du
    first pixel, depuis le begin du segment. Calculs inside le direction du trace (t = y ou -y)."""
    cx0, cy0, cx1, cy1 = clip
    ga, ha = word(block, o + 2, True), word(block, o + 4, True)
    near, far = (-cy1, -cy0) if back else (cy0, cy1)
    for yy, xx, pix in lines(block, o):
        r, c0, n = yy + ha, xx + ga, len(pix)
        xa, xb = max(px[r][0], cx0), min(px[r][1], cx1 + 1)
        if xa >= xb:
            continue
        if back:
            st = [1 - py[c0 + j][1] for j in range(n)] + [1 - py[c0 + n - 1][0]]
        else:
            st = [py[c0 + j][0] for j in range(n)] + [py[c0 + n - 1][1]]
        y0, cl = st[0], (c0 * s + acc) & 0xFF
        if y0 > far or st[n] < near:
            continue
        k, partial = n, False
        if st[n] > far:
            k, rest = divmod(((far + 1 - y0) << 8) - cl, s)
            partial = rest != 0
        q = ((near - y0) << 8) - cl
        q = q // s if y0 < near else 0
        rest_px = (k - q) & 0xFF
        if rest_px and rest_px < 128:
            j0, j1 = q, k + (1 if partial else 0)
            for j in range(j0, j1):
                a, b = max(st[j], near), min(st[j + 1], far + 1)
                for t in range(a, b):
                    scrn[-t if back else t, xa:xb] = pix[j]
        elif partial:
            nb = ((far + 1 - st[k]) & 0xFF) or 256
            t0 = max(y0, near)
            for t in range(t0, t0 + nb):
                yv = -t if back else t
                if 0 <= yv < H:
                    scrn[yv, xa:xb] = pix[q]


# --- rotation en reduction ----------------------------------------------------------------------

def lines(block, o):
    """Segments de l'image inside l'order du fname : (y, x, pixels)."""
    i = o + 8
    out = []
    while True:
        key = word(block, i)
        if key == 0:
            break
        x, y = word(block, i + 2, True), word(block, i + 4, True)
        i += 6
        n = key >> 1
        if key & 1:
            px = bytearray()
            while len(px) < n:
                c = block[i]
                i += 1
                if c & 1:
                    px += bytes([block[i]]) * (c >> 1)
                    i += 1
                else:
                    px += block[i:i + (c >> 1)]
                    i += c >> 1
        else:
            px = block[i:i + n]
            i += n
        out.append((y, x, bytes(px[:n])))
    return out


# Gestionnaires de la rotation en reduction (table cs:0x4ac) : par (quadrant, flags) :
# preparation, loop des lines de l'image (step en x, step en y, choice de l'indicateur), direction du
# trace inside une line (sx, sy).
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


def _rotation_reduced(scrn, block, o, x, y, s, angle, f, clip, state, box_single=False):
    """Angle 1..89 ou 91..179, s < 0x100, flags f. Trace en before par accumulateurs 8 bits,
    cos' = |cos|*s >> 8, sin' de meme :
    - preparation (0x9f8 ... 0xd6c) : coin de departure = point chaud +- haut*sin' +- gauche*cos' (x),
      +- haut*cos' +- gauche*sin' (y), produits tronques un a un, signes propres a chacune ; box
      englobante et reject (state inchange) ;
    - lines de l'image : a la retenue de dl += sin', x advance de rx ; a celle de dh += cos', y de
      ry ; line sautee without retenue ; indicateur de step secondaire (cs:[0x4aa]) : "cmp" =
      comparaison SIGNEE des raw cos' et sin' (cmp cl,ch / jl), "anticipe" = laquelle des deux
      retenues suivantes vient d'abord ;
    - inside une line : _line_turned (direction sx, sy).
    Boite inside le rectangle de cut : trace direct ; sinon trace cut."""
    COS, SIN = tables_trigo()
    dr, ga, ha, ba = (word(block, o + 2 * j, True) for j in range(4))
    cl, ch = (COS[angle] * s) >> 8, (SIN[angle] * s) >> 8
    T, G = ha & 0xFF, ga & 0xFF
    tch, tcl, gcl, gch = (T * ch) >> 8, (T * cl) >> 8, (G * cl) >> 8, (G * ch) >> 8
    hn, wn = (ha + ba + 1) & 0xFF, (ga + dr + 1) & 0xFF

    def ceiling(v):
        v &= 0xFFFF
        ah = v >> 8
        if v & 0xFF:
            ah = (ah + 1) & 0xFF
        return ah + 1

    def m8(a, b):
        return ((a * b) & 0xFFFF) >> 8
    hb, lb = ceiling(hn * cl + wn * ch), ceiling(hn * ch + wn * cl)
    cx0, cy0, cx1, cy1 = clip
    prep, (rx, ry, mode), (sx, sy) = _ROT[(1 if angle < 90 else 2, f)]
    if prep == "9f8":
        bx, bp = x + tch - gcl, y - tcl - gch
        g = bx - m8(hn, ch) - 1
        box = (g, bp, g + lb, bp + hb)
        reject = bp > cy1 or bp + hb < cy0 or g > cx1 or g + lb < cx0
    elif prep == "a76":
        bx, bp = x + tch + gcl, y - tcl + gch
        hh = bp - m8(wn, ch) - 1
        box = (bx - lb, hh, bx, hh + hb)
        reject = bx < cx0 or bx - lb > cx1 or hh > cy1 or hh + hb < cy0
    elif prep == "af6":
        bx, bp = x - tch - gcl, y + tcl - gch
        hh = bp - m8(hn, cl) - 1
        box = (bx, hh, bx + lb, hh + hb)
        reject = bx > cx1 or bx + lb < cx0 or hh > cy1 or hh + hb < cy0
    elif prep == "b74":
        bx, bp = x - tch + gcl, y + tcl + gch
        dd = bx + m8(hn, ch) + 1
        box = (dd - lb, bp - hb, dd, bp)
        reject = bp < cy0 or bp - hb > cy1 or dd < cx0 or dd - lb > cx1
    elif prep == "bf2":
        bx, bp = x + tch + gcl, y + tcl - gch
        hh = bp - m8(hn, cl) - 1
        box = (bx - lb, hh, bx, hh + hb)
        reject = bx < cx0 or bx - lb > cx1 or hh > cy1 or hh + hb < cy0
    elif prep == "c72":
        bx, bp = x + tch - gcl, y + tcl + gch
        dd = bx + m8(wn, cl) + 1
        box = (dd - lb, bp - hb, dd, bp)
        reject = bp < cy0 or bp - hb > cy1 or dd < cx0 or dd - lb > cx1
    elif prep == "cf0":
        bx, bp = x - tch + gcl, y - tcl - gch
        dd = bx + m8(hn, ch) + 1
        box = (dd - lb, bp, dd, bp + hb)
        reject = bp > cy1 or bp + hb < cy0 or dd < cx0 or dd - lb > cx1
    else:                                                   # d6c
        bx, bp = x - tch - gcl, y - tcl + gch
        hh = bp - m8(wn, ch) - 1
        box = (bx, hh, bx + lb, hh + hb)
        reject = bx > cx1 or bx + lb < cx0 or hh > cy1 or hh + hb < cy0
    if box_single:
        return None if reject else box
    if reject:
        return state
    cut = not (box[0] >= cx0 and box[2] <= cx1 and box[1] >= cy0 and box[3] <= cy1)
    sb = lambda v: v - 256 if v >= 128 else v
    cl_lt_ch = sb(cl) < sb(ch)
    segs = lines(block, o)
    dl = dh = 0
    r, nlig, e = -ha, ha + ba + 1, state
    while True:
        for (yy, xx, px) in segs:
            if yy == r:
                _line_turned(scrn, px, (xx + ga) & 0xFFFF, bx, bp, cl, ch, sx, sy, e, cut, clip)
        while True:                       # line suivante de l'image
            r += 1
            nlig -= 1
            if nlig == 0:
                return e
            ax = 0
            dl += ch
            cx, dl = dl >> 8, dl & 0xFF
            step = False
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
                step = True
            else:
                dh += cl
                cy, dh = dh >> 8, dh & 0xFF
                if cy:
                    bp += ry
                    if mode == "cmp" and cl_lt_ch:
                        ax = 2
                    step = True
            if not step:
                continue
            if mode == "anticipe":
                a, b = dl, dh
                while True:
                    if not cl_lt_ch:              # cl >= ch (sign) : dh d'abord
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


def _line_turned(scrn, px, c0, bx, bp, cl, ch, sx, sy, e, cut, clip):
    """Une line de l'image tournee, inside le direction (sx, sy) : traces 0x1f49 (+,+), 0x21e4 (-,-),
    0x2479 (-,+), 0x2713 (+,-), decoupes 0x1fe3, 0x227e, 0x2515, 0x27af ; routines de pixels
    (0x29a7/0x2a09, 0x2cab/0x2d0d, 0x2bb4/0x2c16, 0x2aa4/0x2b05 et leurs versions decoupees).
    Premier pixel written, puis un pixel par step (x : retenue de dl += cos', y : de dh += sin').
    Avec l'indicateur (e = 2), le pixel precedent est aussi written au coin d'un step diagonal : step en
    x d'abord si sy = +1, en y d'abord si sy = -1.
    Decoupe (cotes : 1 gauche, 2 haut, 4 droite, 8 bas) : entree par le cote de departure de chaque
    axis : skip de k pixels, k = ceiling((d*256 - fraction) / max(step, 1)) ; output par le cote
    d'arrivee : compteurs de colonnes / lines restantes qui arretent la line ; avec l'indicateur,
    entree par le cote de l'axis qui bouge d'abord : on remonte les pixels sautes pour reboucher le
    coin d'entree (sauf au border : Y = haut pour sy = +1 ; X = gauche (+,-) ; X >= droite (-,-))."""
    p, q = (c0 & 0xFF) * cl, (c0 & 0xFF) * ch
    X, fx, Y, fy = bx + sx * (p >> 8), p & 0xFF, bp + sy * (q >> 8), q & 0xFF
    n = len(px)
    i0 = 0
    cpt = None
    retro = False
    xd = sy == 1                                 # remplissage : step en x d'abord
    if cut:
        cx0, cy0, cx1, cy1 = clip
        dra = 0

        def jump(d, f_, div):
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
            k = jump(dx_ent, fx, max(cl, 1))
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
            k = jump(dy_ent, fy, max(ch, 1))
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
        end_x = X + sx * ((((n & 0xFF) * cl + fx) & 0xFFFF) >> 8)
        if (sx > 0 and end_x < cx0) or (sx < 0 and end_x > cx1):
            return
        if sx > 0 and end_x > cx1:
            dra |= 4
        if sx < 0 and end_x < cx0:
            dra |= 1
        c571 = cy1 + 1 - Y if sy > 0 else Y + 1 - cy0
        if c571 <= 0:
            return
        end_y = Y + sy * ((((n & 0xFF) * ch + fy) & 0xFFFF) >> 8)
        if (sy > 0 and end_y < cy0) or (sy < 0 and end_y > cy1):
            return
        if sy > 0 and end_y > cy1:
            dra |= 8
        if sy < 0 and end_y < cy0:
            dra |= 2
        output = dra & ((4 if sx > 0 else 1) | (8 if sy > 0 else 2))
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
            elif output:
                cpt = [c56f, c571]
        elif output:
            cpt = [c56f, c571]
    n &= 0xFF
    if n == 0:
        return
    if retro:                                    # le step d'entree etait-il diagonal ?
        a, b, j = fx, fy, i0
        while True:
            j -= 1
            a -= cl
            if a < 0:
                a &= 0xFF
                b -= ch
                if b < 0:
                    if xd:
                        scrn[Y - sy, X] = px[j]
                    else:
                        scrn[Y, X - sx] = px[j]
                break
            b -= ch
            if b < 0:
                break
    scrn[Y, X] = px[i0]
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
                        scrn[Y, X] = al
                    if cpt is not None:
                        cpt[1] -= 1
                        if cpt[1] <= 0:
                            return
                    Y += sy
            else:                                # step en y d'abord
                if cy:
                    if cpt is not None:
                        cpt[1] -= 1
                        if cpt[1] <= 0:
                            return
                    Y += sy
                    scrn[Y, X] = al
                if cpt is not None:
                    cpt[0] -= 1
                    if cpt[0] <= 0:
                        return
                X += sx
            scrn[Y, X] = px[i]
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
                scrn[Y, X] = px[i]
                al = px[i]
            elif e == 2:
                al = px[i]


# --- rotation en agrandissement ---------------------------------------------------------------
# s >= 0x100 avec un angle (s = 0x100 compris) : other algorithme (preparation 0xeb4 + 0xf43 ...
# 0x1450 ; boucles 0x3ea3, 0x4023, 0x5fbf, 0x60d3 ; traces 0x411f, 0x4298, 0x5cc1, 0x5e40) :
# cos' = |cos|*s >> 8 et sin' sur 16 bits ; chaque line de l'image deplace le departure d'un number
# entier de step (part entiere + retenue de la fraction, before ou after sound trace selon la
# loop) ; inside une line, chaque pixel devient un petit parallelogramme : segments horizontaux
# (|cos| < |sin| raw) ou colonnes verticales to le haut (sinon), dont la length et le departure
# avancent par les raw bruts |cos| et |sin| (step mis a l'scale). Transcription au niveau des
# registres : retenues, emprunts, sauts signes (jg, jle) et une value de registre heritee (octet
# haut de x inside 0x4172) compris. Verifie sur ~440 case (16 gestionnaires) without cut.
# Boite outside du rectangle : traces decoupes (enlarged_cut.py), qui ne sont step "le trace
# entier restreint au rectangle" (entree par un border le long de la line, arrets propres).


def _s8(v):
    v &= 0xFF
    return v - 256 if v >= 128 else v


# (quadrant, flags) -> (preparation, loop, trace)
ENL = {
    (1, 0x00): ("f43", "A", "41"), (1, 0x10): ("fdf", "A", "42"),
    (1, 0x20): ("107d", "B", "41"), (1, 0x30): ("1119", "B", "42"),
    (2, 0x00): ("127c", "C", "5c"), (2, 0x10): ("131a", "C", "5e"),
    (2, 0x20): ("13b6", "D", "5c"), (2, 0x30): ("1450", "D", "5e"),
}
# trace : (sign de x, sign de y du decalage de departure), routine segments (bl < bh), colonnes
TRACES = {"41": ((+1, +1), "4172", "41fe"), "42": ((-1, -1), "42ef", "438a"),
          "5c": ((-1, +1), "5d16", "5da4"), "5e": ((+1, -1), "5e95", "5f23")}
# routines "segments" (horizontaux to la droite, une line d'scrn after l'other) :
#   ah0 : 'X' (octet haut de x : rest de registre) ou 'f' (fraction y) ;
#   ini : (sign des operations, compteur 'ch' ou 'al', stop 'jne' ou 'jg', ch de departure 'f' ou 'al')
#   dy : line suivante ; dx : direction du decalage du departure (retenue de dl) ; cl en loop B : +1/-1
SEG = {
    "4172": dict(ah0="X", ops=+1, cpt="ch", stop="jne", ch0="f", dy=+1, dx=+1, clB=+1),
    "42ef": dict(ah0="f", ops=-1, cpt="al", stop="jg", ch0="al", dy=-1, dx=-1, clB=-1),
    "5d16": dict(ah0="f", ops=-1, cpt="ch", stop="jg", ch0="f", dy=+1, dx=-1, clB=-1),
    "5e95": dict(ah0="f", ops=+1, cpt="ch", stop="jg", ch0="f", dy=-1, dx=+1, clB=+1),
}
# routines "colonnes" (verticales to le haut, une column after l'other) :
#   ops : sign des operations d'initialisation ; stop ; dx : column suivante ; dyA : sur la
#   retenue de ch (cl += dyA, y += dyA) ; clB
COL = {
    "41fe": dict(ops=-1, stop="jne", dx=+1, dyA=+1, clB=-1),
    "438a": dict(ops=+1, stop="jg", dx=-1, dyA=-1, clB=+1),
    "5da4": dict(ops=-1, stop="jne", dx=-1, dyA=+1, clB=-1),
    "5f23": dict(ops=+1, stop="jne", dx=+1, dyA=-1, clB=+1),
}


def _rotation_enlarged(scrn, block, o, x, y, s, angle, f, clip, state, box_single=False):
    """Angle 1..89 ou 91..179, s >= 0x100 : see l'en-head de la section."""
    COS, SIN = tables_trigo()
    dr, ga, ha, ba = (word(block, o + 2 * j, True) for j in range(4))
    bl, bh = COS[angle], SIN[angle]
    Cp, Sp = ((bl * s) >> 8) & 0xFFFF, ((bh * s) >> 8) & 0xFFFF
    T, G = ha & 0xFFFF, ga & 0xFFFF
    m16 = lambda a_, b_: ((a_ * b_) >> 8) & 0xFFFF
    tS, tC, gC, gS = m16(T, Sp), m16(T, Cp), m16(G, Cp), m16(G, Sp)
    Hn, Wn = (ha + ba + 1) & 0xFFFF, (ga + dr + 1) & 0xFFFF
    plaf = lambda v: ((v + 0xFF) >> 8) & 0xFFFF
    hb, lb = plaf(Hn * Cp + Wn * Sp), plaf(Hn * Sp + Wn * Cp)
    cx0, cy0, cx1, cy1 = clip
    prep, loop, trace = ENL[(1 if angle < 90 else 2, f)]
    if prep == "f43":
        bx, bp = x + tS - gC, y - tC - gS
        g = bx - m16(Hn, Sp) - 1
        box = (g, bp, g + lb, bp + hb)
    elif prep == "fdf":
        bx, bp = x + tS + gC, y - tC + gS
        hh = bp - m16(Wn, Sp) - 1
        box = (bx - lb, hh, bx, hh + hb)
    elif prep == "107d":
        bx, bp = x - tS - gC, y + tC - gS
        hh = bp - m16(Hn, Cp) - 1
        box = (bx, hh, bx + lb, hh + hb)
    elif prep == "1119":
        bx, bp = x - tS + gC, y + tC + gS
        dd = bx + m16(Hn, Sp) + 1
        box = (dd - lb, bp - hb, dd, bp)
    elif prep == "127c":
        bx, bp = x + tS + gC, y + tC - gS
        hh = bp - m16(Hn, Cp) - 1
        box = (bx - lb, hh, bx, hh + hb)
    elif prep == "131a":
        bx, bp = x + tS - gC, y + tC + gS
        dd = bx + m16(Wn, Cp) + 1
        box = (dd - lb, bp - hb, dd, bp)
    elif prep == "13b6":
        bx, bp = x - tS + gC, y - tC - gS
        dd = bx + m16(Hn, Sp) + 1
        box = (dd - lb, bp, dd, bp + hb)
    else:                                       # 1450
        bx, bp = x - tS - gC, y - tC + gS
        hh = bp - m16(Wn, Sp) - 1
        box = (bx, hh, bx + lb, hh + hb)
    # reject : la box est entierement outside du rectangle (meme test que chaque preparation)
    reject = box[0] > cx1 or box[2] < cx0 or box[1] > cy1 or box[3] < cy0
    if box_single:
        return None if reject else box
    if reject:
        return state
    cut = not (box[0] >= cx0 and box[2] <= cx1 and box[1] >= cy0 and box[3] <= cy1)
    (sgx, sgy), rseg, rcol = TRACES[trace]
    segs = lines(block, o)
    p548, p54a = bx, bp
    acc_x = acc_y = 0
    r, nlig = -ha, ha + ba + 1
    before = {"A": True, "B": False, "C": bl < bh, "D": bl >= bh}[loop]
    mvx, mvy = {"A": (-1, +1), "B": (+1, -1), "C": (-1, -1), "D": (+1, +1)}[loop]
    if loop == "D" and bl >= bh:
        p54a -= 1

    plat = scrn.reshape(-1)

    def write(X, Y, v):            # address lineaire, comme l'original (x = -1 : over de la line
        a = Y * L + X               # precedente ; outside du buffer : ignore)
        if 0 <= a < L * H:
            plat[a] = v
    while True:
        a = acc_x + (Sp & 0xFF)
        xs = ((Sp >> 8) + (a >> 8)) & 0xFF
        acc_x = a & 0xFF
        b = acc_y + (Cp & 0xFF)
        ys = ((Cp >> 8) + (b >> 8)) & 0xFF
        acc_y = b & 0xFF
        if before:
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
                if cut:
                    TRACES_CUTS[(trace, bl < bh)](write, clip).trace(
                        px, c0, s, bl, bh, Cp, Sp, p548, p54a, xs, ys)
                elif bl < bh:
                    _segments(write, px, X, Y, f4a6, f4a7, bl, bh, Sp, xs, ys, SEG[rseg])
                else:
                    _columns(write, px, X, Y, f4a6, f4a7, bl, bh, Cp, xs, ys, COL[rcol])
        r += 1
        nlig -= 1
        if nlig == 0:
            return state
        if not before:
            p548 += mvx * xs
            p54a += mvy * ys


def _ini(cl, ch_or_al, reg_a, reg_d, bl, bh, ops, stop, order):
    """Boucle d'initialisation : order 'dh' (segments : dh puis ah) ou 'ah' (colonnes)."""
    cpt = ch_or_al
    a, d = reg_a, reg_d
    while True:
        if order == "dh":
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
        former = cpt
        cpt = (cpt - c) & 0xFF
        if stop == "jne":
            if cpt == 0:
                break
        else:
            if not (_s8(former) - c > 0):
                break
    return cl, cpt, a, d


def _segments(write, px, X, Y, dl, f4a7, bl, bh, Sp, xs, ys, R):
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
        cl, cpt, ah, dh = _ini(cl, cpt, ah, dh, bl, bh, R["ops"], R["stop"], "dh")
    ch = f4a7 if R["ch0"] == "f" else cpt
    first = True
    while True:
        if not first or _s8(c559) > 0:
            while True:
                v_px = px[i]
                for k in range(cl):
                    write(X + k, Y, v_px)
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
        first = False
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


def _columns(write, px, X, Y, dl, f4a7, bl, bh, Cp, xs, ys, R):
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
        cl, ch, ah, dh = _ini(cl, ch, ah, dh, bl, bh, R["ops"], R["stop"], "ah")
    ch = f4a7
    while True:
        if c558 != 0:
            while True:
                al = px[i]
                k, YY = cl, Y
                while True:
                    write(X, YY, al)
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

def draw(scrn, block, index, x, y, s, angle=0, flag_bits=0, clip=(0, 0, L - 1, H - 1), state=0):
    """Comme l'entree 0x15e9 de SUPERTM.DRV. Rend l'state (indicateur de la rotation)."""
    o = collection(block)[index]
    dr, ga, ha, ba = (word(block, o + 2 * k, True) for k in range(4))
    a = angle + 360 if angle < 0 else angle
    if a >= 360:                         # (360 : tables de l'original lues au-dela, cos 255, sin 0,
        a -= 360                         #  quadrant 0 : comme 0 ; angle d'une planete de la campagne)
    f = flag_bits & 0x30
    if a >= 180:
        a -= 180
        f ^= 0x30
    if a == 0 or a == 90:
        im = image(block, o)[0]
        if a == 0:
            px = axis(x, ga, dr, im.shape[1], s, bool(f & 0x10))
            py = axis(y, ha, ba, im.shape[0], s, bool(f & 0x20))
            _fill(scrn, im, px, py, clip, False)
        elif s < 0x100:
            ex, mx, ey, my = _Q_REDUC[f]
            A, B = (ha, ba) if ex == 0 else (ba, ha)
            C, D = (ga, dr) if ey == 0 else (dr, ga)
            px = axis(x, A, B, im.shape[0], s, bool(mx))
            py = axis(y, C, D, im.shape[1], s, bool(my))
            _fill(scrn, im, px, py, clip, True)
        else:
            ex, rx, ey, ry = _Q_ENL[f]
            px = axis_90_enlarged(x, (ha, ba)[ex], im.shape[0], s, 1, rx)
            py = axis_90_enlarged(y, (ga, dr)[ey], im.shape[1], s, 0, ry)
            cx0, cy0, cx1, cy1 = clip
            if (min(u for u, _ in px) >= cx0 and max(v for _, v in px) - 1 <= cx1 and
                    min(u for u, _ in py) >= cy0 and max(v for _, v in py) - 1 <= cy1):
                _fill(scrn, im, px, py, clip, True)
            else:
                _quarter_enlarged_cut(scrn, block, o, px, py, ((ga, dr)[ey] * s) & 0xFF, s, ry, clip)
        return state
    if s < 0x100:
        return _rotation_reduced(scrn, block, o, x, y, s, a, f, clip, state)
    return _rotation_enlarged(scrn, block, o, x, y, s, a, f, clip, state)


def box(block, index, x, y, s, angle=0, flag_bits=0, clip=(0, 0, L - 1, H - 1)):
    """Boite englobante (x0, y0, x1, y1, bornes comprises) calculee par 0x708 de SUPERTM.DRV (table
    cs:0x4ec), ou None si elle est outside du rectangle de cut (reject). Angles 0 et 90 : 0x7f8,
    0x8be (reduction : produits 8 bits), 0xdea, 0x11b5 (agrandissement) ; rotations : les
    preparations du trace (_rotation_reduced, _rotation_enlarged)."""
    o = collection(block)[index]
    dr, ga, ha, ba = (word(block, o + 2 * k, True) for k in range(4))
    a = angle + 360 if angle < 0 else angle
    if a >= 360:                         # (360 : tables de l'original lues au-dela, cos 255, sin 0,
        a -= 360                         #  quadrant 0 : comme 0 ; angle d'une planete de la campagne)
    f = flag_bits & 0x30
    if a >= 180:
        a -= 180
        f ^= 0x30
    if a not in (0, 90):
        r = _rotation_reduced if s < 0x100 else _rotation_enlarged
        return r(None, block, o, x, y, s, a, f, clip, 0, box_single=True)
    cx0, cy0, cx1, cy1 = clip
    W, Hh = (dr + ga + 1) & 0xFFFF, (ha + ba + 1) & 0xFFFF
    s16 = lambda v: (v & 0xFFFF) - 0x10000 if v & 0x8000 else v & 0xFFFF
    if a == 0:      # (etendue x, etendue y, length x, length y)
        ex, ey = (dr if f & 0x10 else ga), (ba if f & 0x20 else ha)
        lx, ly = W, Hh
    else:
        ex = {0: ba, 0x10: ha, 0x20: ba, 0x30: ha}[f]
        ey = {0: ga, 0x10: ga, 0x20: dr, 0x30: dr}[f]
        lx, ly = Hh, W
    if s < 0x100:
        def border(p, e):
            m = (e & 0xFF) * s
            return s16(p - (m >> 8)), (-m) & 0xFF

        def long_(n, fr):
            v = (n & 0xFF) * s
            ah = ((v >> 8) + (((v & 0xFF) + fr) >> 8)) & 0xFF
            return ah + 1
        x0, fx = border(x, ex)
        if x0 > cx1:
            return None
        y0, fy = border(y, ey)
        if y0 > cy1:
            return None
        if a == 0:
            x1 = s16(x0 + long_(lx, fx))
            if x1 < cx0:
                return None
            y1 = s16(y0 + long_(ly, fy))
            if y1 < cy0:
                return None
        else:       # 0x8be : y d'abord, avec la fraction de x (4a7 vient de y : see 0x940)
            y1 = s16(y0 + long_(ly, fy))
            if y1 < cy0:
                return None
            x1 = s16(x0 + long_(lx, fx))
            if x1 < cx0:
                return None
        return (x0, y0, x1, y1)
    if a == 0:      # 0xdea
        def border(p, e):
            m = (e & 0xFFFF) * s
            return s16(p - ((m >> 8) & 0xFFFF)), (-m) & 0xFF
    else:           # 0x11b5 : etendue x + 1, fraction non inversee
        def border(p, e):
            m = (e & 0xFFFF) * s
            return s16(p - ((m >> 8) & 0xFFFF)), m & 0xFF
        ex += 1

    def long_(n, fr):
        return s16((((n & 0xFFFF) * s + fr) >> 8) - 1)
    x0, fx = border(x, ex)
    if x0 > cx1:
        return None
    y0, fy = border(y, ey)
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


def erase(scrn, block, index, x, y, s, angle=0, flag_bits=0, clip=(0, 0, L - 1, H - 1), colour=0):
    """Comme l'entree 0x1532 de SUPERTM.DRV : la box englobante, decoupee, remplie de colour."""
    b = box(block, index, x, y, s, angle, flag_bits, clip)
    if b is None:
        return
    x0, y0, x1, y1 = b
    x0, x1 = max(x0, clip[0]), min(x1, clip[2])
    y0, y1 = max(y0, clip[1]), min(y1, clip[3])
    scrn[y0:y1 + 1, x0:x1 + 1] = colour


def erase_tm(scrn, block, index, x, y, clip=(0, 0, L - 1, H - 1), colour=0):
    """Comme l'entree 9 de TM.DRV (0x17cc) : rectangle de l'image without scale (etendues de sound
    en-head autour du point chaud), cut, rempli de colour. (L'image without scale, entree 6,
    0xe86 : draw() avec s = 0x100, angle 0, flags 0.)"""
    o = collection(block)[index]
    dr, ga, ha, ba = (word(block, o + 2 * k, True) for k in range(4))
    x0, y0, x1, y1 = max(x - ga, clip[0]), max(y - ha, clip[1]), min(x + dr, clip[2]), min(y + ba, clip[3])
    if x0 <= x1 and y0 <= y1:
        scrn[y0:y1 + 1, x0:x1 + 1] = colour


# --- verification -------------------------------------------------------------------------------

DOMAINS = {   # name : (scales, angles, flags) ; "bords" : rectangle et position near d'un border
    "0 degre": ((1, 1024), [0], [0]),
    "miroirs a 0 degre": ((1, 1024), [0], [0x10, 0x20, 0x30]),
    "180 degres": ((1, 1024), [180], [0, 0x10, 0x20, 0x30]),
    "90 et 270 degres": ((1, 1024), [90, 270], [0, 0x10, 0x20, 0x30]),
    "rotation reduite 1-89": ((1, 256), list(range(1, 90)), [0]),
    "rotation reduite 1-89, miroirs": ((2, 256), list(range(1, 90)) + list(range(181, 270)), [0, 0x10, 0x20, 0x30]),
    "rotation reduite 91-179, miroirs": ((2, 256), list(range(91, 180)) + list(range(271, 360)), [0, 0x10, 0x20, 0x30]),
    "rotation agrandie, miroirs": ((0x100, 0x1c0), [a for a in range(1, 360) if a % 90], [0, 0x10, 0x20, 0x30]),
    "every angles near des bords": ((2, 0x400), list(range(360)), [0, 0x10, 0x20, 0x30]),
}


def check(name, n=100, seed=1, cut=True):
    from supertm import Pilot
    pil = Pilot(_ROOT / "orig/gog/GAMEDAT/SUPERTM.DRV")
    G = _ROOT / "orig/gog/GAMEDAT"
    bls = []
    for f in ["SHIP.V04", "SHIP.V07", "SHIP.V15", "SHIP.V05", "OBJECTS.VGA"]:
        for _, _, _, b, _ in blocks((G / f).read_bytes()):
            # moins de 256 pixels de large : le pilote compte les pixels d'une line sur 8 bits
            if b and collection(b) and all(image(b, o)[0].shape[1] < 256 for o in collection(b)):
                bls.append(b)
    scales, angles, flag_bits = DOMAINS[name]
    rng = np.random.default_rng(seed)
    wrong = []
    outside = 0
    for k in range(n):
        b = bls[rng.integers(len(bls))]
        idx = int(rng.integers(len(collection(b))))
        s = int(rng.integers(*scales))
        a = int(angles[rng.integers(len(angles))])
        f = int(flag_bits[rng.integers(len(flag_bits))])
        e = int(rng.choice([0, 2]))
        x, y = int(rng.integers(40, 280)), int(rng.integers(30, 170))
        clip = (int(rng.integers(0, 100)), int(rng.integers(0, 60)), int(rng.integers(200, 320)),
                int(rng.integers(120, 200))) if cut and rng.random() < 0.5 else (0, 0, L - 1, H - 1)
        if "bords" in name:
            clip = (int(rng.integers(20, 150)), int(rng.integers(10, 90)), int(rng.integers(160, 300)),
                    int(rng.integers(100, 190)))
            x = int(rng.choice([clip[0], clip[2]]) + rng.integers(-40, 40))
            y = int(rng.choice([clip[1], clip[3]]) + rng.integers(-40, 40))
        ref = pil.draw(b, idx, x, y, scale=s, angle=a, flag_bits=f, clip=clip, state=e)
        me = np.full((H, L), 0xFF, np.uint8)
        try:
            e2 = draw(me, b, idx, x, y, s, a, f, clip, e)
        except NotImplementedError:
            outside += 1
            continue
        d = int((ref != me).sum())
        if d or e2 != pil.state:
            wrong.append((s, a, f, x, y, clip, d))
    print(f"{name} : {n} case, {outside} outside domaine, {len(wrong)} avec un gap" + (f" (ex. {wrong[0]})" if wrong else ""))
    return wrong


def check_erasures(n=100, seed=1):
    """erase() contre SUPERTM entree 1 (0x1532), draw() (s = 0x100) et erase_tm() contre
    TM.DRV entrees 6 (0xe86) et 9 (0x17cc) : tirages au random, positions outside de la view comprises."""
    from supertm import Pilot
    G = _ROOT / "orig/gog/GAMEDAT"
    sup, tm = Pilot(G / "SUPERTM.DRV"), Pilot(G / "TM.DRV", recall=0x2E)
    bls = [b for f in ["SHIP.V04", "SHIP.V07", "SHIP.V15", "SHIP.V05", "OBJECTS.VGA", "PLANETS.VGA"]
           for _, _, _, b, _ in blocks((G / f).read_bytes())
           if b and collection(b) and all(image(b, o)[0].shape[1] < 256 for o in collection(b))]
    rng = np.random.default_rng(seed)
    wrong = [0, 0, 0]
    for k in range(n):
        b = bls[rng.integers(len(bls))]
        idx = int(rng.integers(len(collection(b))))
        s = int(rng.choice([rng.integers(1, 256), rng.integers(256, 0x600)]))
        a = int(rng.choice([0, 90, 180, 270, int(rng.integers(0, 360))]))
        f = int(rng.choice([0, 0x10, 0x20, 0x30]))
        clip = (int(rng.integers(0, 100)), int(rng.integers(0, 60)), int(rng.integers(200, 320)),
                int(rng.integers(120, 200)))
        x, y = int(rng.integers(-60, 380)), int(rng.integers(-60, 260))
        case = ((sup.draw(b, idx, x, y, scale=s, angle=a, flag_bits=f, clip=clip, bg=0, colour=7),
                lambda e: erase(e, b, idx, x, y, s, a, f, clip, 7)),
               (tm.draw(b, idx, x, y, clip=clip, bg=0, tm=0xE86),
                lambda e: draw(e, b, idx, x, y, 0x100, 0, 0, clip)),
               (tm.draw(b, idx, x, y, clip=clip, bg=0, tm=0x17CC, colour=9),
                lambda e: erase_tm(e, b, idx, x, y, clip, 9)))
        for j, (ref, me) in enumerate(case):
            e = np.zeros((H, L), np.uint8)
            me(e)
            wrong[j] += bool((ref != e).any())
    print(f"effacements et images without scale : {n} case, gaps : SUPERTM 1 {wrong[0]}, "
          f"TM 6 {wrong[1]}, TM 9 {wrong[2]}")
    return wrong


if __name__ == "__main__":
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 100
    for name in DOMAINS:
        check(name, n=n)
    check_erasures(n)
