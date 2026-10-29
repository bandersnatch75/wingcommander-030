#!/usr/bin/env python3
# Instruments du cockpit (0x24bba, appelee a chaque tour de la boucle du vol, 0x6ee3) : choix de la
# cible, pannes au hasard, jauges (carburant, energie des canons, boucliers, blindage), voyants,
# radar, vitesses, ecrans de gauche et de droite (modes), curseur des messages. Modele de
# l'original fonction par fonction, sur la memoire du PC (pc.MemPC) ; verifie par verif_pc.py.
# docs/analysis.md, "Cockpit".
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import pilotes as P  # noqa: E402
import texte as T  # noqa: E402
from cockpit import (ECRAN, EQUIPE, X_ECR, F_215d3, F_221c4, octet, s8, s16, son,  # noqa: E402
                     F_23dcc, F_21b55, F_21bac)

TYPE, PROF, CLASSE = 0xBD1A, 0xB862, 0xBFF8
ETAT = 0xCA56                       # 9 : detruit
DRAPEAUX = 0x8D8E                   # clignotants / voyants (octets), 8CA8 : dernier etat dessine
TAMPON = 0x9772                     # chaine de travail (nombres)


def div(a, b):
    """idiv : quotient tronque vers 0."""
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b >= 0) else -q


def rem(a, b):
    return a - div(a, b) * b


def cls(m):
    return 0x49DC + 0x6F * m.w(CLASSE)


def itoa(m, v, dest=TAMPON):
    """0x32b1 (base 10, signe) : chaine en dest ; rend dest."""
    s = b"%d" % s16(v)
    m.d[dest:dest + len(s) + 1] = s + b"\0"
    return dest


def strcpy(m, dest, src):
    s = T.chaine_proche(m, src) + b"\0"
    m.d[dest:dest + len(s)] = s


# --- choix de la cible (0x240b1) --------------------------------------------------------------------
def F_23f78(m):
    """Candidats : objets 1 a 9 de type >= 0xC, non detruits, vus, a moins de 0x2EE0 (D240, BE58,
    nombre 6649) ; trie par distance (0x2d245) ; rend 1 si l'un est ennemi."""
    ennemi = 0
    m.sb(0x6649, 0)
    for i in range(1, 10):
        if m.w(TYPE + 2 * i) < 0xC or m.w(ETAT + 2 * i) == 9 or m.w(X_ECR + 2 * i) == -0x7FFF:
            continue
        d = m.w(PROF + 2 * i) & 0xFFFF
        if d >= 0x2EE0:
            continue
        n = s8(m.b(0x6649))
        m.sb(0xD240 + n, i)
        m.sw(0xBE58 + 2 * n, d)
        m.sb(0x6649, n + 1)
        if m.w(EQUIPE + 2 * i) != m.w(EQUIPE):
            ennemi = 1
    if s8(m.b(0x6649)) > 1:
        ia.F_2d245(m)
    return ennemi


def F_2229e(m):
    son(m, 0x60E, m.ds, 0, 0x7F, 0x64, 1, 1)


def F_240b1(m):
    """Cible du joueur (C284) : abandon si detruite ; verrouillage manuel (6641) perdu au hasard
    (panne 5, une image sur 8) ; sinon la plus proche des ennemies (candidats tries)."""
    si = s8(m.b(0xC284))
    choisir = 1
    if si != -1 and m.w(ETAT + 2 * si) == 9:
        m.sb(0xC284, 0xFF)
        si = -1
    avant = si
    if m.w(0x6641) != 0 and rem(m.w(0xC752), 8) == 0 and ia.F_222c0(m, 5):
        m.sw(0x6641, 0)
        F_2229e(m)
    if si != -1:
        if m.w(0x6641) == 0 and m.w(X_ECR + 2 * si) == -0x7FFF:
            pass
        elif m.w(0x6641) != 0:
            return
        elif m.w(EQUIPE + 2 * si) != m.w(EQUIPE):
            return
    if si == -1:
        m.sw(0x6641, 0)
    ennemi = F_23f78(m)
    n = s8(m.b(0x6649))
    if n == 0:
        if m.w(0x6641) != 0:
            m.sb(0xC284, avant)
        else:
            m.sb(0xC284, 0xFF)
    else:
        if (ennemi == 0 and avant != -1 and m.w(EQUIPE + 2 * avant) == m.w(EQUIPE)
                and (m.w(0x6641) != 0 or m.w(X_ECR + 2 * si) != -0x7FFF)):
            m.sb(0xC284, avant)
            choisir = 0
        if choisir:
            di = 0
            while di < n and m.w(EQUIPE + 2 * s8(m.b(0xD240 + di))) == m.w(EQUIPE):
                di += 1
            m.sb(0xC284, m.b(0xD240 + rem(di, n)))
    if s8(m.b(0xC284)) != avant:
        if avant != -1:
            if octet(m, 0xC284) == 0xFF or m.w(EQUIPE + 2 * avant) != m.w(EQUIPE + 2 * si):
                m.sw(0x6641, 0)
        m.sw(0x6638, -1)


# --- pannes au hasard (0x2deda) ---------------------------------------------------------------------
def F_2de87(m, i, lim):
    if s8(m.b(0xD24C + i)) > lim:
        raise ia.NonModelise("panne et message (0x2de87)")
    return 0


def F_2deda(m, si):
    """si : registre de l'appelant (0x6e29 : [8501] avant la boucle) ; octet [si - 0x2DB4] < 4 :
    une chance sur 250 d'une panne (systeme 2, ou 0 avec degats, ou le carburant D22C)."""
    if s8(m.b((si - 0x2DB4) & 0xFFFF)) >= 4:
        return
    if ia.hasard(m, 0x1F4) >= 2:
        return
    r = ia.hasard(m, 2)
    if r == 0:
        F_2de87(m, 2, 1)
    elif r == 1:
        if F_2de87(m, 0, 2):
            ia.F_26ba5(m, 0, -1, 3)
    elif r == 2:
        if m.w(cls(m) + 0x10) - 3 < s8(m.b(0xD22C)):
            m.sb(0xD22C, m.b(0xD22C) - 1)


# --- jauges et voyants -------------------------------------------------------------------------------
def F_21ce6(m, i, per):
    """Clignotant i : periode per en tours (C0B8) ; >= 20 : eteint ; 0 : bascule a chaque appel."""
    per = s16(per)
    if per >= 0x14:
        m.sb(DRAPEAUX + i, 0)
    elif per == 0 or rem(m.w(0xC0B8), per) == 0:
        m.sb(DRAPEAUX + i, m.b(DRAPEAUX + i) ^ 1)


