#!/usr/bin/env python3
# Affichage du cockpit pendant le vol (TrainSim d'abord) : vue recopiee a l'ecran, viseur, marques
# de la cible, textes, instruments ; modele de l'original, fonction par fonction, sur la memoire du
# PC (pc.MemPC) et les pilotes graphiques (pilotes.py). Verifie par verif_pc.py (SITES : morceaux
# de l'original compares au modele dans le banc). docs/analysis.md, "Cockpit".
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import pilotes as P  # noqa: E402
import texte as T  # noqa: E402

VUE, ECRAN = 0xA812, 0x9EA2      # descripteurs : vue (232 x 81 dans le TrainSim), ecran VGA
FOND = 0x2E25


def octet(m, a):
    return m.b(a) & 0xFF


def F_53bb(m):
    """Vue recopiee a l'ecran (SUPERTM entree 3, par les segments de l'entree [3BEC] de la table des
    vues) ; vues 4 et 5 (plein ecran) : TM [0x7A5A] ; puis 0x4e82 (textes de mise au point si [BE])."""
    v = octet(m, 0x3BEE)
    if v in (4, 5):                          # plein ecran : la vue recopiee (TM [7A5A]), en y = 24
        if v == 4:                           #  pour la 4
            m.sw(ECRAN + 6, 0x18)
        P.tm_copie(m, VUE, ECRAN)
        m.sw(ECRAN + 6, 0)
    else:
        P.su_recopier(m, VUE, ECRAN, m.w(0x3BEC) & 0xFFFF)
    if m.w(0xBE):
        raise ia.NonModelise("textes de mise au point (0x4e82)")


def bande_trainsim(m):
    """0x6cd6 (TrainSim) : bande du haut de la vue remplie du fond (TM entree 17), sous les textes."""
    P.tm_rectangle(m, VUE, 10, 10, m.w(0xA81A), 0x11, octet(m, FOND))


def chaine_ds(m, a):
    return T.chaine_proche(m, a)


def F_6bae(m, x, y):
    """Score, temps et "1 UP" du TrainSim (format 0x2c7) : score [9D98] (long, suivi d'un 0)."""
    buf = T.sprintf(m, None, chaine_ds(m, 0x2C2), m.w(0x9D98), m.w(0x9D9A))   # (pile de l'original)
    T.F_10990(m, chaine_ds(m, 0x2C7), x, y, buf, x + 0x82, m.w(0x9D96), x + 0xBE)


def F_6bfa(m):
    """TrainSim, une fois par image rendue : textes (contexte 9EE6), temps - 1 et un point ; pause
    entre les vagues (C4 > 0) : texte de la vague dans le tampon du contexte."""
    if m.w(0x3077) == 0:
        return
    T.F_d820(m, 0x9EE6)
    F_6bae(m, 10, 10)
    if m.w(0xC4) > 0:                      # pause : "Wave n complete" / "Mission n complete"
        P.COMPTE["pause (6bfa)"] += 1
        buf = T.sprintf(m, None, chaine_ds(m, 0x2E8), m.w(0x9D9C), m.w(0x9D9E))
        T.F_d83e(m, int((m.w(0xA81C) + m.w(0xA818)) / 2) - 5, m.w(0xA816))
        if m.w(0x660B) != -1:
            T.F_109b2(m, chaine_ds(m, 0x2ED), m.w(0x307B) + 1, buf)
        else:
            T.F_109b2(m, chaine_ds(m, 0x314), m.w(0x3079) + 1, buf)
        return
    m.sl(0x9D98, m.l(0x9D98) + 1)
    m.sw(0x9D96, m.w(0x9D96) - 1)
    if m.w(0x9D96) <= 0:
        m.sw(0xAE, 4)


# --- viseur et marques de la cible (0x23c9e, 0x23de7) ---------------------------------------------
X_ECR, Y_ECR = 0xACC4, 0xAD44       # position des objets a l'ecran (relative au centre ; 0x8001 : non vus)
EQUIPE = 0xBE94
CLASSE = 0xBFF8


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def s8(v):
    v &= 0xFF
    return v - 0x100 if v & 0x80 else v


def cos_8b45(m, a):
    """0x8b45 : cosinus (table de 91 mots DGROUP:3C92, 256 = 1) ; a < 0 : + 360 une fois ; a >= 360 :
    indice hors table (comme l'original)."""
    a &= 0xFFFF
    if a & 0x8000:
        a = (a + 0x168) & 0xFFFF
    if a < 0x5A:
        return m.w(0x3C92 + 2 * a)
    if a < 0xB4:
        return s16(-m.w(0x3C92 + 2 * ((0x5A - (a - 0x5A)) & 0xFFFF)))
    if a < 0x10E:
        return s16(-m.w(0x3C92 + 2 * (a - 0xB4)))
    return m.w(0x3C92 + 2 * ((0x5A - (a - 0x10E)) & 0xFFFF))


def sin_8ae9(m, a):
    """0x8ae9 : sinus (meme table)."""
    a &= 0xFFFF
    if a & 0x8000:
        a = (a + 0x168) & 0xFFFF
    if a < 0x5A:
        return m.w(0x3C92 + 2 * ((0x5A - a) & 0xFFFF))
    if a < 0xB4:
        return m.w(0x3C92 + 2 * (a - 0x5A))
    if a < 0x10E:
        return s16(-m.w(0x3C92 + 2 * ((0x5A - (a - 0xB4)) & 0xFFFF)))
    return s16(-m.w(0x3C92 + 2 * (a - 0x10E)))


