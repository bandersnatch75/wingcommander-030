#!/usr/bin/env python3
# Textes de l'original (polices, printf du jeu) sur la memoire du PC (pc.MemPC). Contexte du wctext
# courant : [0x80CC] (0xd820 le change) = address inside le DGROUP de : +0 descripteur du buffer, +2 x,
# +4 y, +6 font (pointeur lointain), +0xA colour 1, +0xB colour 2, +0xC buffer d'une string
# (0x109b2), +0xE sa over, +0x10 alignement (%P). Police : +0 hauteur, +2 / +3 couleurs 1 et 2 du
# dessin, +4 + c width du caractere c, +0x104 + c / +0x204 + c raw bas / haut de la position de
# sound dessin (lines de width raw, hauteur lines).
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
WIDTH_GLOBAL = 0x80DE     # word ajoute a x pour le test du border droit (0xd91e)


def ctx(m):
    return m.w(CTX) & 0xFFFF


def font(m):
    return m.l(ctx(m) + 6) & 0xFFFFFFFF


def F_d820(m, c):
    m.sw(CTX, c)


def F_d83e(m, y, x):
    """Position du wctext (x, y) (arguments empiles : x puis y : y d'abord inside la stack)."""
    c = ctx(m)
    m.sw(c + 2, x)
    m.sw(c + 4, y)


def _glyph(m, c, ch, haut, width, y):
    """TM.DRV entree 0 (0x4925) : dessin du caractere ch en (x du contexte, y). Couleurs du contexte
    = celles de la font : copy directe ; sinon table de recoloriage du pilote (cs:0x4819, couleurs
    1 et 2 de la font remplacees par celles du contexte le time du dessin), 0xFF transparent.
    Puis x += width, borne a x1 du descripteur."""
    pol = font(m)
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
            m.ram[d:d + width] = m.ram[src:src + width]
            src += width
    else:
        tm = (m.w(0x7A4C) & 0xFFFF) * 16          # segment de TM.DRV (pointeur [0x7A4A])
        rec = bytearray(m.ram[tm + 0x4819:tm + 0x4819 + 256])
        rec[p1] = c1
        rec[p2] = c2
        for r in range(haut):
            d = seg * 16 + ((m.w(table + 2 * (y + r)) + x) & 0xFFFF)
            for k in range(width):
                v = rec[m.ram[src + k]]
                if v != 0xFF:
                    m.ram[d + k] = v
            src += width
    x = x + width
    if x > m.w(desc + 8):
        x = m.w(desc + 8)
    m.sw(c + 2, x)


def retour(m):
    c = ctx(m)
    m.sw(c + 2, m.w((m.w(c) & 0xFFFF) + 4))


def new_line(m):
    """0xd955 : x = x0 ; y += hauteur de la font, ou defilement de la zone (0xd996, outside model)."""
    retour(m)
    c = ctx(m)
    y = m.w(c + 4) + m.fw(font(m))
    if y >= m.w((m.w(c) & 0xFFFF) + 0xA):
        raise ia.NonModelise("defilement du wctext (0xd996)")
    m.sw(c + 4, y)


def chr_(m, ch):
    """0xd8f2 : un caractere (13 : retour, 10 : line suivante). Passe a la line si x + [80DE] - 1
    exceeds x1 ; non dessine si y + hauteur exceeds y1."""
    ch &= 0xFF
    if ch == 13:
        retour(m)
        return
    if ch == 10:
        new_line(m)
        return
    pol = font(m)
    haut = m.fw(pol)
    width = m.fb(pol, 4 + ch)
    while True:
        c = ctx(m)
        desc = m.w(c) & 0xFFFF
        if s16(m.w(c + 2) + m.w(WIDTH_GLOBAL) - 1) <= m.w(desc + 8):
            break
        new_line(m)
    y = m.w(c + 4)
    if s16(y + haut) > m.w(desc + 0xA):
        return
    _glyph(m, c, ch, haut, width, y)


def string_near(m, a):
    s = bytearray()
    while m.d[a & 0xFFFF]:
        s.append(m.d[a & 0xFFFF])
        a += 1
    return bytes(s)


def string_far(m, p):
    s = bytearray()
    while m.fb(p, len(s)):
        s.append(m.fb(p, len(s)))
    return bytes(s)


def _output_buffer(m):
    def f(ch):                          # 0xd8bc : caractere ajoute au buffer [ctx + 0xE]
        c = ctx(m)
        a = m.w(c + 0xE) & 0xFFFF
        m.sw(c + 0xE, a + 1)
        m.d[a] = ch & 0xFF
        m.d[(a + 1) & 0xFFFF] = 0
    return f


def _write(m, fmt, args, output):
    """0x1074e : interprete du format (codes after % : X, Y position ; F, B couleurs 1 et 2 ; J
    alignement ; d, u entiers ; D, U longs ; x hexadecimal (majuscules) ; c caractere ; s string
    near ; S string lointaine ; P paragraph (outside model) ; other : le code lui-meme)."""
    args = list(args)

    def word():
        v = args.pop(0)
        return v if isinstance(v, bytes) else v & 0xFFFF

    def wctext(s):
        for ch in s:
            output(ch)
    i = 0
    while i < len(fmt):
        ch = fmt[i]
        i += 1
        if ch != 0x25:
            output(ch)
            continue
        k = fmt[i] if i < len(fmt) else 0
        i += 1
        c = ctx(m)
        if k == 0x58:
            m.sw(c + 2, word())
        elif k == 0x59:
            m.sw(c + 4, word())
        elif k == 0x63:
            output(word() & 0xFF)
        elif k == 0x64:
            wctext(b"%d" % s16(word()))
        elif k == 0x75:
            wctext(b"%d" % word())
        elif k == 0x78:
            wctext(b"%X" % word())
        elif k == 0x73:
            a = word()                   # (bytes : string d'un buffer local de l'original)
            wctext(a if isinstance(a, bytes) else string_near(m, a))
        elif k == 0x42:
            m.sb(c + 0xB, word())
        elif k == 0x46:
            m.sb(c + 0xA, word())
        elif k == 0x4A:
            m.sb(c + 0x10, word())
        elif k == 0x44:
            lo = word()
            wctext(b"%d" % s32((word() << 16) | lo))
        elif k == 0x55:
            lo = word()
            wctext(b"%d" % ((word() << 16) | lo))
        elif k == 0x53:
            lo = word()
            wctext(string_far(m, (word() << 16) | lo))
        elif k == 0x50:
            c = ctx(m)
            paragraph(m, (m.ds << 16) | (m.w(c + 0xC) & 0xFFFF))
        else:
            output(k)