def F_21636(m, g, v):
    """Jauge g (table 443C + 0x80 classe + 0x10 g : genre, x0, y0, x1, y1, maximum, images vide et
    pleine) a v pour cent : deux images (bloc [9EF8]) au meme point, decoupees par le descripteur
    A854 (A858..A85E) : partie vide puis partie pleine ; genres 0 / 1 verticaux, 2 / 3 horizontaux,
    1 et 3 a l'envers."""
    t = (s8(m.b(0xBFF4)) << 7) + (g << 4)
    w = lambda k: m.w(t + 0x443C + k)
    maxi = w(0xA)
    si = div(s16(v) * maxi, 100)
    x0 = w(2)
    m.sw(0xA858, x0)
    if x0 == -0x63:
        return
    m.sw(0xA85C, w(6))
    m.sw(0xA85A, w(4))
    m.sw(0xA85E, w(8))
    y0, x1o, y1o = w(4), w(6), w(8)
    im1, im2 = s8(m.b(t + 0x444A)), s8(m.b(t + 0x4448))
    genre = w(0)
    img = m.l(0x9EF8)
    if genre < 2:
        if genre == 1:
            si = s16(maxi - si)
            im1, im2 = im2, im1
        m.sw(0xA85E, m.w(0xA85E) - si)
        if m.w(0xA85E) >= m.w(0xA85A):
            P.tm_image(m, 0xA854, x0, y0, img, im2)
        m.sw(0xA85A, m.w(0xA85E) + 1)
        m.sw(0xA85E, y1o)
        if m.w(0xA85E) >= m.w(0xA85A):
            P.tm_image(m, 0xA854, x0, y0, img, im1)
    else:
        if genre == 3:
            si = s16(maxi - si)
            im1, im2 = im2, im1
        m.sw(0xA85C, m.w(0xA85C) - si)
        if m.w(0xA85C) >= m.w(0xA858):
            P.tm_image(m, 0xA854, x0, y0, img, im2)
        m.sw(0xA858, m.w(0xA85C) + 1)
        m.sw(0xA85C, x1o)
        if m.w(0xA85C) >= m.w(0xA858):
            P.tm_image(m, 0xA854, x0, y0, img, im1)


def ldiv(a, b):
    return div(ia.s32(a), ia.s32(b))


def F_21e3e(m):
    """Carburant (jauge 0, clignotant 6) et energie des canons (jauge 1) ; alarmes : campagne."""
    c = cls(m)
    v = ldiv(ia.s32(m.l(0xBE6C) * 100), m.l(c + 0xC)) & 0xFFFF
    F_21ce6(m, 6, v)
    F_21636(m, 0, v)
    F_21636(m, 1, m.w(0xBE3A))
    alarme(m)


def alarme(m):
    """Alarme des boucliers (campagne, fin de 0x21e3e) : voyant 3, son (8D98)."""
    if m.w(0x3077) == 0:
        if F_6f38(m) >= 3 and ia.m16(m.w(0xC430) + m.w(0xC432)) < 10:
            F_21ce6(m, 3, 2)
            if m.l(0x8D98) == 0 or rem(m.w(0xC0B8), 10) == 0:
                m.sl(0x8D98, son(m))
        elif m.l(0x8D98) != 0:           # (son arrete : 0x8494)
            m.sl(0x8D98, 0)
            m.sb(0x8D91, 0)


def F_6f38(m):
    """Niveau des degats du joueur (0 a 3) : moteur (C17A x 5), structure (D22C x 30 / [+0x10] de
    la classe), blindages (4 x (max - reste) / max, x 2)."""
    c = cls(m)
    di = ia.m16(m.w(0xC17A) * 5 + div(ia.m16(s8(m.b(0xD22C)) * 30), m.w(c + 0x10)))
    dx = 0
    for k in range(4):
        mx = m.w(c + 0x5F + 2 * k)
        dx = ia.m16(dx + div(ia.m16(ia.m16(mx - m.w(0xC85E + 2 * k)) << 2), mx))
    di = ia.m16(di + ia.m16(dx << 1))
    return 0 if di < 5 else 1 if di < 0x28 else 2 if di < 0x46 else 3


def F_21f2b(m):
    """Boucliers et blindage : jauges 2 a 7, clignotants 0 et 1, nombres (champs 4 et 5)."""
    c = cls(m)
    for g, a, k in ((2, 0xC85E, 0x5F), (3, 0xC860, 0x61), (4, 0xC862, 0x65), (5, 0xC864, 0x63)):
        F_21636(m, g, div(m.w(a) * 100, m.w(c + k)))
    for f, g, a, k, champ in ((0, 6, 0xC430, 0x5B, 4), (1, 7, 0xC432, 0x5D, 5)):
        v = div(m.w(a) * 100, m.w(c + k))
        F_21ce6(m, f, v)
        F_21636(m, g, v)
        F_21889(m, champ, itoa(m, m.w(a)))


def F_21bfa(m, i, r):                    # un vaisseau de l'equipe 1 a moins de r de i ?
    for s in range(10):
        if m.w(TYPE + 2 * s) >= 0xC and m.w(EQUIPE + 2 * s) == 1 \
                and ia.F_2840a(m, ia.pv(i), ia.pv(s), r):
            return 1
    return 0


def F_21c4e(m, f):
    """Pilote automatique permis (voyant AUTO, 8D92) : pas pres du point de navigation (8 000),
    pas d'ennemi a moins de 16 000, pas de C362 ; f : message de refus (texte 0x814, 0x821, 0x82C)."""
    if m.b(0xBD18) == 0:
        return 0
    si = 0
    if ia.F_27de1(m, 0, 0xD263 + 0x19 * m.b(0x660D)) < 0x1F40:
        si = 0x814
    elif F_21bfa(m, 0, 0x3E80):
        si = 0x821
    elif m.w(0xC362) != 0:
        si = 0x82C
    if f and si:                         # (message de refus en bas de l'ecran de droite)
        import cockpit
        cockpit.F_21b81(m, si, m.ds, m.b(0x2E19) & 0xFF, 3)
    return 0 if si else 1


