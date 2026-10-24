#!/usr/bin/env python3
# Textes de l'original (polices, printf du jeu) sur la memoire du PC (pc.MemPC). Contexte du texte
# courant : [0x80CC] (0xd820 le change) = adresse dans le DGROUP de : +0 descripteur du tampon, +2 x,
# +4 y, +6 police (pointeur lointain), +0xA couleur 1, +0xB couleur 2, +0xC tampon d'une chaine
# (0x109b2), +0xE sa fin, +0x10 alignement (%P). Police : +0 hauteur, +2 / +3 couleurs 1 et 2 du
# dessin, +4 + c largeur du caractere c, +0x104 + c / +0x204 + c octets bas / haut de la position de
# son dessin (lignes de largeur octets, hauteur lignes).
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402

def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def s32(v):
    v &= 0xFFFFFFFF
    return v - 0x100000000 if v & 0x80000000 else v


CTX = 0x80CC
LARGEUR_GLOBALE = 0x80DE     # mot ajoute a x pour le test du bord droit (0xd91e)


def ctx(m):
    return m.w(CTX) & 0xFFFF


def police(m):
    c = ctx(m)
    return ((m.w(c + 8) & 0xFFFF) << 16) | (m.w(c + 6) & 0xFFFF)


def F_d820(m, c):
    m.sw(CTX, c)


def F_d83e(m, y, x):
    """Position du texte (x, y) (arguments empiles : x puis y : y d'abord dans la pile)."""
    c = ctx(m)
    m.sw(c + 2, x)
    m.sw(c + 4, y)


def _glyphe(m, c, ch, haut, larg, y):
    """TM.DRV entree 0 (0x4925) : dessin du caractere ch en (x du contexte, y). Couleurs du contexte
    = celles de la police : copie directe ; sinon table de recoloriage du pilote (cs:0x4819, couleurs
    1 et 2 de la police remplacees par celles du contexte le temps du dessin), 0xFF transparent.
    Puis x += largeur, borne a x1 du descripteur."""
    pol = police(m)
    desc = m.w(c) & 0xFFFF
    seg = m.w(desc) & 0xFFFF
    table = m.w(desc + 2) & 0xFFFF
    off = m.fb(pol, 0x104 + ch) | (m.fb(pol, 0x204 + ch) << 8)
    src = m.lin(pol) - (pol & 0xFFFF) + (((pol & 0xFFFF) + off) & 0xFFFF)
    c1, c2 = m.b(c + 0xA) & 0xFF, m.b(c + 0xB) & 0xFF
    p1, p2 = m.fb(pol, 2), m.fb(pol, 3)
    x = m.w(c + 2)
    if (c1, c2) == (p1, p2):
        for r in range(haut):
            d = seg * 16 + ((m.w(table + 2 * (y + r)) + x) & 0xFFFF)
            m.ram[d:d + larg] = m.ram[src:src + larg]
            src += larg
    else:
        tm = (m.w(0x7A4C) & 0xFFFF) * 16          # segment de TM.DRV (pointeur [0x7A4A])
        rec = bytearray(m.ram[tm + 0x4819:tm + 0x4819 + 256])
        rec[p1] = c1
        rec[p2] = c2
        for r in range(haut):
            d = seg * 16 + ((m.w(table + 2 * (y + r)) + x) & 0xFFFF)
            for k in range(larg):
                v = rec[m.ram[src + k]]
                if v != 0xFF:
                    m.ram[d + k] = v
            src += larg
    x = x + larg
    if x > m.w(desc + 8):
        x = m.w(desc + 8)
    m.sw(c + 2, x)


def retour(m):
    c = ctx(m)
    m.sw(c + 2, m.w((m.w(c) & 0xFFFF) + 4))


def nouvelle_ligne(m):
    """0xd955 : x = x0 ; y += hauteur de la police, ou defilement de la zone (0xd996, hors modele)."""
    retour(m)
    c = ctx(m)
    y = m.w(c + 4) + m.fw(police(m))
    if y >= m.w((m.w(c) & 0xFFFF) + 0xA):
        raise ia.NonModelise("defilement du texte (0xd996)")
    m.sw(c + 4, y)