def paragraph(m, p):
    """0xd596 / 0xd5a9 : string p (pointeur lointain) en lines coupees aux espaces before x1 du
    descripteur ; alignement [ctx + 0x10] : 0 gauche, 1 droite, 2 centre, other : justifie (outside
    model). Variables de travail de l'original : 80E2 (string), 80E6 (position), 80E8 / 80EA (begin,
    over de la line), 80EC / 80EE (x0, x1), 80F0 (alignement), 80F3 (place), 80F5 (width)."""
    c = ctx(m)
    m.sw(0x80E2, p)
    m.sw(0x80E4, p >> 16)
    m.sw(0x80E6, 0)
    m.sb(0x80F0, m.b(c + 0x10))
    desc = m.w(c) & 0xFFFF
    m.sw(0x80EE, m.w(desc + 8))
    m.sw(0x80EC, m.w(desc + 4))

    def chr__(i):
        return m.fb(p, i & 0xFFFF)

    def width(ch):
        return m.fb(font(m), 4 + ch)
    while True:
        si = m.w(0x80E6) & 0xFFFF
        m.sw(0x80E8, si)
        if chr__(si) != 0:
            while True:
                al = chr__(si)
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
            al = chr__(si)
            if al in (0, 10):
                si += 1
                m.sw(0x80EA, si)
                break
            if al == 0x20:
                m.sw(0x80EA, si)
            si += 1
            cx = (cx + width(al)) & 0xFFFF
            if cx >= (m.w(0x80EE) & 0xFFFF):
                break
        m.sw(0x80F3, m.w(0x80EE) - m.w(c + 2) + 1)
        cx = 0
        for i in range(m.w(0x80E8) & 0xFFFF, m.w(0x80EA) & 0xFFFF):
            cx = (cx + width(chr__(i))) & 0xFFFF
        m.sw(0x80F5, cx)
        al = m.b(0x80F0) & 0xFF
        place, span = m.w(0x80F3) & 0xFFFF, m.w(0x80F5) & 0xFFFF
        begin = m.w(0x80E8) & 0xFFFF
        if al == 1:
            if chr__(begin) != 0 and span <= place:
                m.sw(c + 2, m.w(0x80EE) - span + 1)
            else:
                m.sw(c + 2, m.w(0x80EC))
        elif al == 2:
            if chr__(begin) != 0 and span <= place:
                m.sw(c + 2, m.w(c + 2) + ((place - span + 1) & 0xFFFF) // 2)
        elif al != 0:
            raise ia.NonModelise("paragraph justifie (0xd72f)")
        for i in range(begin, m.w(0x80EA) & 0xFFFF):
            if chr__(i) == 0:
                break
            chr_(m, chr__(i))
        si = m.w(0x80EA) & 0xFFFF
        m.sw(0x80E6, si)
        al = chr__(si - 1)
        if al == 0:
            return
        if al != 10:
            new_line(m)
            while chr__(m.w(0x80E6)) == 0x20:
                m.sw(0x80E6, m.w(0x80E6) + 1)


def F_7597(m, c, x, y, string, align):
    """Paragraphe string (near) au contexte c en (x, y), alignement align ; +0xC et +0x10 du
    contexte rendus ensuite."""
    di, al = m.w(c + 0xC), m.b(c + 0x10)
    F_d820(m, c)
    F_d83e(m, y, x)
    m.sw(c + 0xC, string)
    m.sb(c + 0x10, align)
    paragraph(m, (m.ds << 16) | (string & 0xFFFF))
    m.sw(c + 0xC, di)
    m.sb(c + 0x10, al)


def F_10990(m, fmt, *args):
    """printf du jeu to l'scrn (caracteres par 0xd8de) ; fmt : string (bytes)."""
    _write(m, fmt, args, lambda ch: chr_(m, ch))


def F_109b2(m, fmt, *args):
    """Comme 0x10990, to le buffer du contexte (+0xC, over en +0xE)."""
    c = ctx(m)
    m.sw(c + 0xE, m.w(c + 0xC))
    _write(m, fmt, args, _output_buffer(m))


def sprintf(m, dest, fmt, *args):
    """0x2746 (printf de la bibliotheque, 0x3dcf) : formats rencontres seulement. dest None :
    buffer sur la stack de l'original, la string est rendue."""
    if fmt == b"%0ld" or fmt == b"%ld":
        s = b"%d" % s32(((args[1] & 0xFFFF) << 16) | (args[0] & 0xFFFF))
    elif fmt == b"%d":
        s = b"%d" % s16(args[0])
    else:
        raise ia.NonModelise("format %r (0x2746)" % fmt)
    if dest is None:
        return s
    m.d[dest:dest + len(s) + 1] = s + b"\0"