def son(m, *args):
    """0x8465 : un son (pilote 0xb343 : sa poignee, relevee dans le banc), si [654]."""
    if m.w(0x654) == 0:
        return 0
    return m.son()


def F_221c4(m):
    return 1 if m.w(0x8D96) > 0 else 0


def F_215d3(m):
    return 1 if m.w(0x767) < 8 else 0


# --- messages des ecrans du cockpit (8D20 : gauche, 8D2F : droite) ---------------------------------
# Fiche de 15 octets : +0 contexte de texte, +2 x, +4 y, +6 couleur, +8 couleur affichee, +A
# clignotements restants (FF : sans fin), +B texte (pointeur lointain, 0 : aucun).
def F_219d1(m, si):
    """Message si redessine ; clignote (couleur du fond 2E16 un tiers du temps : horloge 84B4 en ticks
    de 60 Hz, periodes de 40) ; a chaque retour a la couleur, un clignotement de moins (a 0 : couleur
    du fond, efface). Rend 1 si dessine dans la couleur du fond (rien en dehors de la vue du cockpit)."""
    if m.w(0x6624) != 0:
        return 1
    avant = m.w(si + 8)
    phase = (m.l(0x84B4) & 0xFFFFFFFF) // 0x28 % 3
    m.sw(si + 8, octet(m, 0x2E16) if phase == 0 else m.w(si + 6))
    if octet(m, si + 0xA) != 0xFF:
        if m.w(si + 8) == octet(m, 0x2E16) and m.w(si + 6) == avant:
            m.sb(si + 0xA, max(0, s8(m.b(si + 0xA)) - 1))
        if m.b(si + 0xA) == 0:
            m.sw(si + 8, octet(m, 0x2E16))
    di = 1 if m.w(si + 8) == octet(m, 0x2E16) else 0
    c = m.w(si)
    coul = m.b(c + 0xA)
    m.sb(c + 0xA, m.b(si + 8))
    T.F_7597(m, c, m.w(si + 2), m.w(si + 4), m.w(si + 0xB), 2)
    m.sb(c + 0xA, coul)
    return di


def F_21aa4(m, si):
    """Message si retire (efface : dessine dans la couleur du fond)."""
    m.sb(si + 0xA, 0)
    if m.l(si + 0xB) != 0:
        F_219d1(m, si)
    m.sl(si + 0xB, 0)


def F_21b11(m, si, c, x, y, off, seg, coul, n):
    """Nouveau message si (l'ancien retire) : texte seg:off au contexte c en (x, y), couleur coul,
    n clignotements."""
    if m.l(si + 0xB) != 0:
        F_21aa4(m, si)
    m.sw(si, c)
    m.sw(si + 2, x)
    m.sw(si + 4, y)
    m.sw(si + 6, coul)
    m.sw(si + 8, coul)
    m.sw(si + 0xB, off)
    m.sw(si + 0xD, seg)
    m.sb(si + 0xA, n)


def F_21b81(m, off, seg, coul, n):
    """Message de l'ecran de droite (8D2F), en bas de l'ecran (y = [9F54] - 6)."""
    F_21b11(m, 0x8D2F, 0x9F24, m.w(0x9F4E), s16(m.w(0x9F54) - 6), off, seg, coul, n)


def F_21b55(m, si):
    """Message si redessine a chaque image ; retire quand il a fini de clignoter."""
    if m.l(si + 0xB) != 0:
        di = F_219d1(m, si)
        if m.b(si + 0xA) == 0 and di:
            F_21aa4(m, si)


def F_23385(m):
    """Fin du verrouillage : 6636 = 1 s'il etait en cours ; message 77D retire ; 6638 = -1."""
    if m.w(0x6638) > -1:
        m.sw(0x6636, 1)
    si = 0x8D2F                                   # 0x21be4 -> 0x21aca
    if (m.w(si + 0xD) & 0xFFFF) == m.ds and m.w(si + 0xB) == m.w(0x77D):
        F_21aa4(m, si)
    m.sw(0x6638, -1)


def F_2334c(m, n):
    m.sw(0x6638, n)
    m.sw(0x6636, 0)
    m.sw(0x663A, ia.hasard(m, 0x167))


def F_2336a(m, n):
    if m.w(0x6638) == -1:
        F_2334c(m, n)
        return 1
    return 0


def F_233a8(m):
    if ia.F_222c0(m, 5):
        F_23385(m)
        m.sw(0x6638, -(ia.hasard(m, 0x1E) + 10))
        son(m, 0x54E, m.ds, 0, 0x7F, 0x40, 2, -1)
        return 1
    return 0


def F_21bac(m, off, seg, coul, n):
    """Message de l'ecran de droite, s'il n'y est pas deja."""
    if (m.w(0x8D3C) & 0xFFFF) != (seg & 0xFFFF) or m.w(0x8D3A) != s16(off):
        F_21b81(m, off, seg, coul, n)


def F_233f9(m, dist):
    """Verrouillage en cours : un pas (6638 - 1) ; acquis a 0 (663F) : son et message 77D."""
    if m.w(0x6638) <= 0:
        return 0
    if ia.F_222c0(m, 5):
        return 1
    m.sw(0x6638, m.w(0x6638) - 1)
    m.sw(0x663F, 1 if m.w(0x6638) == 0 else 0)
    vol = int((s16(dist * 2)) / 5)
    if m.w(0x663F):
        if not F_233a8(m):
            son(m, 0x5C6, m.ds, 0, 0x7F, vol, 2, -1)
            F_21bac(m, m.w(0x77D), m.ds, octet(m, 0x2E1A), 2)
    else:
        son(m, 0x5BE, m.ds, 0, 0x7F, vol, 2, -1)
    return 1