def car(m, ch):
    """0xd8f2 : un caractere (13 : retour, 10 : ligne suivante). Passe a la ligne si x + [80DE] - 1
    depasse x1 ; non dessine si y + hauteur depasse y1."""
    ch &= 0xFF
    if ch == 13:
        retour(m)
        return
    if ch == 10:
        nouvelle_ligne(m)
        return
    pol = police(m)
    haut = m.fw(pol)
    larg = m.fb(pol, 4 + ch)
    while True:
        c = ctx(m)
        desc = m.w(c) & 0xFFFF
        if s16(m.w(c + 2) + m.w(LARGEUR_GLOBALE) - 1) <= m.w(desc + 8):
            break
        nouvelle_ligne(m)
    y = m.w(c + 4)
    if s16(y + haut) > m.w(desc + 0xA):
        return
    _glyphe(m, c, ch, haut, larg, y)


def chaine_proche(m, a):
    s = bytearray()
    while m.d[a & 0xFFFF]:
        s.append(m.d[a & 0xFFFF])
        a += 1
    return bytes(s)


def chaine_lointaine(m, p):
    s = bytearray()
    while m.fb(p, len(s)):
        s.append(m.fb(p, len(s)))
    return bytes(s)


def _sortie_tampon(m):
    def f(ch):                          # 0xd8bc : caractere ajoute au tampon [ctx + 0xE]
        c = ctx(m)
        a = m.w(c + 0xE) & 0xFFFF
        m.sw(c + 0xE, a + 1)
        m.d[a] = ch & 0xFF
        m.d[(a + 1) & 0xFFFF] = 0
    return f


def _ecrire(m, fmt, args, sortie):
    """0x1074e : interprete du format (codes apres % : X, Y position ; F, B couleurs 1 et 2 ; J
    alignement ; d, u entiers ; D, U longs ; x hexadecimal (majuscules) ; c caractere ; s chaine
    proche ; S chaine lointaine ; P paragraphe (hors modele) ; autre : le code lui-meme)."""
    args = list(args)

    def mot():
        v = args.pop(0)
        return v if isinstance(v, bytes) else v & 0xFFFF

    def texte(s):
        for ch in s:
            sortie(ch)
    i = 0
    while i < len(fmt):
        ch = fmt[i]
        i += 1
        if ch != 0x25:
            sortie(ch)
            continue
        k = fmt[i] if i < len(fmt) else 0
        i += 1
        c = ctx(m)
        if k == 0x58:
            m.sw(c + 2, mot())
        elif k == 0x59:
            m.sw(c + 4, mot())
        elif k == 0x63:
            sortie(mot() & 0xFF)
        elif k == 0x64:
            texte(b"%d" % s16(mot()))
        elif k == 0x75:
            texte(b"%d" % mot())
        elif k == 0x78:
            texte(b"%X" % mot())
        elif k == 0x73:
            a = mot()                   # (bytes : chaine d'un tampon local de l'original)
            texte(a if isinstance(a, bytes) else chaine_proche(m, a))
        elif k == 0x42:
            m.sb(c + 0xB, mot())
        elif k == 0x46:
            m.sb(c + 0xA, mot())
        elif k == 0x4A:
            m.sb(c + 0x10, mot())
        elif k == 0x44:
            lo = mot()
            texte(b"%d" % s32((mot() << 16) | lo))
        elif k == 0x55:
            lo = mot()
            texte(b"%d" % ((mot() << 16) | lo))
        elif k == 0x53:
            lo = mot()
            texte(chaine_lointaine(m, (mot() << 16) | lo))
        elif k == 0x50:
            c = ctx(m)
            paragraphe(m, (m.ds << 16) | (m.w(c + 0xC) & 0xFFFF))
        else:
            sortie(k)


