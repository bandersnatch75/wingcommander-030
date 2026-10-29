#!/usr/bin/env python3
# Entrees des pilotes graphiques (TM.DRV, SUPERTM.DRV, bloc 0 : VGA) utilisees par l'affichage du
# vol, sur la memoire du PC (pc.MemPC) : chaque fonction prend le descripteur du tampon (adresse dans
# le DGROUP) et les arguments de l'original. Pointeurs d'images : mots longs seg:off. Entree k de
# TM.DRV = mot k + 1 de sa table ; table des pointeurs de WC.EXE : [0x7A4A] = entree 6, + 4 par
# entree (docs/analysis.md). Verifie contre le code original : echelle.verifier_effacements, et
# verif_pc.py (dans le banc).
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import echelle  # noqa: E402
from collections import Counter  # noqa: E402
from pc import Surface  # noqa: E402

COMPTE = Counter()          # appels de chaque entree (couverture des verifications)


def _compte(f):
    def g(*a, **k):
        COMPTE[f.__name__] += 1
        return f(*a, **k)
    g.__name__, g.__doc__ = f.__name__, f.__doc__
    return g


def _toile(m, desc, clip=None):
    s = Surface(m, desc, clip)
    t, rendre = s.toile()
    return s, t, rendre


# --- SUPERTM.DRV --------------------------------------------------------------------------------
def su_dessiner(m, desc, x, y, img, index, angle, ech, drap):
    """Entree 0 (0x15e9) : image mise a l'echelle et tournee ; m.etat_rot : cs:[0x4aa]."""
    if (img >> 16) & 0xFFFF == 0:       # (segment nul : pas d'image, comme TM.DRV)
        return
    s, t, rendre = _toile(m, desc)
    m.etat_rot = echelle.dessiner(t, m.collection(img), index & 0xFFFF, x, y, ech & 0xFFFF, angle,
                                  drap & 0xFFFF, s.clip, getattr(m, "etat_rot", 0))
    rendre()


def su_effacer(m, desc, x, y, img, index, angle, ech, drap, couleur):
    """Entree 1 (0x1532) : boite englobante du dessin remplie de couleur."""
    if (img >> 16) & 0xFFFF == 0:
        return
    s, t, rendre = _toile(m, desc)
    echelle.effacer(t, m.collection(img), index & 0xFFFF, x, y, ech & 0xFFFF, angle, drap & 0xFFFF,
                    s.clip, couleur & 0xFF)
    rendre()


def su_recopier(m, src, dst, entree):
    """Entree 3 (0x7454) : recopie la vue (descripteur src) a l'ecran (dst) par segments : entree de
    la table des vues du cockpit (entree + 4 : origine x, + 6 : origine y de la vue a l'ecran ; puis
    (x, y, longueur) en coordonnees de l'ecran, fin -1)."""
    a, b = Surface(m, src), Surface(m, dst)
    ox, oy = m.w(entree + 4), m.w(entree + 6)
    k = entree + 8
    while m.w(k) & 0xFFFF != 0xFFFF:
        x, y, n = m.w(k), m.w(k + 2), m.w(k + 4) & 0xFFFF
        o = a.adr(x - ox, y - oy)
        d = b.adr(x, y)
        m.ram[d:d + n] = m.ram[o:o + n]
        k += 6


# --- TM.DRV -------------------------------------------------------------------------------------
def tm_image(m, desc, x, y, img, index, clip=None):
    """Entree 6 (0xe86) : image sans echelle (meme regle que SUPERTM a l'echelle 1) ; pointeur
    de segment nul (bloc non charge) : rien."""
    if (img >> 16) & 0xFFFF == 0:
        return
    from images import collection
    if (index & 0xFFFF) >= len(collection(m.collection(img))):
        return                           # (image beyond the block: nothing, as image_adr, pilotes.i)
    s, t, rendre = _toile(m, desc, clip)
    echelle.dessiner(t, m.collection(img), index & 0xFFFF, x, y, 0x100, 0, 0, s.clip)
    rendre()