def F_21d42(m):
    """Voyants 0 a 6 : image (bloc [9EF8]) redessinee quand le drapeau change (8D8E / 8CA8) ;
    toutes les 4 images, 8D92 = point de navigation atteint (0x21c4e)."""
    if rem(m.w(0xC752), 4) == 0:
        m.sb(0x8D92, F_21c4e(m, 0))
    c = s8(m.b(0xBFF4))
    for i in range(7):
        if m.b(0x8CA8 + i) == m.b(DRAPEAUX + i):
            continue
        x = m.w(0x436A + 14 * c + 2 * i)
        y = m.w(0x43B0 + 14 * c + 2 * i)
        idx = s8(m.b((0x4419 if octet(m, DRAPEAUX + i) == 1 else 0x43F6) + 7 * c + i))
        P.tm_image(m, ECRAN, x, y, m.l(0x9EF8), idx)
        m.sb(0x8CA8 + i, m.b(DRAPEAUX + i))


def F_24217(m):
    """Voyant 2 (missile ennemi verrouille sur le joueur) et voix."""
    if ia.F_45589(m, 0):
        F_21ce6(m, 2, 1)
        musique(m, 3, 1, -1)
    else:
        m.sb(0x8D90, 0)


def musique(m, n, mode, arg):
    """0x7eeb : theme musical n (0x7d96, pilote de la musique : son etat, DGROUP 7700-79FF, et les
    morceaux charges ; frontiere : le Falcon a sa musique). Rend 1."""
    m.musiques = getattr(m, "musiques", []) + [(n, mode, arg)]
    return 1


# --- textes des champs ----------------------------------------------------------------------------
def F_215e6(m, desc, x0, y0, x1, y1, coul):
    """Rectangle rempli (TM 11 sur une copie du descripteur), s'il n'est pas vide."""
    if x0 <= x1 and y0 <= y1:
        P.tm_remplir(m, desc, coul, clip=(x0, y0, x1, y1))


def F_21889(m, champ, chaine):
    """Champ de texte (table 8D48 + 8 champ : contexte, x, y, fin du texte precedent ; x = -0x63 :
    absent) : texte, puis fond (2E16) jusqu'a la fin du precedent."""
    t = 0x8D48 + 8 * champ
    if m.w(t + 2) == -0x63:
        return
    c = m.w(t) & 0xFFFF
    T.F_d820(m, c)
    T.F_d83e(m, m.w(t + 4), m.w(t + 2))
    T.F_10990(m, T.chaine_proche(m, chaine))
    y = m.w(t + 4)
    F_215e6(m, ECRAN, m.w(c + 2), y, m.w(t + 6), y + m.fw(T.police(m)) - 1, octet(m, 0x2E16))
    m.sw(t + 6, m.w(c + 2))


def F_21838(m, champ, c):
    t = 0x8D48 + 8 * champ
    m.sw(t, c)
    m.sw(t + 2, m.w(c + 2))
    m.sw(t + 4, m.w(c + 4))
    m.sw(t + 6, 0)


def F_221fa(m):
    """Vitesses : consigne (B9F6 >> 8) x 10 (champ 2) et reelle |CAE2| x 10 (champ 3)."""
    T.F_d820(m, 0x9EC4)
    v = s16((ia.s32(m.l(0xB9F6)) >> 8) * 10)
    F_21889(m, 2, itoa(m, v))
    L = ia.s32(m.t.longueur(m.vec(0xCAE2)))
    F_21889(m, 3, itoa(m, ia.fmul(L, 0xA00) >> 8))


# --- radar (0x231de) ------------------------------------------------------------------------------
PX, PY, SOUS = 0x8CC8, 0x8CDE, 0x8D78   # points du radar (x, y ; couleur dessous), objets 1 a 10


def F_23013(m):
    """Points du radar effaces (couleur sauvee rendue), marque du point de navigation rendue."""
    c = m.w(0x77B)
    if c != -1:
        P.tm_point(m, ECRAN, m.w(PX + 2 * c), m.w(PY + 2 * c), m.w(SOUS + 2 * c))
        m.sw(PX + 2 * c, 0)
    if m.w(0x8CDC) != 0:
        P.tm_restituer(m, ECRAN, m.l(0x8CBE), m.w(0x8CDC),
                       m.w(0x8CF2), m.l(0xA84C), 2)
        m.sw(0x8CDC, 0)
    for i in range(9, 0, -1):
        if m.w(PX + 2 * i) != 0:
            P.tm_point(m, ECRAN, m.w(PX + 2 * i), m.w(PY + 2 * i), m.w(SOUS + 2 * i))
            m.sw(PX + 2 * i, 0)
    m.sw(0x77B, -1)


def F_2314b(m, i):
    """Couleur du point de l'objet i (ou None) : chasseur 2E1A ennemi / 2E18 ami / 2E1C ; grand
    vaisseau 2E1D / 2E17 (classe 8) / 2E1F ; type 11 (missile) 2E19 si [C284 + i] = 0."""
    t = m.w(TYPE + 2 * i)
    e = m.w(EQUIPE + 2 * i)
    if t < 0xB:
        return None
    if t == 0xC:
        return octet(m, 0x2E1A if e == 1 else (0x2E18 if e == 0 else 0x2E1C))
    if t == 0xD:
        return octet(m, 0x2E1D if e == 1 else (0x2E17 if m.w(CLASSE + 2 * i) == 8 else 0x2E1F))
    if m.b(0xC284 + i) == 0:
        return octet(m, 0x2E19)
    return None


def F_22ed7(m, i, az, el):
    """Point du radar : x = az / 4 (|az| < 45) ou az / 6, y = -el / 3, + centre ; borne (table
    475C + 12 cockpit)."""
    t = 0x475C + 12 * s8(m.b(0xBFF4))
    x = div(az, 4) if abs(az) < 0x2D else div(az, 6)
    x = s16(x + m.w(t))
    y = s16(div(s16(-el), 3) + m.w(t + 2))
    x = max(min(x, m.w(t + 8)), m.w(t + 4))
    y = max(min(y, m.w(t + 0xA)), m.w(t + 6))
    m.sw(0x8CBA, x)
    m.sw(0x8CBC, y)
    m.sw(PX + 2 * i, x)
    m.sw(PY + 2 * i, y)


