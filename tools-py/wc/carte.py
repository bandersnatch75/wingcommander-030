#!/usr/bin/env python3
# Plan de navigation (overlay 0x31940 de WC.EXE) : celui du briefing (scene 4 : 0x32c84 -> 0x32a62),
# le meme qu'en vol (carte). Tampon 9ED6 (260 x 156) : cadre et etoiles (COCKPIT.VGA bloc 2), zones
# d'asteroides et de mines des vagues, points de navigation (symbole selon le type, table 1118), le
# joueur, noms places without chevauchement (0x31fae), panneau de textes a droite. Modele verifie au
# pixel pres contre l'original : verif_carte.py. docs/analysis.md, "Plan de navigation".
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import mission  # noqa: E402
import pilotes as P  # noqa: E402
import texte as T  # noqa: E402

BUFFER = 0x9ED6                  # descripteur du tampon du plan
CTX_NOMS, CTX_PANNEAU = 0x9692, 0x96A4   # contextes de texte : noms (police 2), panneau (police 1)
BOITES, NOMS = 0x95F2, 0x96B6    # rectangles occupes (x0, y0, x1, y1) ; noms (x, y, couleur, texte)
N_BOITES, N_NOMS = 0x1182, 0x1180
ECHELLE, CX, CY = 0x1116, 0x95C6, 0x95C8
FICH_COCKPIT = 8                 # COCKPIT.VGA (bloc 2 : cadre du plan)


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def div(a, b):                   # idiv (troncature vers 0)
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b >= 0) else -q


def _texte(m, fmt, *args):
    """0x31940 (without les deux premiers arguments) : printf dans le tampon du contexte, puis paragraphe."""
    c = T.ctx(m)
    m.sw(c + 0xE, m.w(c + 0xC))
    T._ecrire(m, fmt, args, T._sortie_tampon(m))
    T.paragraphe(m, (m.ds << 16) | (m.w(c + 0xC) & 0xFFFF))


def F_31940(m, align, coul, fmt, *args):
    c = T.ctx(m)
    m.sb(c + 0xA, coul)
    m.sb(c + 0x10, align)
    _texte(m, fmt if isinstance(fmt, bytes) else T.chaine_proche(m, fmt), *args)


# --- coordonnees du plan --------------------------------------------------------------------------
def F_319c3(m, x, y):
    """Point (x, y) du plan (centre 95C6 / 95C8, echelle 1116) -> tampon : x / e + 0x4B, 0x43 - y / e."""
    e = m.w(ECHELLE)
    return s16(div(s16(x - m.w(CX)), e) + 0x4B), s16(0x43 - div(s16(y - m.w(CY)), e))


def F_319f2(m, X, Z):
    """Position (x, z : mots longs) -> (X / 100) >> 8, (Z / 100) >> 8 ; mise a l'echelle si 1114."""
    x = s16(div(X, 100) >> 8)
    y = s16(div(Z, 100) >> 8)
    if m.w(0x1114):
        x, y = F_319c3(m, x, y)
    return x, y


def _etendre(m, x, y):                   # 0x31a4b
    m.sw(0x95EE, min(m.w(0x95EE), x))
    m.sw(0x95EA, max(m.w(0x95EA), x))
    m.sw(0x95F0, min(m.w(0x95F0), y))
    m.sw(0x95EC, max(m.w(0x95EC), y))


def F_31ac5(m):
    """Etendue des points (et du joueur), centre et echelle du plan (150 x 135 avec une marge de 50 %,
    100 si nulle) ; positions des points de vaisseau prises sur le vaisseau en vol."""
    m.sw(0x1114, 0)
    for a in (0x95EE, 0x95EA):
        m.sw(a, m.w(0xD256))
    for a in (0x95F0, 0x95EC):
        m.sw(a, m.w(0xD258))
    for n in range(m.b(0xBD18)):
        r = 0x19 * n
        if mission.F_22fc2(m, n):
            j = ia.F_45353(m, m.b(0xD25D + r))
            if j != -1:
                m.svec(0xD263 + r, m.vec(ia.pv(j)))
        x, y = F_319f2(m, ia.s32(m.l(0xD263 + r)), ia.s32(m.l(0xD26B + r)))
        m.sw(0xD256 + r, x)
        m.sw(0xD258 + r, y)
        _etendre(m, m.w(0xD256 + r), m.w(0xD258 + r))
    _etendre(m, *F_319f2(m, ia.s32(m.l(ia.pv(0))), ia.s32(m.l(ia.pv(0) + 8))))
    dx = s16(m.w(0x95EA) - m.w(0x95EE))
    dy = s16(m.w(0x95EC) - m.w(0x95F0))
    m.sw(CX, s16(m.w(0x95EE) + div(dx, 2)))
    m.sw(CY, s16(m.w(0x95F0) + div(dy, 2)))
    e = max(div(s16(dx + div(dx, 2)), 0x96), div(s16(dy + div(dy, 2)), 0x87))
    m.sw(ECHELLE, e if e != 0 else 0x64)
    m.sw(0x1114, 1)