def tm_effacer_image(m, desc, x, y, img, index, couleur):
    """Entree 9 (0x17cc) : rectangle des etendues de l'image, decoupe, rempli de couleur."""
    s, t, rendre = _toile(m, desc)
    echelle.effacer_tm(t, m.collection(img), index & 0xFFFF, x, y, s.clip, couleur & 0xFF)
    rendre()


def tm_remplir(m, desc, couleur, clip=None):
    """Entree 11 (0x192f) : toute la decoupe remplie de couleur."""
    s = Surface(m, desc, clip)
    x0, y0, x1, y1 = s.clip
    for y in range(y0, y1 + 1):
        a = s.adr(x0, y)
        m.ram[a:a + x1 - x0 + 1] = bytes([couleur & 0xFF]) * (x1 - x0 + 1)


def tm_copie(m, src, dst):
    """Entree 10 ([7A5A]) : la decoupe de src recopiee dans dst a partir de l'origine de sa
    decoupe (dst + 4, + 6 ; vue plein ecran : y = 24, scene du briefing), decoupee a dst."""
    a, b = Surface(m, src), Surface(m, dst)
    sx0, sy0, sx1, sy1 = a.clip
    dx0, dy0, dx1, dy1 = b.clip
    n = min(sx1 - sx0, dx1 - dx0) + 1
    for y in range(sy1 - sy0 + 1):
        if dy0 + y > dy1:
            break
        o, d = a.adr(sx0, sy0 + y), b.adr(dx0, dy0 + y)
        m.ram[d:d + n] = m.ram[o:o + n]


def tm_lire_point(m, desc, x, y):
    """Entree 13 (0x37b4) : 0xFF00 + couleur du point, ou 0xFFFF hors de la decoupe."""
    s = Surface(m, desc)
    x0, y0, x1, y1 = s.clip
    if y0 <= y <= y1 and x0 <= x <= x1:
        return 0xFF00 | m.ram[s.adr(x, y)]
    return 0xFFFF


def tm_point(m, desc, x, y, couleur):
    """Entree 12 (0x3762) : un point, s'il est dans la decoupe."""
    s = Surface(m, desc)
    x0, y0, x1, y1 = s.clip
    if y0 <= y <= y1 and x0 <= x <= x1:
        m.ram[s.adr(x, y)] = couleur & 0xFF


def tm_rectangle(m, desc, xa, ya, xb, yb, couleur):
    """Entree 17 (0x37f2) : rectangle plein ; x decoupe (rien si xa > x1 ou xb < x0) ; lignes ya a
    yb (une seule, ya, si yb < ya), sautees au-dessus de y0, arret au-dessous de y1."""
    s = Surface(m, desc)
    x0, y0, x1, y1 = s.clip
    if xa > x1 or xb < x0:
        return
    xa, xb = max(xa, x0), min(xb, x1)
    n = ((xb - xa + 1) & 0xFFFF)
    y, k = ya, yb - ya
    while True:
        if y > y1:
            break
        if y >= y0:
            a = s.adr(xa, y)
            m.ram[a:a + n] = bytes([couleur & 0xFF]) * n
        y += 1
        k -= 1
        if k < 0:
            break


def su_boite(m, desc, x, y, img, index, angle, ech, drap, rect):
    """Entree 2 (0x14ec) : boite englobante du dessin (0x708, non decoupee) rangee en rect (4 mots :
    x0, y0, x1, y1) ; 0 si elle est hors de la decoupe (rect inchange)."""
    s = Surface(m, desc)
    b = echelle.boite(m.collection(img), index & 0xFFFF, x, y, ech & 0xFFFF, angle, drap & 0xFFFF,
                      s.clip)
    if b is None:
        return 0
    for k, v in enumerate(b):
        m.sw(rect + 2 * k, v)
    return 1