def F_231de(m):
    """Radar : objets 1 a 9 a moins de 0xEA6000 (24.8), point a la couleur de l'objet (la cible
    77B clignote) ; mode 5 de l'ecran 1 : marque du point de navigation (image 2 de [A84C])."""
    F_23013(m)
    c = s8(m.b(0xC284))
    m.sw(0x77B, c)
    if c != -1 and m.w(TYPE + 2 * c) < 0xC:
        m.sw(0x77B, -1)
    for i in range(1, 10):
        col = F_2314b(m, i)
        if col is None:
            continue
        L, az, el = ia._spherique(m, m.vec(0xCE9A + 12 * i))
        if L == 0:
            raise ia.NonModelise("objet sur la camera (0x27262)")
        if ia.s32(L) >= 0xEA6000:
            continue
        F_22ed7(m, i, az, el)
        m.sw(SOUS + 2 * i, P.tm_lire_point(m, ECRAN, m.w(0x8CBA), m.w(0x8CBC)))
        if i != m.w(0x77B):
            P.tm_point(m, ECRAN, m.w(0x8CBA), m.w(0x8CBC), col)
    if ia.F_22029(m, 1) == 5:            # point de navigation choisi : image 2 de [A84C]
        import mission
        L, az, el = mission.F_230d2(m, 1)
        if L == 0:
            raise ia.NonModelise("point de navigation sur la camera (0x230d2)")
        F_22ed7(m, 0xA, az, el)
        P.tm_sauver(m, ECRAN, m.l(0x8CBE), m.w(0x8CBA), m.w(0x8CBC), m.l(0xA84C), 2)
        P.tm_image(m, ECRAN, m.w(0x8CBA), m.w(0x8CBC), m.l(0xA84C), 2)
    c = m.w(0x77B)
    if c != -1:
        col = F_2314b(m, c)
        if col is not None:
            coul = col if rem(m.w(0xC0B8), 2) != 0 else octet(m, 0x2E16)
            P.tm_point(m, ECRAN, m.w(PX + 2 * c), m.w(PY + 2 * c), coul)


# --- ecrans de gauche et de droite (0x24a1f) ----------------------------------------------------------
def F_2211a(m, i):
    """Ecran i efface (couleur 2E16 ; mode 0 : cadre, hors modele) ; mode retenu en CA46 + 2 i."""
    if ia.F_22029(m, i) == 0:
        raise ia.NonModelise("ecran du cockpit eteint (0x23f12)")
    P.tm_remplir(m, 0x9F4A if i == 1 else 0x9F36, octet(m, 0x2E16))
    m.sw(0xCA46 + 2 * i, ia.F_22029(m, i))


def F_22178(m, i):
    change = 1 if ia.F_22029(m, i) != m.w(0xCA46 + 2 * i) else 0
    if change:
        F_2211a(m, i)
    return change


def F_25480(m):
    """Ecran de droite, mode 3 : titre (AUTO TARGETTING / LOCKED TARGET), nom et distance de la
    cible (champ 1), son image (classe +0x6B : 4 parties, pleines si la protection est au-dessus
    de la moitie) et ses boucliers (images de [A99E])."""
    T.F_7597(m, 0x9F24, m.w(0x9F4E), m.w(0x9F50), 0xA70, 2)
    if m.w(0x6641) != 0:
        T.F_10990(m, T.chaine_proche(m, 0xA71), octet(m, 0x2E1A), 0xA78, octet(m, 0x2E22))
    else:
        T.F_10990(m, T.chaine_proche(m, 0xA89), octet(m, 0x2E22), 0xA8E)
    c = s8(m.b(0xC284))
    if c != -1 and (m.w(TYPE + 2 * c) < 0xC or m.w(ETAT + 2 * c) == 9):
        m.sb(0xC284, 0xFF)
        c = -1
    m.sb(0x663C, c)
    T.F_10990(m, T.chaine_proche(m, 0xAA0))
    if c == -1:
        T.F_10990(m, T.chaine_proche(m, 0xAA9))
        return
    di = 0x49DC + 0x6F * m.w(CLASSE + 2 * c)
    v = s8(m.b(0xD1A2 + c))
    if 0 <= v <= 7:
        T.F_10990(m, T.chaine_proche(m, 0xAAF), m.w(0x98CA + 2 * v) + 0xE)
    elif 9 <= v <= 12:
        T.F_10990(m, T.chaine_proche(m, 0xAB3), m.w(0xACF + 2 * v))
    else:
        T.F_10990(m, T.chaine_proche(m, 0xAB7), m.w(di))
    T.F_10990(m, T.chaine_proche(m, 0xABB))
    F_21838(m, 1, 0x9F24)
    if m.w(X_ECR + 2 * c) == -0x7FFF:
        m.sb(0x663C, 0xFF)
        return
    x, y = s16(m.w(0x9F4E) + 0x25), s16(m.w(0x9F50) + 0x26)
    k = s16((3 - min(div(m.w(0xC432 + 4 * c) * 6, m.w(di + 0x5D)), 3)) * 2)
    if k < 6:
        P.tm_image(m, 0x9F4A, x, y, m.l(0xA99E), k)
    for si in range(4):
        clip = (s16(m.w(0xA50 + 8 * si) + x), s16(m.w(0xA52 + 8 * si) + y),
                s16(m.w(0xA54 + 8 * si) + x), s16(m.w(0xA56 + 8 * si) + y))
        plein = 0 if m.w(0xC85E + 8 * c + 2 * si) > (m.w(di + 0x5F + 2 * si) >> 1) else 1
        P.tm_image(m, 0x9F4A, x, y, m.l(di + 0x6B), plein, clip=clip)
    P.tm_image(m, 0x9F4A, x, y, m.l(di + 0x6B), 2)
    k = s16((3 - min(div(m.w(0xC430 + 4 * c) * 6, m.w(di + 0x5B)), 3)) * 2)
    if k < 6:
        P.tm_image(m, 0x9F4A, x, y, m.l(0xA99E), k + 1)


def F_2575d(m):
    """Ecran de droite, mode 3, a chaque tour : redessine (0x25480) si la cible a change ou une image
    sur 8 ; distance (champ 1 : TOO FAR au-dela de 30000, ----- m hors de vue) ; fin du
    clignotement du verrouillage."""
    si = s8(m.b(0xC284))
    if m.w(ETAT + 2 * si) == 9:
        raise ia.NonModelise("cible detruite (0x221a9)")
    if si != -1 and m.w(TYPE + 2 * si) < 0xC:
        m.sb(0xC284, 0xFF)
        si = -1
    if s8(m.b(0x663C)) != si or rem(m.w(0xC752), 8) == 0:
        F_2211a(m, 1)
        F_25480(m)
    if si == -1:
        return
    if m.w(X_ECR + 2 * si) != -0x7FFF:
        d = m.w(PROF + 2 * si) & 0xFFFF
        if d > 0x7530:
            strcpy(m, TAMPON, 0xAC5)
        else:
            itoa(m, d)
            n = len(T.chaine_proche(m, TAMPON))
            strcpy(m, TAMPON + n, 0xACD)
    else:
        strcpy(m, TAMPON, 0xAD0)
    F_21889(m, 1, TAMPON)
    if m.w(0x6638) == 0:
        if m.w(0x663F) == 1:
            m.sw(0x663F, 0)
    elif m.w(0x6636) != 0:
        F_215e6(m, 0x9F4A, m.w(0x9F4E), s16(m.w(0x9F54) - 6), m.w(0x9F52), m.w(0x9F54),
                octet(m, 0x2E16))
        m.sw(0x6636, 0)