def F_234a7(m, o):
    """Verrouillage d'un missile sur la cible o (octet signe, -1 : aucune) : cible ennemie pres du
    centre (x^2 + y^2 <= 0xE10, produits 16 bits), arme 0x1D (missile a tete chercheuse : cible
    devant, COS_J <= -0x41) ou 0x1F ; sinon fin (0x23385)."""
    if o == 0xFF:
        F_23385(m)
        return
    o = s8(o)
    if m.w(EQUIPE + 2 * o) == m.w(EQUIPE) or octet(m, 0xD251) >= 4:
        F_23385(m)
        return
    si, di = m.w(X_ECR + 2 * o), m.w(Y_ECR + 2 * o)
    if si == -0x7FFF:
        return
    if m.w(0x6638) < -1:
        m.sw(0x6638, m.w(0x6638) + 1)
        return
    if s16(s16(si * si) + s16(di * di)) > 0xE10:
        F_23385(m)
        return
    arme = m.w(0xC473 + 5 * m.w(0x6632))
    if arme == 0x1D:
        ia.F_27ead(m, 0, o)
        if m.w(0xACC2) > -0x41:
            F_23385(m)
            return
        if not F_2336a(m, 0x12):
            F_233f9(m, si)
    elif arme == 0x1F:
        if not F_2336a(m, 0x20):
            F_233f9(m, si)
    else:
        F_23385(m)


def F_23753(m, coul, o, cadre, verrou, marge, rect):
    """Marques autour de l'objet o dans la vue (couleur coul ; coul = fond : effacement des marques
    precedentes, rect) : boite de l'objet (SUPERTM entree 2) elargie de marge ; cadre (TM 18) ou
    coins (TM 14, un sixieme des cotes + 1) ; couleur 2E1A d'un ennemi -> 2E18 s'il est de l'equipe du
    joueur ; verrou : symbole du verrouillage (image 1 du bloc [A84C]) qui tourne autour du centre
    a la distance 2 x [6638] (angle 663A += BF42 + D1AC), place gardee en 794 / 8D9C. rect : 4 mots
    (x0, y0, x1, y1 ; x0 = 0x8001 : aucune marque)."""
    loc = [0, 0, 0, 0]
    o = o & 0xFF
    os_ = s8(o)
    if coul == octet(m, FOND):
        ok = m.w(rect) != -0x7FFF
        loc = [m.w(rect + 2 * k) for k in range(4)]
        px = py = 0
    else:
        ok = o != 0xFF and m.w(X_ECR + 2 * os_) != -0x7FFF
        if ok:
            px = s16(m.w(X_ECR + 2 * os_) + m.w(0x3BE4))
            py = s16(m.w(Y_ECR + 2 * os_) + m.w(0x3BE6))
            tmp = 0xFFF0                       # (rect local de l'original : sur sa pile)
            sauve = bytes(m.d[tmp:tmp + 8])
            r = P.su_boite(m, VUE, px, py, m.l(0xC754 + 4 * os_), m.w(0xBB02 + 2 * os_),
                           m.w(0xBEB2 + 2 * os_), m.w(0xB8F6 + 2 * os_), m.w(0xB7CA + 2 * os_), tmp)
            loc = [m.w(tmp + 2 * k) for k in range(4)]
            m.d[tmp:tmp + 8] = sauve
            if r:
                loc = [loc[0] - marge, loc[1] - marge, loc[2] + marge, loc[3] + marge]
            else:
                ok = False
    if not ok:
        m.sw(rect, -0x7FFF)
        return
    if octet(m, 0x2E1A) == coul and m.w(EQUIPE + 2 * os_) == m.w(EQUIPE):
        coul = octet(m, 0x2E18)
    x0, y0, x1, y1 = (s16(v) for v in loc)
    if cadre:
        P.tm_cadre(m, VUE, x0, y0, x1, y1, coul)
    else:
        d = int((x1 - x0) / 6) + 1
        for xa, ya, xb, yb in ((x0, y0, x0 + d, y0), (x0, y1, x0 + d, y1), (x1, y0, x1 - d, y0),
                               (x1, y1, x1 - d, y1)):
            P.tm_ligne(m, VUE, xa, ya, xb, yb, coul)
        d = int((y1 - y0) / 6) + 1
        for xa, ya, xb, yb in ((x0, y0, x0, y0 + d), (x0, y1, x0, y1 - d), (x1, y0, x1, y0 + d),
                               (x1, y1, x1, y1 - d)):
            P.tm_ligne(m, VUE, xa, ya, xb, yb, coul)
    if verrou:
        if coul == octet(m, FOND):
            if m.w(0x794) != -0x7FFF:
                P.tm_effacer_image(m, VUE, m.w(0x794), m.w(0x8D9C), m.l(0xA84C), 1, octet(m, FOND))
                m.sw(0x794, -0x7FFF)
        elif m.w(0x6638) > -1:
            m.sw(0x663A, m.w(0x663A) + m.w(0xBF42) + m.w(0xD1AC))
            r = s16(2 * m.w(0x6638))
            px = s16(px + ((cos_8b45(m, m.w(0x663A)) * r) >> 8))
            py = s16(py + ((sin_8ae9(m, m.w(0x663A)) * r) >> 8))
            P.tm_image(m, VUE, px, py, m.l(0xA84C), 1)
            m.sw(0x794, px)
            m.sw(0x8D9C, py)
    if coul != octet(m, FOND):
        for k in range(4):
            m.sw(rect + 2 * k, loc[k])
    else:
        m.sw(rect, -0x7FFF)