# --- places occupees, noms ------------------------------------------------------------------------
def _boite(m, k):
    a = BOITES + 8 * k
    return m.w(a), m.w(a + 2), m.w(a + 4), m.w(a + 6)


def F_31e2c(m, x, y, w, h):
    return 1 if x > 0 and y > 0 and s16(x + w) < 0x96 and s16(y + h) < 0x87 else 0


def F_31e5a(m, x, y, w, h):
    """Place libre : dans le plan, aucun point d'aucun rectangle occupe."""
    si = F_31e2c(m, x, y, w, h)
    if si != 1:
        return si
    k = 0
    while k < m.w(N_BOITES) and si:
        x0, y0, x1, y1 = _boite(m, k)
        xx = x
        while s16(x + w) > xx and si:
            yy = y
            while s16(y + h) > yy and si:
                si = 0 if (x0 <= xx <= x1 and y0 <= yy <= y1) else 1
                yy += 1
            xx += 1
        k += 1
    return si


def F_31eec(m, x, y, w, h):
    a = BOITES + 8 * m.w(N_BOITES)
    m.sw(a, x)
    m.sw(a + 2, y)
    m.sw(a + 4, s16(x + w))
    m.sw(a + 6, s16(y + h))
    m.sw(N_BOITES, m.w(N_BOITES) + 1)


def F_31f4a(m, x, y, w, force):
    if F_31e5a(m, x, y, w, 6) or (force and F_31e2c(m, x, y, w, 6)):
        a = NOMS + 8 * m.w(N_NOMS)
        m.sw(a, x)
        m.sw(a + 2, y)
        return 1
    return 0


def F_31fae(m, x, y, coul, s):
    """Nom s pres de (x, y) : a droite, dessous, a gauche, dessous (aligne), dessus, de plus en plus
    loin (12 essais ; au dernier, place meme occupee) ; rectangle occupe ajoute."""
    di = s16(len(T.chaine_proche(m, s)) * 4 + 2)
    a = NOMS + 8 * m.w(N_NOMS)
    m.sw(a + 4, coul)
    m.sw(a + 6, s)
    si = -1
    while True:
        si += 1
        f = 1 if si == 0xC else 0
        if F_31f4a(m, s16(x + si + 4), y, di, 0) \
                or F_31f4a(m, s16(x - div(di, 2)), s16(y + si + 5), di, f) \
                or F_31f4a(m, s16(x - di - 3 - si), y, di, f) \
                or F_31f4a(m, x, s16(y + si + 5), di, f) \
                or F_31f4a(m, s16(x - div(di, 2)), s16(y - 9 - si), di, f) \
                or si == 0xC:
            break
    F_31eec(m, m.w(a), m.w(a + 2), di, 6)
    m.sw(N_NOMS, m.w(N_NOMS) + 1)


def F_320ef(m, x, y, coul, s, n, vaisseau):
    """Nom du point n, sauf si un point d'avant porte le meme vaisseau."""
    if vaisseau != -1:
        for k in range(n):
            if m.b(0xD25D + 0x19 * k) == vaisseau:
                return
    F_31fae(m, x, y, coul, s)


def F_321ca(m):
    """Noms dessines (contexte courant : 0x10990 "%X%Y%F%s")."""
    for k in range(m.w(N_NOMS)):
        a = NOMS + 8 * k
        T.F_10990(m, T.chaine_proche(m, 0x11A8), m.w(a), m.w(a + 2), m.w(a + 4), m.w(a + 6))


# --- symboles -------------------------------------------------------------------------------------
def _occuper(m, x, y, r, oui):
    if oui and r < 5:
        F_31eec(m, s16(x - r), s16(y - r), 2 * r + 1, 2 * r + 1)