def F_24a1f(m):
    """Ecrans du cockpit (0 : gauche, contexte 9F02 ; 1 : droite, 9F24) selon leur mode (0x22029) :
    a un changement de mode, efface et dessine ; sinon mise a jour."""
    T.F_d820(m, 0x9F02)
    neuf = F_22178(m, 0)
    mode = ia.F_22029(m, 0)
    if mode == 1:
        if neuf:
            F_225d3(m)
    elif mode in (0, 2, 8):
        raise ia.NonModelise("ecran 0, mode %d" % mode)
    if ia.F_22029(m, 0) == 0:
        m.sl(0x8D2B, 0)
    else:
        F_21b55(m, 0x8D20)
    T.F_d820(m, 0x9F24)
    neuf = F_22178(m, 1)
    mode = ia.F_22029(m, 1)
    if mode == 3:
        if neuf:
            F_25480(m)
        else:
            F_2575d(m)
    elif mode == 5:
        if neuf:
            F_2288d(m)
        else:
            F_22e95(m)
    elif mode == 4:                          # the radio (radio.py)
        import radio
        if neuf:
            radio.F_25e36(m)
        else:
            radio.F_25dc4(m)
    elif mode in (0, 6):
        raise ia.NonModelise("ecran 1, mode %d" % mode)
    m1 = ia.F_22029(m, 1)
    if m1 in (0, 6):
        m.sl(0x8D3A, 0)
    else:
        F_21b55(m, 0x8D2F)
    if m.w(0x3077) and m.l(0xA88C) != 0:
        raise ia.NonModelise("0x2435d")


# --- ecran de navigation (mode 5 de l'ecran de droite) -------------------------------------------
def F_22848(m, n):
    """Nom du point de navigation n : NONE (au-dela de la table), UNKNOWN (texte commencant par '?'
    et point pas encore vu), sinon [D25F] (pointeur proche)."""
    if m.b(0xBD18) <= n:
        return 0x87D
    if octet(m, m.w(0xD261 + 0x19 * n)) == 0x3F and not _nav_drap(m, n, 4):
        return 0x882
    return m.w(0xD25F + 0x19 * n) & 0xFFFF


def F_227e5(m):
    """Distance au point (champ 0) : "n km" (C686 > 0) ou CALCULATING ; 775 = C686."""
    c = ia.s32(m.l(0xC686))
    if c > 0:
        t = b"%d km" % c
        m.d[TAMPON:TAMPON + len(t) + 1] = t + b"\0"
        F_21889(m, 0, TAMPON)
    else:
        F_21889(m, 0, 0x86D)
    m.sl(0x775, m.l(0xC686))


def F_2288d(m):
    """Ecran de droite, mode 5 : COMP NAVIGATION, destination, distance (champ 0), (N)ew Objective."""
    T.F_7597(m, 0x9F24, m.w(0x9F4E), m.w(0x9F50), 0x88A, 2)
    T.F_10990(m, T.chaine_proche(m, 0x89A), F_22848(m, m.b(0x660D)))
    T.F_10990(m, T.chaine_proche(m, 0x8AD))
    F_21838(m, 0, 0x9F24)
    T.F_10990(m, T.chaine_proche(m, 0x8B8))
    F_227e5(m)


def F_22e38(m, n):
    """Le point n est un vaisseau perdu : types 2, 3 (fiche +0x26 non nulle), 4 (+0x26 = 3)."""
    r = 0x19 * n
    e = m.b(0x6EA6 + 0x2A * m.b(0xD25D + r))
    t = m.w(0xD25B + r)
    if t in (2, 3):
        return 1 if e != 0 else 0
    return 1 if t == 4 and e == 3 else 0


def F_22e95(m):
    """Mise a jour de l'ecran de navigation : point choisi suivi (0x22d87), distance redessinee
    quand elle change."""
    if F_22e38(m, m.b(0x660D)):
        F_22a5f(m)
        m.sw(0xCA46 + 2, 0)                     # (0x221a9 (1))
    else:
        F_22d87(m, m.b(0x660D))
    if m.l(0x775) != m.l(0xC686):
        F_227e5(m)


# --- curseur des messages et divers --------------------------------------------------------------
def F_2472c(m):
    """Curseur des messages (75F, 763..767) : anime puis libere."""
    if m.w(0x767) == 0x7FFF:
        m.sw(0x767, 0)
    if not F_215d3(m):
        if m.l(0x763) != 0:
            raise ia.NonModelise("memoire du curseur rendue (0x70c4)")
        return
    if m.w(0x767) == 0:
        son(m, 0x5EE, m.ds, 0, 0x7F, div(s16(m.w(0x8D3E) * 2), 5), 3, 1)
    m.sw(0x767, m.w(0x767) + 1)
    if m.w(0x767) == 3:
        raise ia.NonModelise("curseur des messages (0x24660)")
    if F_215d3(m) and m.l(0x763) != 0 and m.l(0x75F) != 0:
        P.tm_sauver(m, ECRAN, m.l(0x75F), m.w(0x8D3E), m.w(0x8D40),
                    m.l(0x763), m.w(0x767))
        P.tm_image(m, ECRAN, m.w(0x8D3E), m.w(0x8D40), m.l(0x763), m.w(0x767))
        m.sb(0x712, 0xFF)


def F_2498d(m, k, msg):
    """Message radio msg du vaisseau k, montre (0x26230) si l'ecran de droite n'est pas en mode 4,
    hors TrainSim et lancement, vue du cockpit, pas de message en cours."""
    if ia.F_22029(m, 1) != 4 and m.w(0x3077) == 0 and m.w(0xAC) == 0 and m.w(0x6624) == 0 \
            and not F_221c4(m):
        import cockpit
        cockpit.F_26230(m, k, msg)