# --- messages radio (0x26230) : texte dans la vue, cible des communications (B04) ---------------------
# Variables locales des fonctions sur la pile de l'original : ici dans le haut du DGROUP (pile de
# l'original : rien n'y est garde d'un appel a l'autre ; sur le Falcon, inutilise). Le contexte de
# texte de 0x235b0 y reste designe par [80CC] (comme l'original, sur sa pile).
LOCAUX = 0xFC00                  # 0x235b0 : contexte (0x11), cadre (0x10), texte coupe (0x52), copie
LOCAUX_RADIO = LOCAUX + 0xD0     # 0x26230 : "nom: texte" (0x5a)
CHIFFRES = 0x9772                # (TAMPON des instruments : texte du message apres les $)


def strcpy(m, dst, src):
    t = T.chaine_proche(m, src) + b"\0"
    m.d[dst:dst + len(t)] = t


def F_235b0(m, off, seg, coul):
    """Message seg:off en haut de la vue (cadre [780 + 4 k], k = cockpit BFF4 ; 0x13F - 2 x de large,
    0x3C de haut), couleur coul (2E25 : efface), coupe en lignes de (largeur / 6) caracteres (un
    retour a la ligne apres le dernier espace : place calculee comme l'original, en avant du texte
    copie) ; 70E = 70A (message affiche)."""
    c, rect, dst, src = LOCAUX, LOCAUX + 0x12, LOCAUX + 0x22, LOCAUX + 0x74
    t = T.chaine_lointaine(m, ((seg & 0xFFFF) << 16) | (off & 0xFFFF)) + b"\0"
    m.d[src:src + len(t)] = t
    m.d[dst] = 0
    m.d[rect:rect + 0x10] = bytes(m.d[m.w(0x9EE6) & 0xFFFF:(m.w(0x9EE6) & 0xFFFF) + 0x10])
    m.d[c:c + 0x11] = bytes(m.d[0x9EE6:0x9EE6 + 0x11])
    m.sw(c, rect)
    k = s8(m.b(0xBFF4))
    x, y = m.w(0x780 + 4 * k), m.w(0x782 + 4 * k)
    for j, v in enumerate((x, y, s16(0x13F - x), s16(y + 0x3C))):     # 0x2357e
        m.sw(rect + 4 + 2 * j, v)
    m.sb(c + 0xA, coul)
    m.sb(c + 0xB, 0xFF)
    n = int(s16(m.w(rect + 8) - m.w(rect + 4)) / 6)
    si, di, i, blanc = dst, src, 0, -1
    while m.d[di]:
        m.d[si] = m.d[di]
        if m.d[si] == 0x20:
            blanc = i
        if (i + 1) - int((i + 1) / n) * n == 0:
            if blanc == -1:
                si += 1
                m.d[si] = 0xA
            else:
                m.d[(si + i - blanc) & 0xFFFF] = 0xA
        di, si, i = di + 1, si + 1, i + 1
    m.d[si] = 0
    T.F_7597(m, c, x, y, dst, 2)
    m.sl(0x70E, m.l(0x70A))


def F_26004(m):
    """Fin du message radio : duree 8D96 a 0 (0x221b9), ecran du visage (mode 6 : hors modele),
    70A = 0."""
    m.sw(0x8D96, 0)
    if ia.F_22029(m, 1) == 6:
        raise ia.NonModelise("ecran du visage rendu (0x25fb7)")
    m.sl(0x70A, 0)


def F_2372e(m, fin):
    """Message 70E efface (couleur du fond de la vue) ; fin : celui en cours arrete d'abord."""
    if fin:
        F_26004(m)
    F_235b0(m, m.w(0x70E), m.w(0x710), octet(m, FOND))


def F_23ee1(m, off, seg, coul, duree):
    """Nouveau message dans la vue (l'ancien arrete et efface) : 70A, couleur 8CB0, duree 8D96."""
    if F_221c4(m):
        F_2372e(m, 1)
    m.sw(0x70A, off)
    m.sw(0x70C, seg)
    m.sw(0x8CB0, coul)
    m.sw(0x8D96, duree)


def F_258c0(p, e):
    """Parleur des textes radio : pilote nomme p (0-7 ; 9-12 : -1 si e = 1), sinon 12 (equipe 0) ou
    13 (Kilrathi)."""
    if p == -1:
        return 0xC if e == 0 else 0xD
    return p - 1 if e == 1 else p