def paragraphe(m, p):
    """0xd596 / 0xd5a9 : chaine p (pointeur lointain) en lignes coupees aux espaces avant x1 du
    descripteur ; alignement [ctx + 0x10] : 0 gauche, 1 droite, 2 centre, autre : justifie (hors
    modele). Variables de travail de l'original : 80E2 (chaine), 80E6 (position), 80E8 / 80EA (debut,
    fin de la ligne), 80EC / 80EE (x0, x1), 80F0 (alignement), 80F3 (place), 80F5 (largeur)."""
    c = ctx(m)
    m.sw(0x80E2, p)
    m.sw(0x80E4, p >> 16)
    m.sw(0x80E6, 0)
    m.sb(0x80F0, m.b(c + 0x10))
    desc = m.w(c) & 0xFFFF
    m.sw(0x80EE, m.w(desc + 8))
    m.sw(0x80EC, m.w(desc + 4))

    def car_(i):
        return m.fb(p, i & 0xFFFF)

    def larg(ch):
        return m.fb(police(m), 4 + ch)
    while True:
        si = m.w(0x80E6) & 0xFFFF
        m.sw(0x80E8, si)
        if car_(si) != 0:
            while True:
                al = car_(si)
                si += 1
                if al in (0, 10):
                    break
                if al == 0x20:
                    si -= 1
                    break
        m.sw(0x80EA, si)
        cx = m.w(c + 2) & 0xFFFF
        si = m.w(0x80E6) & 0xFFFF
        while True:
            al = car_(si)
            if al in (0, 10):
                si += 1
                m.sw(0x80EA, si)
                break
            if al == 0x20:
                m.sw(0x80EA, si)
            si += 1
            cx = (cx + larg(al)) & 0xFFFF
            if cx >= (m.w(0x80EE) & 0xFFFF):
                break
        m.sw(0x80F3, m.w(0x80EE) - m.w(c + 2) + 1)
        cx = 0
        for i in range(m.w(0x80E8) & 0xFFFF, m.w(0x80EA) & 0xFFFF):
            cx = (cx + larg(car_(i))) & 0xFFFF
        m.sw(0x80F5, cx)
        al = m.b(0x80F0) & 0xFF
        place, largeur = m.w(0x80F3) & 0xFFFF, m.w(0x80F5) & 0xFFFF
        debut = m.w(0x80E8) & 0xFFFF
        if al == 1:
            if car_(debut) != 0 and largeur <= place:
                m.sw(c + 2, m.w(0x80EE) - largeur + 1)
            else:
                m.sw(c + 2, m.w(0x80EC))
        elif al == 2:
            if car_(debut) != 0 and largeur <= place:
                m.sw(c + 2, m.w(c + 2) + ((place - largeur + 1) & 0xFFFF) // 2)
        elif al != 0:
            raise ia.NonModelise("paragraphe justifie (0xd72f)")
        for i in range(debut, m.w(0x80EA) & 0xFFFF):
            if car_(i) == 0:
                break
            car(m, car_(i))
        si = m.w(0x80EA) & 0xFFFF
        m.sw(0x80E6, si)
        al = car_(si - 1)
        if al == 0:
            return
        if al != 10:
            nouvelle_ligne(m)
            while car_(m.w(0x80E6)) == 0x20:
                m.sw(0x80E6, m.w(0x80E6) + 1)


def F_7597(m, c, x, y, chaine, align):
    """Paragraphe chaine (proche) au contexte c en (x, y), alignement align ; +0xC et +0x10 du
    contexte rendus ensuite."""
    di, al = m.w(c + 0xC), m.b(c + 0x10)
    F_d820(m, c)
    F_d83e(m, y, x)
    m.sw(c + 0xC, chaine)
    m.sb(c + 0x10, align)
    paragraphe(m, (m.ds << 16) | (chaine & 0xFFFF))
    m.sw(c + 0xC, di)
    m.sb(c + 0x10, al)


def F_10990(m, fmt, *args):
    """printf du jeu vers l'ecran (caracteres par 0xd8de) ; fmt : chaine (bytes)."""
    _ecrire(m, fmt, args, lambda ch: car(m, ch))


def F_109b2(m, fmt, *args):
    """Comme 0x10990, vers le tampon du contexte (+0xC, fin en +0xE)."""
    c = ctx(m)
    m.sw(c + 0xE, m.w(c + 0xC))
    _ecrire(m, fmt, args, _sortie_tampon(m))


def sprintf(m, dest, fmt, *args):
    """0x2746 (printf de la bibliotheque, 0x3dcf) : formats rencontres seulement. dest None :
    tampon sur la pile de l'original, la chaine est rendue."""
    if fmt == b"%0ld" or fmt == b"%ld":
        s = b"%d" % s32(((args[1] & 0xFFFF) << 16) | (args[0] & 0xFFFF))
    elif fmt == b"%d":
        s = b"%d" % s16(args[0])
    else:
        raise ia.NonModelise("format %r (0x2746)" % fmt)
    if dest is None:
        return s
    m.d[dest:dest + len(s) + 1] = s + b"\0"