def F_2449b(m):
    """Communications (campagne) : messages radio en attente (D236 + k) dits ; rarement (1 sur
    5 000), un ennemi au combat (modes 4, 6 ; pilote nomme, ou 1 fois sur 5) en prepare un (2, 3)."""
    if m.w(0xAC) != 0 or m.w(0x3077) != 0:
        return
    k = 1
    while not F_221c4(m) and k <= 9:
        if m.w(TYPE + 2 * k) >= 0xC and m.b(0xD236 + k) != -1:
            F_2498d(m, k, m.b(0xD236 + k))
            m.sb(0xD236 + k, -1)
        k += 1
    if ia.hasard(m, 0x1388) <= 0x1386:
        return
    k = 1
    while m.w(0xB04) == -1 and k <= 9:
        if m.w(TYPE + 2 * k) >= 0xC and m.w(EQUIPE + 2 * k) == 1 and m.w(0xCDE2 + 2 * k) in (6, 4) \
                and (m.b(0xD1A2 + k) != -1 or ia.hasard(m, 100) < 0x14):
            m.sb(0xD236 + k, ia.hasard(m, 2) + 2)
            return
        k += 1


def F_224e6(m):
    """Arme qui part sur l'ecran des armes (76D : image dans [A864], -1 : rien) : fond rendu (TM 8,
    tampon 769), l'image monte (ou descend : type 0x21) de 76E pixels (qui croit), fond sauve et
    image dessinee si l'ecran 0 est en mode 1 ; fin quand elle sort de la zone (9F3C - 10, 9F40)."""
    if octet(m, 0x76D) == 0xFF:
        return
    voir = 1 if m.w(0x6624) == 0 and ia.F_22029(m, 0) == 1 else 0
    if m.b(0x76F) != 0:
        P.tm_restituer(m, 0x9F36, m.l(0x769), m.w(0x8CC2),
                       m.w(0x8CC4), m.l(0xA864), s8(m.b(0x76D)))
    if not (s16(m.w(0x9F3C) - 10) < m.w(0x8CC4) < m.w(0x9F40)):
        m.sb(0x76D, 0xFF)
        return
    d = s8(m.b(0x76E))
    m.sw(0x8CC4, m.w(0x8CC4) + (d if m.w(0x8D9E) == 0x21 else -d))
    m.sb(0x76E, m.b(0x76E) + 1)
    if voir:
        P.tm_sauver(m, 0x9F36, m.l(0x769), m.w(0x8CC2), m.w(0x8CC4),
                    m.l(0xA864), s8(m.b(0x76D)))
        P.tm_image(m, 0x9F36, m.w(0x8CC2), m.w(0x8CC4), m.l(0xA864), s8(m.b(0x76D)))
    m.sb(0x76F, voir)


def F_249ea(m):
    """Campagne : le vaisseau de la premiere fiche de type 8 (8CF4 : le porte-avions) perdu, et plus
    d'ennemi a moins de 30 000 du joueur : fin du vol (AE = 3)."""
    if m.w(0x3077) != 0:
        return
    if m.b(0x6EA6 + 0x2A * m.w(0x8CF4)) == 3 and not ia.F_45afa(m, 0, 0x7530):
        m.sw(0xAE, 3)


def F_243cc(m):
    if m.l(0xA88C) != 0:
        raise ia.NonModelise("0x243cc")


# --- points de navigation (0x22d87 : un par tour) ---------------------------------------------------
def _nav_drap(m, n, bit):                # 0x22766 (4), 0x22789 (1), 0x227ac (2) : drapeaux D25E
    return 1 if m.b(0xD25E + 0x19 * n) & bit == bit else 0


def F_227cf(m, n, bit):
    m.sb(0xD25E + 0x19 * n, m.b(0xD25E + 0x19 * n) | bit)


def F_22d18(m, n, d, j):
    """Point n vu (drapeau 4) a moins de 16 000, si son vaisseau j (s'il y en a un) est a l'ecran."""
    if not _nav_drap(m, n, 4) and d < 0x3E80 and (j == -1 or m.o(ia.ECRAN_X, j) != -0x7FFF):
        F_227cf(m, n, 4)


def F_22d4f(m, n, d):
    """Arrivee au point n : a moins de 6 000 (types 3, 4 : vaisseaux) ou 1 500."""
    if (0x1770 if m.w(0xD25B + 0x19 * n) in (3, 4) else 0x5DC) > d:
        F_22bb7(m, n, 0)


def F_22b64(m):
    """Un vaisseau 0-9 en vol (type >= 12) en mode 10 (AE4C) dont le point (C8AE) n'est pas au-dela
    du point courant de la liste (C684)."""
    for si in range(10):
        if m.w(TYPE + 2 * si) >= 0xC and m.w(0xAE4C + 2 * si) == 0xA \
                and m.b(0xC8AE + si) <= m.b(0xC684):
            return 1
    return 0


def F_22b9c(m):
    return 1 if m.w(0xAE4C) == 1 or F_22b64(m) else 0


def F_22a5f(m):
    """Point suivant de la liste (C684 + 1) ; apres trois tours de liste sans point valable :
    retour au premier (C684 = 0, 660D = C462). Rend 1 si un point a ete trouve."""
    import mission
    si = 0
    while si < 3:
        if mission.F_229d5(m, m.b(0xC684) + 1):
            break
        if m.b(0xC684) == 0:
            si += 1
    if si >= 3:
        m.sb(0xC684, 0)
        m.sb(0x660D, m.b(0xC462))
    return 1 if si < 3 else 0


def F_22ab4(m):
    """Objectif atteint : premier point de la liste (C462) ni a sauter ni deja visite ; au bout de la
    liste : le premier, puis le suivant valable (0x22a5f) ; ecran de droite a redessiner."""
    import mission
    mission.F_229d5(m, 0)
    while True:
        if mission.F_229d5(m, m.b(0xC684)) and not _nav_drap(m, m.b(0xC462 + m.b(0xC684)), 1):
            break
        m.sb(0xC684, m.b(0xC684) + 1)
        if m.b(0xC684) >= m.b(0xBD18) or m.b(0xC462 + m.b(0xC684)) == -1:
            break
    if m.b(0xC684) >= m.b(0xBD18) or m.b(0xC462 + m.b(0xC684)) == -1:
        mission.F_229d5(m, 0)
        F_22a5f(m)
    m.sw(0xCA46 + 2, 0)                     # (0x221a9 (1))