def F_26108(m, src):
    """Texte src (proche) avec ses codes remplaces dans CHIFFRES : $C indicatif du joueur (fiche
    [C240] + 0xE), $N et $P son nom, $R son grade (table 17BE ; '.' double evite) ; autre : rien."""
    m.d[CHIFFRES] = 0
    p = m.w(0xC240) & 0xFFFF
    while True:
        q = m.d.tobytes().find(b"$", src, src + len(T.chaine_proche(m, src)))
        if q < 0:
            break
        fin = CHIFFRES + len(T.chaine_proche(m, CHIFFRES))
        m.d[fin:fin + q - src] = bytes(m.d[src:q])
        m.d[fin + q - src] = 0
        c = m.d[q + 1]
        q += 2
        if c in (0x43, 0x4E, 0x50, 0x52):
            fin = CHIFFRES + len(T.chaine_proche(m, CHIFFRES))
            a = {0x43: p + 0xE, 0x4E: p, 0x50: p, 0x52: m.w(0x17BE + 2 * m.w(p + 0x1E))}[c]
            strcpy(m, fin, a)
            if c == 0x52:
                n = len(T.chaine_proche(m, CHIFFRES))
                if m.d[CHIFFRES + n - 1] == 0x2E and m.d[q] == 0x2E:
                    m.d[CHIFFRES + n - 1] = 0
        src = q
    fin = CHIFFRES + len(T.chaine_proche(m, CHIFFRES))
    strcpy(m, fin, src)
    return CHIFFRES


def F_26230(m, k, msg):
    """Message radio msg du vaisseau k : cible des communications B04 = k, parleur (B06 : pilote
    nomme D1A2 + k ; B08 : textes 8ED6 + 0x2C B08, lus dans COMMUNIC.DAT) ; "nom: texte" (nom : indicatif
    du pilote nomme, nom 9-12 de la table ACF, ou de la classe), codes remplaces, dans la vue
    pendant (min(5, longueur / 2) + 5) x (ADC + 1) tours. Visage (AE0, ADF = 0) : hors modele."""
    m.sw(0xB04, k)
    p = s8(m.b(0xD1A2 + k))
    m.sw(0xB06, p)
    q = F_258c0(p, m.w(EQUIPE + 2 * k))
    m.sw(0xB08, q)
    if q == -1:
        return
    if m.b(0xAE0) != 0 and m.b(0xADF) == 0:
        raise ia.NonModelise("visage du message radio (0x26058)")
    t = m.l(0x8ED6 + 0x2C * q + 4 * msg)
    if 0 <= p <= 7:
        nom = m.w(0x98CA + 2 * p) + 0xE
    elif 9 <= p <= 12:
        nom = m.w(0xACF + 2 * p)
    else:
        nom = m.w(0x49DC + 0x6F * m.w(CLASSE + 2 * k))
    b = LOCAUX_RADIO
    s_ = T.chaine_proche(m, nom) + b": " + T.chaine_lointaine(m, t) + b"\0"
    m.d[b:b + len(s_)] = s_
    r = F_26108(m, b)
    n = len(T.chaine_proche(m, b))                                   # 0x610a
    duree = s16((min(5, n >> 1) + 5) * (s8(m.b(0xADC)) + 1))
    strcpy(m, 0x8DF8, r)                                              # 0x2602d
    F_23ee1(m, 0x8DF8, m.ds, octet(m, 0x2E19), duree)


def F_23c9e(m):
    """Dans la vue, apres les objets : verrouillage (0x234a7), marques de la cible des
    communications (B04, 2E19) et de la cible (C284, 2E1A ; clignotantes tant que 6638 = 0), viseur
    (image 0 du bloc [A84C] au centre), message 70A, curseur de la souris (fond sauve, TM 7)."""
    F_234a7(m, octet(m, 0xC284))
    if F_221c4(m) and m.w(0xB04) != -1:
        m.sb(0x8CF6, m.b(0xB04))
        F_23753(m, octet(m, 0x2E19), octet(m, 0x8CF6), 0, 0, 2, 0x79E)
    if m.w(0x6638) == 0:
        if m.w(0xC752) % 2 == 0:
            m.sb(0x77F, m.b(0x77F) ^ 1)
        if octet(m, 0x77F) == 1:
            F_23753(m, octet(m, 0x2E1A), octet(m, 0xC284), m.w(0x6641), 1, 1, 0x796)
    else:
        F_23753(m, octet(m, 0x2E1A), octet(m, 0xC284), m.w(0x6641), 1, 1, 0x796)
    P.tm_image(m, VUE, m.w(0x3BE4), m.w(0x3BE6), m.l(0xA84C), 0)
    m.sw(0x6634, 0)
    if m.l(0x70A) != 0:
        F_235b0(m, m.w(0x70A), m.w(0x70C), m.w(0x8CB0))
    if m.w(0xC6) == 1:
        P.tm_sauver(m, m.w(0x8501), m.l(0x84FD), m.w(0x84EE),
                    m.w(0x84F0), m.l(0x84F7), m.w(0x84FB))
        P.tm_image(m, m.w(0x8501), m.w(0x84EE), m.w(0x84F0), m.l(0x84F7), m.w(0x84FB))


def F_23de7(m):
    """Apres la recopie de la vue : fond du curseur rendu (TM 8), marques effacees (couleur du
    fond), message 70E, curseur des ecrans du cockpit (75F, a l'ecran)."""
    if m.w(0xC6) == 1:
        P.tm_restituer(m, m.w(0x8501), m.l(0x84FD), m.w(0x84EE),
                       m.w(0x84F0), m.l(0x84F7), m.w(0x84FB))
    if octet(m, 0x8CF6) != 0xFF:
        F_23753(m, octet(m, FOND), octet(m, 0x8CF6), 0, 0, 2, 0x79E)
        m.sb(0x8CF6, 0xFF)
    F_23753(m, octet(m, FOND), octet(m, 0xC284), m.w(0x6641), 1, 1, 0x796)
    if m.l(0x70E) != m.l(0x70A) and m.l(0x70E) != 0:
        F_2372e(m, 0)
    if F_215d3(m) and m.l(0x75F) != 0:
        P.tm_sauver(m, ECRAN, m.l(0x75F), m.w(0x8D3E), m.w(0x8D40),
                    m.l(0x763), m.w(0x767))
        P.tm_image(m, ECRAN, m.w(0x8D3E), m.w(0x8D40), m.l(0x763), m.w(0x767))
        m.sb(0x712, 0xFF)