def F_32219(m, x, y, r, plein, coul, oui):
    """Cercle (ellipse r x r 7 / 8 : entree 19 ; pleine : entree 20, hors modele)."""
    if plein:
        raise ia.NonModelise("ellipse pleine (TM 0x441f)")
    P.tm_ellipse(m, m.w(CTX_NOMS) & 0xFFFF, x, y, r, div(r * 7, 8), coul)
    _occuper(m, x, y, r, oui)


def F_322c9(m, x, y, r, coul, oui):
    """Carre : 4 points (r = 0) ou contour (x +- r, y +- r)."""
    d = m.w(CTX_NOMS) & 0xFFFF
    if r == 0:
        for xx, yy in ((x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)):
            P.tm_point(m, d, xx, yy, coul)
    else:
        P.tm_frame(m, d, s16(x - r), s16(y - r), s16(x + r), s16(y + r), coul)
    _occuper(m, x, y, r, oui)


def F_323e5(m, x, y, r, coul, oui):
    """Triangle (pointe en haut)."""
    d = m.w(CTX_NOMS) & 0xFFFF
    P.tm_line(m, d, x, s16(y - r), s16(x + r), s16(y + r), coul)
    P.tm_line(m, d, s16(x + r), s16(y + r), s16(x - r), s16(y + r), coul)
    P.tm_line(m, d, s16(x - r), s16(y + r), x, s16(y - r), coul)
    _occuper(m, x, y, r, oui)


def F_3242f(m, x, y, r, coul, oui):
    """Croix (deux diagonales)."""
    d = m.w(CTX_NOMS) & 0xFFFF
    P.tm_line(m, d, s16(x - r), s16(y - r), s16(x + r), s16(y + r), coul)
    P.tm_line(m, d, s16(x - r), s16(y + r), s16(x + r), s16(y - r), coul)
    _occuper(m, x, y, r, oui)


SYMBOLES = {1: F_322c9, 2: F_32219, 3: F_323e5, 4: F_3242f}


def F_324af(m, x0, y0, x1, y1):
    """Decoupe du tampon (0x2357e)."""
    for k, v in enumerate((x0, y0, x1, y1)):
        m.sw(BUFFER + 4 + 2 * k, v)


def F_324cc(m, a, b, r, c1, c2, s):
    """Zone (asteroides, mines) d'une vague : point a + b, cercle de rayon r / (100 x echelle), nom."""
    v = [ia.s32(p + q) for p, q in zip(a, b)]
    r = s16(div(r, m.w(ECHELLE) * 100))         # (0x31999 : produit sur 32 bits)
    x, y = F_319f2(m, v[0], v[2])
    F_32219(m, x, y, r, 0, c1, 1)
    F_31fae(m, x, y, c2, s)


def F_3253b(m, coul, oui):
    """Joueur : un point decale de l'origine de la decoupe, puis le carre de 4 points."""
    x, y = F_319f2(m, ia.s32(m.l(ia.pv(0))), ia.s32(m.l(ia.pv(0) + 8)))
    d = m.w(CTX_NOMS) & 0xFFFF
    x, y = s16(x + m.w(d + 4)), s16(y + m.w(d + 6))
    P.tm_point(m, d, x, y, coul)
    F_322c9(m, x, y, 0, coul, oui)