def _rect_image(m, s, x, y, img, index):
    """Rectangle de l'image sans echelle decoupe (comme 0x14a0 / 0x1636 / 0x17cc) : (x0, y0 de
    l'image, xs, ys, largeur et hauteur copiees, largeur de l'image) ou None."""
    from images import collection, mot
    bloc = m.collection(img)
    oi = collection(bloc)[index & 0xFFFF]
    dr, ga, ha, ba = (mot(bloc, oi + 2 * k, True) for k in range(4))
    x0c, y0c, x1c, y1c = s.clip
    W, Hh = (dr + ga + 1) & 0xFFFF, (ba + ha + 1) & 0xFFFF
    w_, h_ = W, Hh
    x0 = x - ga
    if x0 > x1c:
        return None
    xs = x0
    if x0c - x0 >= 0:
        w_ -= x0c - x0
        xs = x0c
    y0 = y - ha
    if y0 > y1c:
        return None
    ys = y0
    if y0c - y0 >= 0:
        h_ -= y0c - y0
        ys = y0c
    if x + dr < x0c:
        return None
    if x + dr - x1c > 0:
        w_ -= x + dr - x1c
    if y + ba < y0c:
        return None
    if y + ba - y1c > 0:
        h_ -= y + ba - y1c
    return x0, y0, xs, ys, w_, h_, W


def tm_sauver(m, desc, bufp, x, y, img, index, restituer=False):
    """Entree 7 (0x14a0) : le rectangle de l'image (sans echelle, decoupe) copie de l'ecran dans le
    tampon bufp (pointeur lointain ; lignes de la largeur de l'image) ; entree 8 (0x1636,
    restituer) : l'inverse."""
    buf, bufseg = bufp & 0xFFFF, (bufp >> 16) & 0xFFFF
    s = Surface(m, desc)
    r = _rect_image(m, s, x, y, img, index)
    if r is None:
        return
    x0, y0, xs, ys, w_, h_, W = r
    t = bufseg * 16 + ((((ys - y0) * W) & 0xFFFF) + (xs - x0) + buf & 0xFFFF)
    for k in range(h_ & 0xFFFF or 0x10000):
        e = s.adr(xs, ys + k)
        if restituer:
            m.ram[e:e + w_] = m.ram[t:t + w_]
        else:
            m.ram[t:t + w_] = m.ram[e:e + w_]
        t += W


def tm_restituer(m, desc, bufp, x, y, img, index):
    tm_sauver(m, desc, bufp, x, y, img, index, restituer=True)


def _s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def tm_cadre(m, desc, xa, ya, xb, yb, couleur):
    """Entree 18 (0x3896) : contour d'un rectangle (lignes du haut et du bas decoupees en x, cotes
    entre les deux) ; y compares doubles (16 bits, comme l'original)."""
    s = Surface(m, desc)
    x0, y0, x1, y1 = s.clip
    c = couleur & 0xFF
    if xa > x1 or xb < x0:
        return
    xs, xe = max(xa, x0), min(xb, x1)
    if _s16(2 * ya) > _s16(2 * y1) or _s16(2 * yb) < _s16(2 * y0):
        return
    haut, bas = ya, yb
    if _s16(2 * ya) >= _s16(2 * y0):
        a = s.adr(xs, ya)
        m.ram[a:a + xe - xs + 1] = bytes([c]) * (xe - xs + 1)
        haut = ya + 1
    else:
        haut = y0
    if _s16(2 * yb) <= _s16(2 * y1):
        a = s.adr(xs, yb)
        m.ram[a:a + xe - xs + 1] = bytes([c]) * (xe - xs + 1)
        bas = yb - 1
    else:
        bas = y1
    if xa >= x0:
        if haut > bas:
            return
        for y in range(haut, bas + 1):
            m.ram[s.adr(xa, y)] = c
    if xb <= x1:
        for y in range(haut, bas + 1):
            m.ram[s.adr(xb, y)] = c