def F_23dcc(m):
    """Fond sous le curseur des ecrans du cockpit rendu (0x246e6, TM 8)."""
    if F_215d3(m) and m.l(0x75F) != 0 and m.l(0x763) != 0:
        P.tm_restituer(m, ECRAN, m.l(0x75F), m.w(0x8D3E), m.w(0x8D40),
                       m.l(0x763), m.w(0x767))


def F_221e2(m):
    if F_221c4(m):
        m.sw(0x8D96, m.w(0x8D96) - 1)
        if m.w(0x8D96) <= 0:
            F_26004(m)


# --- lancement : "Get Ready" (0x3e516) ---------------------------------------------------------------
def _boite_lettre(m, c, e):
    tmp = 0xFFF0                               # (rectangle local de l'original : sur sa pile)
    sauve = bytes(m.d[tmp:tmp + 8])
    if not P.su_boite(m, VUE, 0, 0, m.l(0x9D60), c, 0, e, 0, tmp):
        raise ia.NonModelise("lettre hors de la vue (0x3e490)")
    x1 = m.w(tmp + 4)
    m.d[tmp:tmp + 8] = sauve
    return x1


def F_3e490(m, s, e):
    """Largeur du texte s (lettres A..z : images du bloc [9D60], echelle e ; espace 6 e / 256)."""
    si = 0
    for ch in s:
        if ch == 10:
            break
        if 0x41 <= ch <= 0x7A:
            si += _boite_lettre(m, ch - 0x41, e) + 1 + (s16(e * 2) >> 8)
        elif ch == 0x20:
            si += s16(e * 6) >> 8
    return s16(si)


def F_3e516(m, chaine, x, y, e):
    """Texte (chaine proche) centre en x, a l'echelle e (SUPERTM, image = lettre - 'A')."""
    s = T.chaine_proche(m, chaine)
    si = s16(x - int(F_3e490(m, s, e) / 2))
    yy = s16(y - (s16(e << 4) >> 9))
    for ch in s:
        if ch == 10:
            break
        if 0x41 <= ch <= 0x7A:
            c = ch - 0x41
            P.su_dessiner(m, VUE, si, yy, m.l(0x9D60), c, 0, e, 0)
            si = s16(si + _boite_lettre(m, c, e) + 1 + (s16(e * 2) >> 8))
        elif ch == 0x20:
            si = s16(si + (s16(e * 6) >> 8))


# --- texte centre (0x3e665 : pilote perdu, 0x3be82) --------------------------------------------------
def _lettre_3e665(ch):                     # image du caractere (A..z, '.', ','), ou None
    if 0x41 <= ch <= 0x7A:
        return ch - 0x41
    return {0x2E: 0x3A, 0x2C: 0x3B}.get(ch)


def _largeur_3e665(m, s, img):             # 0x3e5e6 : largeur de la ligne (jusqu'a \n)
    import images
    b = m.collection(img)
    si = 0
    for ch in s:
        if ch == 10:
            break
        c = _lettre_3e665(ch)
        if c is not None:                  # (0xd565 : etendue droite de l'image, + 2)
            si += images.mot(b, images.collection(b)[c], True) + 2
        elif ch == 0x20:
            si += 6
    return s16(si)


def F_3e665(m, desc, y, chaine):
    """Texte (chaine proche) en lignes de 16, centrees dans 320 x 128 (y : non lu), lettres du bloc
    [9D60] sans echelle (image = lettre - 'A' ; '.' 0x3A, ',' 0x3B ; pas = etendue droite + 2 ;
    espace 6 ; autres caracteres sautes)."""
    import images
    s = T.chaine_proche(m, chaine)
    img = m.l(0x9D60)
    b = m.collection(img)
    n = s.count(10) + 1
    di = int((0x80 - 16 * n) / 2)
    si = s16(0x140 - _largeur_3e665(m, s, img)) >> 1
    for k, ch in enumerate(s):
        c = _lettre_3e665(ch)
        if c is not None:
            P.tm_image(m, desc, si, di, img, c)
            si = s16(si + images.mot(b, images.collection(b)[c], True) + 2)
        elif ch == 0x20:
            si = s16(si + 6)
        elif ch == 10:
            si = s16(0x140 - _largeur_3e665(m, s[k + 1:], img)) >> 1
            di += 0x10


# --- lancement d'une mission de la campagne : tube (0x3c000) ------------------------------------------
def F_3c000(m, n):
    """Tube de lancement a la distance n (plus de 10) : trois morceaux de l'image [9D58] (gauche,
    centre, droite) dans la vue, a l'echelle 0x1a00 / n, autour du centre de la vue."""
    if n <= 0xA:
        return
    si = s16(int(0x1A00 / n))
    x, y = m.w(0x3BE0) >> 1, m.w(0x3BE2) >> 1
    tmp = 0xFFF0                               # (rectangle local de l'original : sur sa pile)
    sauve = bytes(m.d[tmp:tmp + 8])
    if not P.su_boite(m, VUE, x, y, m.l(0x9D58), 1, 0, si, 0, tmp):
        raise ia.NonModelise("tube hors de la vue (0x3c000)")
    x0, x1 = m.w(tmp), m.w(tmp + 4)
    m.d[tmp:tmp + 8] = sauve
    P.su_dessiner(m, VUE, s16(x0 - 1), y, m.l(0x9D58), 0, 0, si, 0)
    P.su_dessiner(m, VUE, x, y, m.l(0x9D58), 1, 0, si, 0)
    P.su_dessiner(m, VUE, x1, y, m.l(0x9D58), 2, 0, si, 0)