def F_3259c(m, joueur):
    """Plan : cadre et etoiles (image 0 de [117C] en (1, 1)), noms (police 2), zones des vagues,
    points de navigation (symbole du type ; point d'un vaisseau perdu ou detruit, deja vu (2), a
    sauter : non), le joueur (s'il est demande), les noms."""
    import cockpit
    F_324af(m, 1, 1, 0x99, 0x8A)
    P.tm_image(m, BUFFER, 1, 1, m.l(0x117C), 0)
    F_324af(m, 2, 2, 0x98, 0x89)
    m.sw(CTX_NOMS, BUFFER)
    m.sw(CTX_NOMS + 0xC, 0xA8A6)
    cockpit.F_74e5(m, CTX_NOMS, 2, m.b(0x2E1C) & 0xFF, 0xFF)
    m.sb(CTX_NOMS + 0x10, 0)
    T.F_d820(m, CTX_NOMS)
    m.sw(N_NOMS, 0)
    m.sw(N_BOITES, 0)
    F_31ac5(m)
    f = 0x687C
    while m.b(f + 0x1E) != 0:
        for k in range(10):
            pp = m.w(f + 0x39 + 2 * k)
            if pp == -1:
                continue
            p = 0x6E80 + 0x2A * pp
            t = m.w(p)
            if t not in (0x16, 0x17):
                continue
            nom, c = (0x11B1, 0x2E24) if t == 0x16 else (0x11BB, 0x2E1A)
            F_324cc(m, m.vec(f + 0x1F), m.vec(p + 9), m.w(p + 0x1C), m.b(c) & 0xFF, m.b(c) & 0xFF, nom)
        f += 0x4D
    for n in range(m.b(0xBD18)):
        r = 0x19 * n
        if mission.F_22fc2(m, n):
            if m.b(0x6EA6 + 0x2A * m.b(0xD25D + r)) != 0:
                continue
            if _drap(m, n, 2):
                continue
        x, y = F_319c3(m, m.w(0xD256 + r), m.w(0xD258 + r))
        if mission.F_228ee(m, n):
            continue
        si = 0x1118 + 0xA * m.w(0xD25B + r)
        if not _drap(m, n, 1):
            P.tm_point(m, BUFFER, x, y, m.b(m.w(si + 4) & 0xFFFF) & 0xFF)
        forme = m.w(si)
        if forme in SYMBOLES:
            SYMBOLES[forme](m, x, y, m.w(si + 2), m.b(m.w(si + 6) & 0xFFFF) & 0xFF, 1)
        coul = m.b(0x2E19) & 0xFF if m.b(0x660D) == n else m.b(m.w(si + 8) & 0xFFFF) & 0xFF
        m.sw(0x95CA + 2 * n, m.w(N_NOMS))
        import instruments
        F_320ef(m, x, y, coul, instruments.F_22848(m, n), n, m.b(0xD25D + r))
    if joueur:
        F_3253b(m, m.b(0x2E17) & 0xFF, 1)
        x, y = F_319f2(m, ia.s32(m.l(ia.pv(0))), ia.s32(m.l(ia.pv(0) + 8)))
        F_31fae(m, x, y, m.b(0x2E20) & 0xFF, (m.w(0xC240) + 0xE) & 0xFFFF)
    F_321ca(m)
    F_324af(m, 0, 0, 0x103, 0x9B)


def _drap(m, n, bit):
    return 1 if m.b(0xD25E + 0x19 * n) & bit == bit else 0


def F_32a29(m, n):
    """Note du point n (texte D261 ; '?' en tete : without lui)."""
    p = m.w(0xD261 + 0x19 * n) & 0xFFFF
    return p + 1 if m.d[p] == 0x3F else p


def F_32a62(m, titre, joueur):
    """Plan complet au tampon : fond 2E16, panneau a droite (decoupe 0x9B-0x103 ; police 1 : titre,
    secteur, systeme, aile, ordre, notes du point choisi), plan (0x3259c)."""
    import cockpit
    P.tm_fill(m, BUFFER, m.b(0x2E16) & 0xFF)
    F_324af(m, 0x9B, 2, 0x103, 0x9B)
    m.sw(CTX_PANNEAU, BUFFER)
    m.sw(CTX_PANNEAU + 0xC, 0xA8A6)
    cockpit.F_74e5(m, CTX_PANNEAU, 1, m.b(0x2E1C) & 0xFF, m.b(0x2E16) & 0xFF)
    m.sb(CTX_PANNEAU + 0x10, 0)
    m.sw(CTX_PANNEAU + 2, 0)
    m.sw(CTX_PANNEAU + 4, 0)
    T.F_d820(m, CTX_PANNEAU)
    c = m.b(0x2E22) & 0xFF
    F_31940(m, 0, c, 0x1250)
    F_31940(m, 2, c, 0x1252, titre)
    F_31940(m, 0, c, 0x1257, 0x1184)
    F_31940(m, 0, c, 0x1263, 0x9574)
    F_31940(m, 2, c, 0x1270, 0x959C)
    F_31940(m, 2, c, 0x1278, m.w(0x1192 + 2 * m.w(0x6E86 + 0x2A * m.w(0x9560))))
    F_31940(m, 2, c, 0x1280)
    F_31940(m, 0, c, 0x1288, F_32a29(m, m.b(0x660D)))
    if joueur:
        raise ia.NonModelise("plan de navigation en vol (0x329d3)")
    F_3259c(m, joueur)