def tm_ligne(m, desc, xa, ya, xb, yb, couleur):
    """Entree 14 (0x3a12) : segment ; horizontal et vertical decoupes ; oblique entierement dans la
    decoupe : pas de Bresenham de l'original (0x3c32) ; oblique a decouper : hors modele."""
    import ia
    s = Surface(m, desc)
    x0, y0, x1, y1 = s.clip
    c = couleur & 0xFF
    if ya >= yb:
        xa, xb, ya, yb = xb, xa, yb, ya
    if _s16(2 * ya) > _s16(2 * y1) or _s16(2 * yb) < _s16(2 * y0):
        return
    mi, ma = min(xa, xb), max(xa, xb)
    if mi > x1 or ma < x0:
        return
    if ya == yb:
        mi, ma = max(mi, x0), min(ma, x1)
        a = s.adr(mi, ya)
        m.ram[a:a + ma - mi + 1] = bytes([c]) * (ma - mi + 1)
        return
    if xa == xb:
        if xa < x0 or xa > x1:
            return
        for y in range(max(ya, y0), min(yb, y1) + 1):
            m.ram[s.adr(xa, y)] = c
        return
    e6a = _s16(xa - xb)
    dx, dy = abs(e6a), (yb - ya) & 0xFFFF
    if not (x0 <= xa <= x1 and x0 <= xb <= x1 and yb <= y1 and ya >= y0):
        raise ia.NonModelise("ligne oblique decoupee (TM 0x3ce7)")
    pas = -1 if e6a > 0 else 1
    x, y = xa, ya
    if dx < dy:
        n, acc = dy, dy >> 1
        while True:
            m.ram[s.adr(x, y)] = c
            n -= 1
            if n < 0:
                return
            y += 1
            acc += dx
            if acc >= dy:
                acc -= dy
                x += pas
    else:
        n, acc = dx, dx >> 1
        while True:
            m.ram[s.adr(x, y)] = c
            n -= 1
            if n < 0:
                return
            x += pas
            acc += dy
            if acc >= dx:
                acc -= dx
                y += 1


def _l32(v):
    v &= 0xFFFFFFFF
    return v - (1 << 32) if v & 0x80000000 else v


def tm_ellipse(m, desc, xc, yc, rx, ry, couleur):
    """Entree 19 (0x401d) : contour d'une ellipse (point milieu, deux regions, calculs sur 32 bits) :
    a chaque pas, les 4 points symetriques, chacun s'il est dans la decoupe ; rayon nul : segment
    (xc - rx, yc - ry) - (xc + rx, yc + ry) (entree 14)."""
    if rx == 0 or ry == 0:
        tm_ligne(m, desc, xc - rx, yc - ry, xc + rx, yc + ry, couleur)
        return
    s = Surface(m, desc)
    x0, y0, x1, y1 = s.clip
    c = couleur & 0xFF
    a2, b2 = _l32(rx * rx), _l32(ry * ry)
    a2x2, b2x2 = _l32(2 * a2), _l32(2 * b2)
    dx, dy = 0, ry
    px, py = 0, _l32(a2x2 * ry)
    p = _l32((a2 >> 2) + b2 - _l32(a2 * ry))
    bx = ry

    def quatre():
        for x in (xc + dx, xc - dx):
            if not x0 <= x <= x1:
                continue
            for y in (yc + dy, yc - dy):
                if y0 <= y <= y1:
                    m.ram[s.adr(x, y)] = c
    while _l32(px - py) < 0:                     # region 1
        quatre()
        if p >= 0:
            dy -= 1
            bx -= 1
            py = _l32(py - a2x2)
            p = _l32(p - py)
        dx += 1
        px = _l32(px + b2x2)
        p = _l32(p + px + b2)
    t = _l32(a2 - b2)                            # region 2
    t = _l32(t + (t >> 1) - px - py)
    p = _l32(p + (t >> 1))
    while True:
        quatre()
        if p < 0:
            dx += 1
            px = _l32(px + b2x2)
            p = _l32(p + px)
        dy -= 1
        py = _l32(py - a2x2)
        p = _l32(p - _l32(py - a2))
        bx -= 1
        if bx < 0:
            return


for _n in [n for n in list(globals()) if n.startswith(("su_", "tm_"))]:
    globals()[_n] = _compte(globals()[_n])