# --- au demarrage du jeu (0x3fd1b) ---------------------------------------------------------------
def F_3fd1b(m):
    """Contextes de texte poses au demarrage : A890 (ecran entier A83C, police 1, mise au point) et
    9EE6 (textes de la vue A812 : police 1, couleurs [2E1A] / 0xFF, tampon A8A6, centre) ; A83C =
    copie de 9EA2 (l'ecran, efface a la couleur [2E16])."""
    P.tm_remplir(m, ECRAN, octet(m, 0x2E16))
    m.d[0xA83C:0xA84C] = m.d[0x9EA2:0x9EB2]
    m.sw(0xA890, 0xA83C)
    m.sw(0xA89C, 0xA8A6)
    F_74e5(m, 0xA890, 1, octet(m, 0x2E1C), octet(m, 0x2E16))
    m.sw(0x9EE6, 0xA812)
    m.sw(0x9EF2, 0xA8A6)
    m.sb(0x9EF6, 2)
    F_74e5(m, 0x9EE6, 1, octet(m, 0x2E1A), 0xFF)


def F_e3cb(m, img):
    """Curseur de la souris (au demarrage) : image img (bloc 0 d'ARROW.VGA), tampon de sauvegarde
    (tas) a la taille de la plus grande de ses images (0xd268), image 1 au repos."""
    from images import collection
    m.sl(0x84F7, img)
    n = max(taille_image(m, k, img) for k in range(len(collection(m.collection(img)))))
    m.sl(0x84FD, m.frontiere(0x1058D, n, 0x10))
    m.sw(0x84FB, 1)


# --- chargement du cockpit (0x3f068) -------------------------------------------------------------
def taille_image(m, n, img):
    """0xd2c2 : octets d'une sauvegarde du rectangle de l'image n (largeur + 3 sous 12 pixels)."""
    from images import collection, mot
    if (img >> 16) & 0xFFFF == 0:
        raise ia.NonModelise("bloc d'images absent (0xd2c2)")
    bloc = m.collection(img)
    offs = collection(bloc)
    if n >= len(offs) or 4 * n >= mot(bloc, 4):
        raise ia.NonModelise("image hors du bloc (0xd306)")
    dr, ga, ha, ba = (mot(bloc, offs[n] + 2 * k, True) for k in range(4))
    w = (dr + ga + 1) & 0xFFFF
    if w < 0xC:
        w += 3
    return (w * ((ba + ha + 1) & 0xFFFF)) & 0xFFFFFFFF


def F_74e5(m, c, police, c1, c2):
    """Contexte de texte c : police n (bloc n du fichier 0 = FONTS.FNT, gardee en 9EB4 + 4 n),
    couleurs 1 et 2 ; contexte courant."""
    a = 0x9EB4 + 4 * police
    if m.l(a) == 0:
        m.sl(a, m.frontiere(0x72DB, 0, police, 0x10 if police == 1 else 0))
    m.sl(c + 6, m.l(a))
    m.sb(c + 0xA, c1)
    m.sb(c + 0xB, c2)
    T.F_d820(m, c)


def F_3efc2(m):
    """Ecrans de gauche (9F36, contexte 9F02, mode 1) et de droite (9F4A, 9F24, mode 3 / 5)."""
    import frontieres
    m.d[0x9F4A:0x9F5A] = m.d[0x9EA2:0x9EB2]
    m.d[0x9F36:0x9F46] = m.d[0x9F4A:0x9F5A]
    F_74e5(m, 0x9F02, 2, octet(m, 0x2E1C), octet(m, 0x2E16))
    m.sw(0x9F02, 0x9F36)
    m.sw(0x9F0E, 0xA8A6)
    frontieres.f_22048(m, 0, 1)
    m.sw(0xCA46, 0)
    F_74e5(m, 0x9F24, 2, octet(m, 0x2E1C), octet(m, 0x2E16))
    m.sw(0x9F24, 0x9F4A)
    m.sw(0x9F30, 0xA8A6)
    frontieres.f_22048(m, 1, 3 if m.w(0x3077) else 5)
    m.sw(0xCA48, 0)


def liste_images(m, liste, defaut):
    """0x3e8f0 : images d'une liste (pointeur du champ, fichier (-1 : defaut), bloc ; fin 0)
    chargees (0x72db) si le champ est nul."""
    si = liste
    while m.w(si):
        p, f, b = (m.w(si + 2 * k) & 0xFFFF for k in range(3))
        if m.l(p) == 0:
            m.sl(p, m.frontiere(0x72DB, defaut if f == 0xFFFF else f, b, 0))
            if m.l(p) == 0:
                return 0
        si += 6
    return 1