def F_22bb7(m, n, force):
    """Arrivee au point n. Point choisi (660D) : "Objective Reached" (ou "Already Visited"), objectif
    suivant (0x22ab4) ; sauf si un vaisseau du groupe (D3E6) attend (0x22b9c) et que le point en a un
    autre : "Wait for <classe>" (type 1 : rien si son vaisseau 0x6EA6 est en etat 1). Point d'un
    autre type que 1, pas choisi ou atteint : visite (drapeau 1) ; message radio 6 de son vaisseau
    s'il est du groupe et pas encore visite."""
    r = 0x19 * n
    t = m.w(0xD25B + r)
    c = m.w(0xD3E6)
    di = ia.F_45353(m, m.w(0xD3E6))
    autre = 1 if m.b(0x660D) != n else 0
    suite = 0
    if m.b(0x660D) == n:
        if force or not F_22b9c(m) or di == -1 or m.b(0xD25D + r) == m.w(0xD3E6):
            msg = 0x8E6 if _nav_drap(m, n, 1) else 0x8F6
            F_21bac(m, msg, m.ds, octet(m, 0x2E19), 4)
            autre = suite = 1
        elif not (t == 1 and m.b(0x6EA6 + 0x2A * c) == 1):
            nom = T.chaine_proche(m, m.w(0x49DC + 0x6F * m.w(CLASSE + 2 * di)))
            t_ = b"Wait for " + nom + b"\0"
            a = m.w(0x779) & 0xFFFF
            m.d[a:a + len(t_)] = t_
            F_21bac(m, m.w(0x779), m.ds, octet(m, 0x2E19), 4)
    if t != 1 and autre:
        if not _nav_drap(m, n, 1) and di != -1 and m.b(0xD25D + r) == m.w(0xD3E6) \
                and m.w(CLASSE + 2 * di) != 8:
            ia.F_24410(m, di, 6)
        F_227cf(m, n, 1)
    if suite:
        F_22ab4(m)


def F_22d87(m, n):
    """Point de navigation n (un par tour, C0B8 modulo BD18) : position (0x22b25), vu, arrive."""
    import mission
    j = mission.F_22b25(m, n)
    if _nav_drap(m, n, 4) and _nav_drap(m, n, 1) and m.b(0x660D) != n:
        return
    v = [ia.s32(b - a) for a, b in zip(m.vec(ia.pv(0)), m.vec(0xD263 + 0x19 * n))]
    d = ia.en_mot(m.t.longueur(v))
    F_22d18(m, n, d, j)
    if mission.F_22fc2(m, n):
        if j != -1:
            F_22d4f(m, n, d)
    elif m.b(0x689A + 0x4D * m.b(0xD25D + 0x19 * n)) >= 1:
        F_22d4f(m, n, d)


def F_24bba_logique(m, si=0):
    """Tour sans image (VOL.PRG : rattrapage) : de 0x24bba, ce qui change l'etat du jeu seulement :
    cible (0x240b1), pannes (0x2deda), points de navigation (0x22d87), et en vue du cockpit :
    alarme, distance du radar (0x230d2), suivi du point choisi (mode 5 de l'ecran de droite deja
    affiche : 0x22d87), voyant AUTO (0x21c4e), communications (0x2449b) ; fin de mission (0x249ea).
    (Un changement de mode de l'ecran de droite pendant un tour sans image n'est vu qu'au tour
    dessine suivant.)"""
    F_240b1(m)
    F_2deda(m, si)
    n = m.b(0xBD18)
    if n != 0:
        F_22d87(m, rem(m.w(0xC0B8), n))
    if m.w(0x6624) == 0:
        alarme(m)
        if ia.F_22029(m, 1) == 5:
            import mission
            mission.F_230d2(m, 1)
            if m.w(0xCA48) == 5:
                if F_22e38(m, m.b(0x660D)):
                    F_22a5f(m)
                    m.sw(0xCA46 + 2, 0)
                else:
                    F_22d87(m, m.b(0x660D))
        if ia.F_22029(m, 1) == 4 and m.w(0xCA48) == 4:   # (the radio's menu refreshed)
            import radio
            radio.F_25dc4(m)
        if rem(m.w(0xC752), 4) == 0:
            m.sb(0x8D92, F_21c4e(m, 0))
        F_2449b(m)
    F_249ea(m)


def F_24bba(m, si=0):
    """Instruments, a chaque tour de la boucle du vol (0x6ee3)."""
    F_240b1(m)
    F_2deda(m, si)
    n = m.b(0xBD18)
    if n != 0:
        F_22d87(m, rem(m.w(0xC0B8), n))
    if m.w(0x6624) == 0:
        F_23dcc(m)                       # (0x246e6)
        F_21e3e(m)
        F_24217(m)
        F_231de(m)
        F_221fa(m)
        F_24a1f(m)
        F_243cc(m)
        F_21f2b(m)
        F_21d42(m)
        F_2472c(m)
        F_2449b(m)
    F_224e6(m)
    F_249ea(m)


# --- ecran des armes (mode 1 de l'ecran 0) ---------------------------------------------------------
def F_225d3(m):
    """Ecran de gauche, mode 1 : titre (0x83F, centre), trait, arme choisie (6632 : classe +0 de
    l'arme, ou 0x770) et canon (6630 : 0x770 si -1, 0x84E si 0x80), silhouette du vaisseau du
    joueur (image 0 de [A864] en 8DE6 / 8DE8) et ses armes (image 2 (type - 0x18) + charge + 1, en
    6452 / 6454 + 4 x emplacement)."""
    di = 0xC472
    si = di + 5 * m.w(0x6632) + 1
    F_2211a(m, 0)
    T.F_7597(m, 0x9F02, m.w(0x9F3A), m.w(0x9F3C), 0x83F, 2)
    y = s16(m.w(0x9F3C) + 5)
    P.tm_ligne(m, 0x9F36, s16(m.w(0x9F3A) + 2), y, s16(m.w(0x9F3E) - 2), y, octet(m, 0x2E1C))
    a = 0x770 if m.w(0x6632) == -1 else m.w(0x49DC + 0x6F * m.w(si))
    c = m.w(0x6630)
    b = 0x770 if c == -1 else (0x84E if c == 0x80 else m.w(0x49DC + 0x6F * c))
    T.F_10990(m, T.chaine_proche(m, 0x858), a)
    T.F_10990(m, T.chaine_proche(m, 0x864), b)
    k = s8(m.b(0xBFF4))
    m.sw(0x8DE6, m.w(0x9F3A) + m.w(0x64CE + 4 * k))
    m.sw(0x8DE8, m.w(0x9F3C) + m.w(0x64D0 + 4 * k))
    P.tm_image(m, 0x9F36, m.w(0x8DE6), m.w(0x8DE8), m.l(0xA864), 0)
    si = di + 1
    n = 0
    while s8(m.b(di)) > n:
        idx = s16((m.w(si) - 0x18) * 2 + s8(m.b(si + 4)) + 1)
        e = m.w(si + 2)
        P.tm_image(m, 0x9F36, s16(m.w(0x8DE6) + m.w(0x6452 + 4 * e)),
                   s16(m.w(0x8DE8) + m.w(0x6454 + 4 * e)), m.l(0xA864), idx)
        n += 1
        si += 5