def F_3f068(m, cls):
    """Cockpit de la classe cls (fichier classe + 0x11) : images (listes 2DD0, 2DB2), table des
    vues (bloc 6), descripteurs des ecrans et des jauges, contextes de texte (polices de
    FONTS.FNT), champs des nombres (vitesses, boucliers), tampons de sauvegarde (tas) ; textes
    des communications (0x3118d)."""
    import mission
    if m.w(0x2E10) == 1:
        if octet(m, 0xBFF4) == cls & 0xFF:
            return
        raise ia.NonModelise("autre cockpit (0x3f459)")
    m.sw(0x2E10, 1)
    m.sb(0xBFF4, cls)
    m.sb(0x9D64, cls + 0x11)
    for i in range(4):                        # 0x245ab
        m.sw(0x8CB2 + 2 * i, 0)
    mission.F_21aea(m)
    for i in range(7):                        # 0x21ccb
        m.sb(0x8CA8 + i, 0)
        m.sb(0x8D8E + i, 0)
    if F_221c4(m):                            # 0x5363
        raise ia.NonModelise("fin de la cible des communications (0x26004)")
    if m.w(0xA812) != 0:
        m.frontiere(0xE101, 0xA812)
    liste_images(m, 0x2DD0, s8(m.b(0x9D64)))
    m.sw(0x9EB2, m.frontiere(0x724C, s8(m.b(0x9D64)), 6))
    m.d[0xA854:0xA864] = m.d[0x9EA2:0x9EB2]
    F_3efc2(m)
    F_74e5(m, 0x9EC4, 2, octet(m, 0x2E1C), octet(m, 0x2E16))
    m.sw(0x9EC4, 0x9EA2)
    T.F_d820(m, 0x9EC4)
    k = s8(m.b(0xBFF4))
    for champ, t in ((4, 0x46BC), (5, 0x46D0), (2, 0x46E4), (3, 0x46F8)):
        T.F_d83e(m, m.w(t + 2 + 4 * k), m.w(t + 4 * k))
        __import__("instruments").F_21838(m, champ, 0x9EC4)
    m.d[0x9F3A:0x9F42] = m.d[0x470C + 8 * k:0x470C + 8 * k + 8]
    m.d[0x9F4E:0x9F56] = m.d[0x4734 + 8 * k:0x4734 + 8 * k + 8]
    if m.l(0xA88C) != 0:
        raise ia.NonModelise("0x3f20f")
    liste_images(m, 0x2DB2, 0)
    m.sl(0x8CBE, (m.ds << 16) | m.frontiere(0x4ADF, taille_image(m, 2, m.l(0xA84C)) & 0xFFFF))
    m.sl(0x769, 0)
    di = 0
    for si in range(s8(m.b(0xC472))):
        t = m.w(0xC473 + 5 * si)
        if m.w(0x49DE + 0x6F * t) == 0xB:
            di = max(di, s16(taille_image(m, s16((t - 0x18) * 2 + 1), m.l(0xA864))))
    if di:
        m.sl(0x769, m.frontiere(0x1058D, di, 0))
    m.sl(0x75F, 0)
    if m.l(0x763) != 0:
        di = 0
        for si in range(8):
            di = max(di, s16(taille_image(m, si, m.l(0x763))))
        if di:
            m.sl(0x75F, m.frontiere(0x1058D, di, 0))
    m.sl(0x926, 0)
    di = 0
    for si in range(9):
        di = max(di, s16(taille_image(m, si, m.l(0xA864))))
    if di:
        m.sl(0x926, m.frontiere(0x1058D, di, 0))
    for i in range(10, 0, -1):               # 0x22ff2
        m.sw(0x8CC8 + 2 * i, 0)
    m.sw(0x77B, -1)
    m.frontiere(0x3118D)
    m.sb(0xADE, 0)
    m.sw(0x767, 8)
    if m.w(0x9D86) == 2 or ia.s32(m.l(0x9D88)) > 0x59D8:
        m.sb(0xAE0, 1)
    else:
        m.sb(0xAE0, 0)


# fonctions de l'original hors modele, rejouees (pc.MemPC.frontiere) : chargement d'un bloc,
# memoire rendue, tampon de la vue alloue / rendu
FRONTIERES = (0x72DB, 0x10612, 0x70C4, 0xDC35, 0xE101, 0x724C, 0x4ADF, 0x1058D, 0x3118D)

# nom : (entree, sortie, modele) : morceau de code de l'original (offsets de WC.EXE)
SITES = {
    "53bb": (0x6CBC, 0x6CC0, F_53bb),
    "bande": (0x6CD6, 0x6CF4, bande_trainsim),
    "6bfa": (0x6CB3, 0x6CB7, F_6bfa),
    "23c9e": (0x6B46, 0x6B4B, F_23c9e),
    "221e2": (0x6CAE, 0x6CB3, F_221e2),
    "23dcc": (0x6CB7, 0x6CBC, F_23dcc),
    "23de7": (0x6CC7, 0x6CCC, F_23de7),
    "d8de": (0xD8DE, None, lambda m, ch, *_: T.car(m, ch), "fonction"),
    "24bba": (0x6EE3, 0x6EE8, lambda m: __import__("instruments").F_24bba(m, m.regs["si"])),
    "3e516": (0x3E516, None, lambda m, c, x, y, e, *_: F_3e516(m, c & 0xFFFF, x, y, e), "fonction"),
    "3c000": (0x3C000, None, lambda m, n, *_: F_3c000(m, n), "fonction"),
    "3f068": (0x3F068, None, lambda m, c, *_: F_3f068(m, c), "fonction"),
    "3ea73": (0x3EA73, None, lambda m, v, *_: __import__("instruments").F_3ea73(m, v), "fonction"),
}