# --- cockpit au debut d'une etape (0x3ea73) -----------------------------------------------------------
def F_3e9f7(m):
    """Couleurs des voyants (B9 a BE) et du fond de la vue (indice [2E25] : bleu 8) depuis 2E00
    (TM entree 5 : registres du DAC, octets bas des mots r, v, b)."""
    c = bytes(m.d[0x2E00:0x2E06])
    for si in range(6):
        a = 0xA868 + 6 * si
        m.d[a:a + 6] = c
        _dac(m, 0xB9 + si, a)
    m.d[0x9EFC:0x9F02] = c
    m.sw(0x9F00, 8)
    _dac(m, octet(m, 0x2E25), 0x9EFC)


def _dac(m, i, a):
    for k in range(3):
        m.dac[(3 * i + k) % 768] = m.b(a + 2 * k) & 0x3F


def F_245c7(m):
    """Quatre voyants fixes (8CB2 + 2 i = 1 : image i du bloc 4 du fichier du cockpit, place
    07B8 / 07BA + 0x10 cockpit + 4 i) ; le bloc est charge puis rendu."""
    if m.l(0x75B) == 0:
        m.sl(0x75B, m.frontiere(0x72DB, s8(m.b(0x9D64)), 4, 0))
    k = s8(m.b(0xBFF4))
    for i in range(4):
        if m.w(0x8CB2 + 2 * i) == 1:
            t = (k << 4) + 4 * i
            P.tm_image(m, ECRAN, m.w(0x7B8 + t), m.w(0x7BA + t), m.l(0x75B), i)
    m.frontiere(0x70C4, 0x75B, 0)


def F_3ea73(m, v):
    """Vue v du cockpit (au debut de l'etape : v = 0, vue avant ; 4 : plein ecran, pilote
    automatique) : ecran efface (2E16), image du
    cockpit (bloc 0 du fichier [9D64] = classe + 0x11, ou image gardee en 9D66), couleurs,
    voyants, ecrans de gauche et de droite redessines, radar ; geometrie de la vue (0x87c1), son
    tampon (alloue : 0x5386)."""
    import frontieres
    if F_221c4(m):
        import cockpit
        cockpit.F_26004(m)
    if octet(m, 0x3BEE) == v:
        if m.w(0xA812) != 0:
            P.tm_remplir(m, 0xA812, octet(m, 0x2E25))
        else:
            F_5386(m)
        return
    if m.w(0xA812) != 0:                     # 0x5363 : tampon de la vue rendu
        m.frontiere(0xE101, 0xA812)
    sauve = bytes(m.d[0x9EA2:0x9EB2])
    for k, val in enumerate((0, 0, 0x13F, 0xC7)):
        m.sw(0x9EA6 + 2 * k, val)
    P.tm_remplir(m, 0xA83C, octet(m, 0x2E16))
    m.sb(0x3BEE, v)
    m.sb(0x9D64, m.b(0xBFF4) + 0x11)
    if v in (4, 6, 7):                       # plein ecran (4 : 320 x 128 en y = 24, cadre 2E06 ;
        if v == 4 and m.w(0x2E06) == 1 or v == 7:   #  6 : 320 x 200, geometrie 5 ; 7 : capsule
            k, b = (0x9D7A, 7) if v == 7 else (0x9D76, 6)   #  d'ejection, COCKPIT.VGA bloc 7,
            if m.l(k) != 0:                  #  geometrie 0 de sa table, 9EB2)
                P.tm_image(m, ECRAN, 0, 0, m.l(k), 0)
            else:
                p = m.frontiere(0x72DB, 8, b, 0)
                P.tm_image(m, ECRAN, 0, 0, p, 0)
                m.frontiere(0x10612, p)
        frontieres.F_87c1(m, {4: 4, 6: 5, 7: 0}[v])
        m.sw(0xC2, 1)
        for k, val in enumerate((0, 0, m.w(0x3BE0) - 1, m.w(0x3BE2) - 1)):
            m.sw(0xA816 + 2 * k, val)
        F_5386(m)
        m.d[0x9EA2:0x9EB2] = sauve
        return
    if v != 0:
        raise ia.NonModelise("vue %d du cockpit (0x3ea73)" % v)
    if m.l(0x9D66) != 0:
        P.tm_image(m, ECRAN, 0, 0, m.l(0x9D66), 0)
    else:
        p = m.frontiere(0x72DB, s8(m.b(0x9D64)), 0, 0)
        P.tm_image(m, ECRAN, 0, 0, p, 0)
        m.frontiere(0x10612, p)
    F_3e9f7(m)
    F_245c7(m)
    for i in range(7):                       # 0x21ccb
        m.sb(0x8CA8 + i, 0)
        m.sb(DRAPEAUX + i, 0)
    m.sw(0xCA46, 0)                          # 0x221a9 (0), (1) : ecrans a redessiner
    m.sw(0xCA48, 0)
    F_24a1f(m)
    F_23013(m)
    if m.l(0xA88C) != 0:
        raise ia.NonModelise("0x243eb")
    frontieres.F_87c1(m, 0)
    m.sw(0xC2, 1)
    for k, val in enumerate((0, 0, m.w(0x3BE0) - 1, m.w(0x3BE2) - 1)):
        m.sw(0xA816 + 2 * k, val)
    F_5386(m)
    m.d[0x9EA2:0x9EB2] = sauve


def F_5386(m):
    """Tampon de la vue alloue (0xdc35) et rempli du fond, s'il n'existe pas."""
    if m.w(0xC2) != 0 and m.w(0xA812) == 0:
        if m.frontiere(0xDC35, 0xA812, octet(m, 0x2E25), 0x20) & 0xFFFF == 0:
            raise ia.NonModelise("memoire insuffisante (0x61bd)")
