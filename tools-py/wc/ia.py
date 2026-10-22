#!/usr/bin/env python3
# Modele de l'IA des vaisseaux de l'original (docs/analyse.md, "IA des vaisseaux") : fonctions de
# decision ecrites d'apres le code, sur une copie du segment des donnees (DGROUP) ; verifiees une
# a une contre l'original sur des pas reels (tools-py/wc/verif_ia.py : DGROUP entier et valeur
# rendue identiques). Les noms F_xxxxx renvoient a l'offset de la fonction dans WC.EXE.
import struct
import vol
from vol import fmul, fdiv, s32, m16, div16

# tableaux par objet (DGROUP)
POS, VIT, DROITE, HAUT, AVANT = 0xA9C2, 0xCAE2, 0xAEB6, 0xB1B6, 0xB4B6
TYPE, ETAT, CLASSE, RAYON, ECRAN_X = 0xBD1A, 0xCA56, 0xBFF8, 0xC3B0, 0xACC4
CONSIGNE, MINUTEUR, DRAPEAUX = 0xB9F6, 0xC68A, 0xC38C
VISE_TANGAGE, VISE_LACET, VISE_ROULIS = 0xC6BE, 0xC378, 0xB8E2
VEC_TMP, DIR_TMP = 0xBAF6, 0x913E        # vecteur vers la cible, direction normalisee
DIST, COS_I, COS_J = 0xCE96, 0xB854, 0xACC2
MENACE, DELAI_MENACE = 0x9E2E, 0x9E18    # par objet : menace la plus proche, delai (pas)


class Mem:
    """Copie du segment des donnees ; mots / mots longs / octets signes, vecteurs."""

    def __init__(self, d, tables):
        self.d = bytearray(d)
        self.t = tables                  # vol.Tables (WC.EXE)

    def w(self, a):
        return struct.unpack_from("<h", self.d, a & 0xFFFF)[0]

    def sw(self, a, v):
        struct.pack_into("<H", self.d, a & 0xFFFF, v & 0xFFFF)

    def l(self, a):
        return struct.unpack_from("<i", self.d, a & 0xFFFF)[0]

    def sl(self, a, v):
        struct.pack_into("<I", self.d, a & 0xFFFF, v & 0xFFFFFFFF)

    def b(self, a):
        return struct.unpack_from("<b", self.d, a & 0xFFFF)[0]

    def sb(self, a, v):
        self.d[a & 0xFFFF] = v & 0xFF

    def vec(self, a):
        return list(struct.unpack_from("<3i", self.d, a & 0xFFFF))

    def svec(self, a, v):
        struct.pack_into("<3I", self.d, a & 0xFFFF, *[c & 0xFFFFFFFF for c in v])

    # tableaux par objet
    def o(self, base, i):
        return self.w(base + 2 * i)

    def so(self, base, i, v):
        self.sw(base + 2 * i, v)


def pv(i):
    return POS + 12 * i


# --- primitives sur la memoire --------------------------------------------------------------
def v_moins(m, a, b, out):               # 0x27038 : out = b - a
    va, vb = m.vec(a), m.vec(b)
    m.svec(out, [s32(vb[k] - va[k]) for k in range(3)])


def v_plus(m, a, b, out):                # 0x26faa : out = a + b
    va, vb = m.vec(a), m.vec(b)
    m.svec(out, [s32(va[k] + vb[k]) for k in range(3)])


def v_fois(m, a, s, out):                # 0x2707f : out = a x s (fmul)
    m.svec(out, [fmul(c, s) for c in m.vec(a)])


def v_scal(m, a, b):                     # 0x273f4
    return vol.scalaire(m.vec(a), m.vec(b))


def v_long(m, a):                        # 0x8e41
    return m.t.longueur(m.vec(a))


def v_norm(m, a):                        # 0x2754f : 1 si normalise, 0 si nul
    v = m.vec(a)
    n = s32(m.t.longueur(v))
    if n == 0:
        return 0
    m.svec(a, [fdiv(c, n) for c in v])
    return 1


def v_neg(m, a):                         # 0x26f69
    m.svec(a, [s32(-c) for c in m.vec(a)])


def en_mot(x):                           # 0x26d7c : 24.8 -> entier 16 bits sature
    x = s32(x)
    if x < -0x7FFF00:
        return -0x7FFF
    if x > 0x7FFF00:
        return 0x7FFF
    return m16(x >> 8)


def signe(x):                            # 0x26e6d : -256, 0, 256 (24.8)
    return -256 if x < 0 else (256 if x > 0 else 0)


def angle180(a):                         # 0x26ea1 (reste du C : signe du dividende)
    r = a - int(a / 360) * 360
    if r < -180:
        r += 360
    if r > 180:
        r -= 360
    return r


def mini(a, b):                          # 0x70a0
    return a if a < b else b


def maxi(a, b):                          # 0x70b2
    return a if a > b else b


def hasard(m, n):                        # 0x86b6 (etat DGROUP:3BD0 / 3BD2)
    e = ((m.w(0x3BD0) & 0xFFFF) << 16) | (m.w(0x3BD2) & 0xFFFF)
    v, e = vol.hasard(e, n & 0xFFFF)
    m.sw(0x3BD0, e >> 16)
    m.sw(0x3BD2, e)
    return v


# --- perception (110B) -----------------------------------------------------------------------
def F_27de1(m, i, p):
    """Vecteur de l'objet i au point p (adresse d'un vecteur) -> VEC_TMP ; rend la distance
    (entier) moins le rayon de i."""
    v_moins(m, pv(i), p, VEC_TMP)
    return m16(en_mot(v_long(m, VEC_TMP)) - m.o(RAYON, i))


def F_27e1d(m, i, j):
    """Distance entre i et j, rayons deduits."""
    return m16(F_27de1(m, i, pv(j)) - m.o(RAYON, j))


def F_27e41(m, i, p):
    """Vers le point p : DIST = distance - 2 rayons de i (sic), DIR_TMP = direction normalisee,
    COS_I = cos(avant de i, direction) x 100 (16 bits, >> 8 arithmetique)."""
    m.sw(DIST, m16(F_27de1(m, i, p) - m.o(RAYON, i)))
    m.svec(DIR_TMP, m.vec(VEC_TMP))
    v_norm(m, DIR_TMP)
    m.sw(COS_I, m16(m16(v_scal(m, DIR_TMP, AVANT + 12 * i)) * 100) >> 8)


def F_27ead(m, i, j):
    """Perception de la cible j par i : comme 0x27e41 vers j, DIST - rayon de j, puis COS_J =
    cos(avant de j, direction de j vers i) x 100."""
    F_27e41(m, i, pv(j))
    m.sw(DIST, m16(m.w(DIST) - m.o(RAYON, j)))
    v_neg(m, DIR_TMP)
    m.sw(COS_J, m16(m16(v_scal(m, DIR_TMP, AVANT + 12 * j)) * 100) >> 8)


# --- drapeaux, etats (11E9) -------------------------------------------------------------------
def F_44df8(m, i, masque):
    return 1 if m.o(DRAPEAUX, i) & masque else 0


def F_44e25(m, i, masque):
    m.so(DRAPEAUX, i, m.o(DRAPEAUX, i) | masque)


def F_44e3f(m, i):
    m.so(DRAPEAUX, i, 0)
    m.sb(0xC854 + i, -1)
    m.so(0xBE26, i, 0)


def F_4588f(m, i, s):
    e = m.o(ETAT, i)
    if e < 7 or e < s:
        m.so(ETAT, i, s)
    if m.o(ETAT, i) == 8 and F_44df8(m, i, 1):
        m.so(ETAT, i, -1)


def F_2d1c9(m, i):
    for a in (VISE_LACET, VISE_TANGAGE, VISE_ROULIS):
        m.so(a, i, 0)


def F_44e62(m, i, j):
    """Reaction a la menace j : nouvelle menace -> angles vises remis a 0 ; mode BE26 = 3,
    drapeau 1, minuteur 0, etat -1 (0x4588f)."""
    if m.b(0xC854 + i) != j:
        m.sb(0xC854 + i, j)
        F_2d1c9(m, i)
    m.so(0xBE26, i, 3)
    F_44e25(m, i, 1)
    m.so(MINUTEUR, i, 0)
    F_4588f(m, i, -1)


# --- menaces (11E9) ---------------------------------------------------------------------------
def F_44f12(m, i, s):
    """Delai (pas) avant que s passe a moins de R = rayons + 30 de i ; 0x7FFF trop loin
    (> R + 1500), 0x7FBC sans vitesse relative, 25 / 0x7D00 si le point le plus proche au delai
    estime reste hors de R ; sinon recherche par dichotomie."""
    R = m16(m.o(RAYON, i) + m.o(RAYON, s) + 30)
    d = [s32(b - a) for a, b in zip(m.vec(pv(i)), m.vec(pv(s)))]
    L = s32(m.t.longueur(d))
    if s32((R << 8) + 0x5DC00) < L:
        return 0x7FFF
    v = [s32(b - a) for a, b in zip(m.vec(VIT + 12 * i), m.vec(VIT + 12 * s))]
    W = s32(m.t.longueur(v))
    if W == 0:
        return 0x7FBC
    T = en_mot(fdiv(L, W))
    if T >= 30:
        return T

    def proche(k):
        p = [s32(d[c] + fmul(v[c], s32(k << 8))) for c in range(3)]
        return en_mot(s32(m.t.longueur(p)))
    dist = proche(T)
    if dist > R:
        return 25 if m16(R + R) >> 4 > dist else 0x7D00
    k, trouve = 0, False
    while not trouve and k < T:
        k = m16(k + maxi(m16(T - k) >> 1, 1))
        if proche(k) <= R:
            trouve = True
    return k


def F_450f5(m, i, s):
    if m.o(MENACE, i) == s:
        return m.o(DELAI_MENACE, i)
    if s < 10 and m.o(MENACE, s) == i:
        return m.o(DELAI_MENACE, s)
    if m.o(TYPE, s) == 9 and (m.o(ECRAN_X, s) == -0x7FFF or m.o(ECRAN_X, i) == -0x7FFF):
        return 0x7FFF
    return F_44f12(m, i, s)


def F_45162(m, i):
    """Menace la plus proche (delai < 30) parmi les objets de type >= 9 sauf 11 : rangee en
    MENACE / DELAI_MENACE ; rend son numero ou -1."""
    meilleur, delai = -1, 30
    for s in range(61):
        if s == i or m.o(TYPE, s) < 9 or m.o(TYPE, s) == 11:
            continue
        t = F_450f5(m, i, s)
        if t < delai:
            delai, meilleur = t, s
    if meilleur != -1:
        m.so(MENACE, i, meilleur)
        m.so(DELAI_MENACE, i, delai)
    return meilleur


def F_45353(m, j):
    """Premier vaisseau (0-9) en vol (type >= 12 et etat != 9, ou type 1) dont la cible
    (DGROUP:C974 + 2 i) est j ; rend son numero ou -1 (aussi en DGROUP:9E14)."""
    m.sw(0x9E14, -1)
    if j == -1:
        return -1
    for s in range(10):
        t = m.o(TYPE, s)
        if (t >= 12 and m.o(ETAT, s) != 9) or t == 1:
            if m.o(0xC974, s) == j:
                m.sw(0x9E14, s)
                return s
    return m.w(0x9E14)


# --- consigne (1135) --------------------------------------------------------------------------
def F_2d09b(m, i, delta):
    m.sl(CONSIGNE + 4 * i, vol.changer_consigne(m.l(CONSIGNE + 4 * i), delta, m.o(0xAE60, i)))


def F_2d124(m, i, voulue):
    """Consigne vers la vitesse voulue (24.8), d'au plus l'acceleration de la classe (x 2 si le
    drapeau 1 est leve)."""
    a = vol.acceleration(m.t, i, m.o(CLASSE, i), m.b(0xD1A2 + i))
    d = s32(voulue - m.l(CONSIGNE + 4 * i))
    if F_44df8(m, i, 1):
        a = s32(a * 2)
    if m16(abs(m16(d))) > a:                # (valeur absolue du mot bas)
        d = fmul(signe(d), a)
    F_2d09b(m, i, d)


def F_2d1ed(m, i):
    return en_mot(m.t.longueur(m.vec(VIT + 12 * i)))


# --- vitesse voulue (11E9), virages ------------------------------------------------------------
def F_4596c(m, i):                       # consigne vers la vitesse maximale
    F_2d124(m, i, s32(m.o(0xAE60, i) << 8))


def F_458e1(m, i):                       # consigne vers 0
    F_2d124(m, i, 0)


def F_44eb2(m, i):
    m.so(0xBE26, i, m.o(0xBE26, i) - 1)
    if m.o(0xBE26, i) <= 0:
        F_44e3f(m, i)
    else:
        F_44e25(m, i, 2)


def F_44ee4(m, i):
    """Vrai si l'etat n'est pas 1 et |vitesse| <= vitesse maximale."""
    if m.o(ETAT, i) == 1:
        return 0
    return 1 if F_2d1ed(m, i) <= m.o(0xAE60, i) else 0


def F_45440(m, i):                       # vrai si les trois angles vises sont nuls
    return 1 if (m.o(VISE_ROULIS, i) | m.o(VISE_LACET, i) | m.o(VISE_TANGAGE, i)) == 0 else 0


def F_43ed8(m, i, a):
    """Virage au hasard : lacet a, lacet -a, tangage a, tangage -a."""
    r = hasard(m, 3)
    if r == 0:
        m.so(VISE_LACET, i, a)
    elif r == 1:
        m.so(VISE_LACET, i, -a)
    elif r == 2:
        m.so(VISE_TANGAGE, i, a)
    elif r == 3:
        m.so(VISE_TANGAGE, i, -a)


def F_27cc0(m, rel, out, i):             # repere de l'objet i (camera)
    v = m.vec(rel)
    m.svec(out, [vol.scalaire(v, m.vec(a + 12 * i)) for a in (DROITE, HAUT, AVANT)])


def _repere(m, i, p):
    rel = [s32(a - b) for a, b in zip(p, m.vec(pv(i)))]
    return [vol.scalaire(rel, m.vec(a + 12 * i)) for a in (DROITE, HAUT, AVANT)]


def F_43bc7(m, i, j, k, a):
    """Virage par rapport a la position de j predite a k pas, vue de i : ecart surtout
    vertical (|y| > |x|) -> lacet = a (-a si x < 0) ; sinon tangage = a (-a si y > 0)."""
    m.so(VISE_ROULIS, i, 0)
    p = [s32(c + fmul(v, s32(k << 8))) for c, v in zip(m.vec(pv(j)), m.vec(VIT + 12 * j))]
    x, y, z = _repere(m, i, p)
    if abs(y) > abs(x):
        m.so(VISE_LACET, i, -a if x < 0 else a)
    else:
        m.so(VISE_TANGAGE, i, -a if y > 0 else a)


def F_43af5(m, i, j, a):
    """Comme 0x43bc7 a un pas, axes echanges : |x| < |y| -> lacet = a (-a si x > 0) ; sinon
    tangage = a (-a si y > 0)."""
    m.so(VISE_ROULIS, i, 0)
    p = [s32(c + v) for c, v in zip(m.vec(pv(j)), m.vec(VIT + 12 * j))]
    x, y, z = _repere(m, i, p)
    if abs(x) < abs(y):
        m.so(VISE_LACET, i, -a if x > 0 else a)
    else:
        m.so(VISE_TANGAGE, i, -a if y > 0 else a)


def F_2f80d(m, i, n):                    # postcombustion (vol.postcombustion)
    o = {"i": i, "etat": m.o(ETAT, i), "minuteur": m.o(MINUTEUR, i), "vitesse": m.vec(VIT + 12 * i),
         "classe": m.o(CLASSE, i), "d1a2": m.b(0xD1A2 + i), "drapeaux_c38c": m.o(DRAPEAUX, i)}
    o = vol.postcombustion(m.t, o, n)
    m.so(ETAT, i, o["etat"])
    m.so(MINUTEUR, i, o["minuteur"])


# --- reaction, esquive, sequenceur (11DF) ------------------------------------------------------
def F_43cb3(m, i):
    """Esquive de la menace (octet C854 + i) : plus de menace -> drapeaux effaces ; delai >= 30
    -> vitesse maximale et decompte BE26 ; sinon selon les cosinus : fuir en freinant, accelerer
    ou postcombustion, puis virage (0x43ed8 si la menace arrive de face, sinon 0x43bc7)."""
    j = m.b(0xC854 + i)
    if j == -1:
        F_44e3f(m, i)
        return
    delai = F_450f5(m, i, j)
    if delai >= 30:
        F_4596c(m, i)
        F_44eb2(m, i)
        return
    F_27e41(m, i, pv(j))
    ci, cj = m.w(COS_I), m.w(COS_J)
    if ci > 75:
        if cj < -70:
            F_458e1(m, i)
        else:
            F_4596c(m, i)
    elif ci < -70 and F_44ee4(m, i):
        F_2f80d(m, i, 8)
    else:
        F_4596c(m, i)
    if F_45440(m, i):
        if m.w(COS_I) < -60 and m.w(COS_J) > 60:
            F_43ed8(m, i, 14)
        else:
            F_43bc7(m, i, j, delai >> 1, maxi(mini(m.w(COS_I), 25), 0))


def F_43db7(m, i):
    j = F_45162(m, i)
    if j != -1:
        F_44e62(m, i, j)
    if F_44df8(m, i, 1):
        F_43cb3(m, i)
    return F_44df8(m, i, 1)


def F_43e01(m, i):
    """Sequenceur : 1 si occupe (etat 9, reaction en cours, manoeuvre pas finie : octet C9B0 + i
    decompte) ; 0 quand une nouvelle decision est due (C236 + i + 1, C9B0 recharge de CA4C)."""
    if m.o(ETAT, i) == 9:
        return 1
    if m.o(TYPE, i) != 13 and F_43db7(m, i):
        return 1
    m.sb(0xC9B0 + i, m.b(0xC9B0 + i) - 1)
    if m.b(0xC9B0 + i) > 0:
        return 1
    m.sb(0xC236 + i, m.b(0xC236 + i) + 1)
    m.sb(0xC9B0 + i, m.b(0xCA4C + i))
    return 0


class NonModelise(Exception):
    """Branche de l'original pas encore modelisee (rencontree : comptee a part par verif_ia)."""


# --- hasard du runtime C, sante, interpolation ------------------------------------------------
CIBLE, EQUIPE, MANOEUVRE, PILOTE = 0xC284, 0xBE94, 0xC69E, 0xC94C
AGRESSIVITE, SITUATION = 0xBE4E, 0x31C4


def c_rand(m):
    """rand() de Turbo C (0x2276) : graine 32 bits DGROUP:87F2 (bas) / 87F4 (haut) x 0x015A4E35
    + 1 ; rend le mot haut & 0x7FFF."""
    g = ((m.w(0x87F4) & 0xFFFF) << 16) | (m.w(0x87F2) & 0xFFFF)
    g = (g * 0x015A4E35 + 1) & 0xFFFFFFFF
    m.sw(0x87F2, g)
    m.sw(0x87F4, g >> 16)
    return (g >> 16) & 0x7FFF


def pourcent(m):                         # (rand() x 100) / 0x8000
    return c_rand(m) * 100 // 0x8000


def F_4646e(m, i):
    """Sante (pourcentage) : boucliers et blindage (DGROUP:C85E + 8 i, 4 mots) ponderes par la
    classe (+0x5F, +0x61, +0x63, +0x65), plus 26 - degats (octet D22C + i) x 26 / (+0x10)."""
    if m.o(TYPE, i) < 12:
        return 100
    rec = 0x49DC + 0x6F * m.o(CLASSE, i)
    c = lambda k: struct.unpack_from("<h", m.t.d, rec + k)[0]
    s = 0
    for k, (f, champ) in enumerate(((23, 0x5F), (27, 0x61), (12, 0x63), (12, 0x65))):
        s = m16(s + div16(m16(m.w(0xC85E + 8 * i + 2 * k) * f), c(champ)))
    return m16(s + 26 - div16(m16(m.b(0xD22C + i) * 26), c(0x10)))


def F_46435(m, x0, x1, x, y0, y1):       # interpolation lineaire bornee
    if x < x0:
        return y0
    if x > x1:
        return y1
    return m16(div16(m16(m16(y1 - y0) * m16(x - x0)), m16(x1 - x0)) + y0)


# --- etats des manoeuvres (11E9) ---------------------------------------------------------------
def F_45841(m, i, man):                  # engage la manoeuvre man
    m.so(MANOEUVRE, i, man)
    m.sb(0xBEA8 + i, 0)
    m.so(0xC34E, i, 0)


def F_457fa(m, i, v):
    F_45841(m, i, -1)
    m.so(0xC364, i, v)
    m.sb(CIBLE + i, -1)


def F_457a6(m, i, mode):                 # change de mode tactique
    F_2d1c9(m, i)
    F_457fa(m, i, -1)
    m.so(0xCDE2, i, mode)


def F_45589(m, j):                       # un vaisseau de type 11 vise-t-il j ?
    for s in range(10):
        if m.o(TYPE, s) == 11 and m.b(CIBLE + s) == j:
            return 1
    return 0


def F_451dd(m, j):                       # cible absente, pas un chasseur, ou en manoeuvre 9
    if j == -1 or m.o(TYPE, j) < 12 or m.o(MANOEUVRE, j) == 9:
        return 1
    return 0


def F_45f97(m, k):
    if k == -1 or m.b(0x6EA6 + 0x2A * k) in (3, 2):
        return 1
    return 0


def F_2f637(m, i, v):
    n = m.b(0xC472 + 0x33 * i)
    for s in range(max(n, 0)):
        if m.w(0xC473 + 0x33 * i + 5 * s) == v:
            return s
    return -1


def F_46513(m, i):
    return F_2f637(m, i, 0x21)


def _ennemi_vivant(m, s, i):
    return m.o(TYPE, s) >= 12 and m.o(ETAT, s) != 9 and m.o(EQUIPE, s) != m.o(EQUIPE, i)


def F_45afa(m, i, dmax):                 # un ennemi a moins de dmax ?
    m.sw(0xCA4A, -1)
    for s in range(10):
        if _ennemi_vivant(m, s, i):
            d = F_27e1d(m, i, s)
            m.sw(DIST, d)
            if d < dmax:
                m.sw(0xCA4A, s)
                return 1
    return 0


def F_45cb9(m, j, dmax):                 # un ennemi de j le vise a moins de dmax (non signe) ?
    for s in range(10):
        if _ennemi_vivant(m, s, j) and m.b(CIBLE + s) == j:
            d = F_27e1d(m, s, j)
            m.sw(DIST, d)
            if (d & 0xFFFF) < (dmax & 0xFFFF):
                m.sw(0xCA4A, s)
                return 1
    m.sw(0xCA4A, -1)
    return 0


def F_45a56(m, i, dmax):                 # ennemi le plus proche (distance non signee < dmax)
    m.sw(DIST, 0)
    m.sw(0xCA4A, -1)
    for s in range(10):
        if _ennemi_vivant(m, s, i):
            d = F_27de1(m, s, pv(i))
            if (d & 0xFFFF) < (dmax & 0xFFFF):
                if m.w(0xCA4A) == -1 or d < m.w(DIST):
                    m.sw(0xCA4A, s)
                    m.sw(DIST, d)
    c = m.w(0xCA4A)
    if c != -1:
        F_27ead(m, i, c)
        m.sw(DIST, F_27e1d(m, i, c))
    return m.w(0xCA4A)


def F_4546b(m, a, b):                    # b est derriere a, le nez sur lui, a moins de 7 000
    F_27ead(m, a, b)
    return 1 if m.w(COS_I) < -60 and m.w(COS_J) > 85 and m.w(DIST) < 7000 else 0


def F_45500(m, j):                       # un ennemi de j le prend en chasse ?
    for s in range(10):
        if _ennemi_vivant(m, s, j) and m.b(CIBLE + s) == j and F_4546b(m, j, s):
            return s
    return -1


def F_46388(m, i):                       # la cible reste-t-elle valable ?
    c = m.b(CIBLE + i)
    if F_451dd(m, c) == 0 and m.o(EQUIPE, c) != m.o(EQUIPE, i):
        return 1
    return 0


def F_43e60(m, i):
    """Nouvelle cible : equipe 1, une fois sur deux, le joueur s'il est a moins de 5 000 et que
    personne ne le serre deja ; sinon l'ennemi le plus proche a moins de 16 000."""
    if m.o(EQUIPE, i) == 1 and pourcent(m) < 50 and not F_45cb9(m, 0, 16000) \
            and F_27e1d(m, i, 0) < 5000:
        m.sb(CIBLE + i, 0)
        return
    m.sb(CIBLE + i, F_45a56(m, i, 16000))


def F_42069(m, i):
    s = F_45500(m, i)
    if s != -1 and m.b(CIBLE + i) != s:
        m.sb(CIBLE + i, s)
    elif not F_46388(m, i):
        F_43e60(m, i)
    return m.b(CIBLE + i)


def F_420b3(m, i):
    """Choix de la cible (ordre 2) : celle du chef (DGROUP:D3E6 + 2 i, par 0x45353) si la sante
    le permet, sinon 0x42069."""
    p = F_45353(m, m.o(0xD3E6, i))
    if p == -1:
        m.sb(CIBLE + i, F_42069(m, i))
        return m.b(CIBLE + i)
    if m.o(TYPE, p) == 1 or F_45f97(m, m.o(0xD3E6, i)):
        F_42069(m, i)
        return m.b(CIBLE + i)
    h = F_4646e(m, i)
    seuil = m16(70 - 15 * maxi(mini(m.o(PILOTE, i), 4), 0))
    if h > seuil:
        m.sb(CIBLE + i, p)
        if m.o(EQUIPE, p) == m.o(EQUIPE, i):
            m.sb(CIBLE + i, -1)
        return m.b(CIBLE + i)
    if F_46388(m, i) and pourcent(m) > 3:
        F_42069(m, i)
        return m.b(CIBLE + i)
    m.sb(CIBLE + i, p)
    return m.b(CIBLE + i)


# --- choix de la manoeuvre (11DF) ---------------------------------------------------------------
def F_44541(m, i):                       # agressivite (octet BE4E + i) en 3 niveaux
    a = m.b(AGRESSIVITE + i)
    return 0 if a < 15 else (1 if a < 30 else 2)


def F_44565(m, i):                       # manoeuvre au hasard dans la liste du pilote
    p = m.w(0x3200 + 2 * m.o(PILOTE, i)) & 0xFFFF
    n = 0
    while m.d[(p + n) & 0xFFFF] != 0xFF:
        n += 1
    return m.b(p + hasard(m, n))


def F_44740(m, tab, i):
    """Ligne de table (3 octets : seuil, manoeuvre A, B) : on garde la manoeuvre en cours si
    elle est A ou B (sinon 10 % de changer si A et B < 45 ; 5 % de toute facon) ; un changement
    tire A si hasard(100) < seuil, sinon B."""
    cur = m.o(MANOEUVRE, i)
    change = cur == -1
    p0, p1, p2 = m.b(tab), m.b(tab + 1), m.b(tab + 2)
    if p1 != cur and p2 != cur:
        if pourcent(m) < 10 and p1 < 45 and p2 < 45:
            change = True
    if not change and hasard(m, 100) < 5:
        change = True
    if change:
        cur = p1 if hasard(m, 100) < p0 else p2
    return cur


def F_447f2(m, i, sit):
    tab = m16(0x3627 + m.o(PILOTE, i) * 0x51 + sit * 9 + F_44541(m, i) * 3)
    r = F_44740(m, tab, i)
    if r == 0x2D:
        return 0x1D
    if r == 0x2E:
        return F_44565(m, i)
    return r


def F_44596(m, i, sit):
    """Manoeuvre d'un pilote sans table (pilote -1, equipe != 1) selon la situation."""
    neuf = 1 if hasard(m, 100) < 3 or m.o(MANOEUVRE, i) == -1 else 0
    if F_44541(m, i) == 2:
        return 0x15
    if m.w(SITUATION + 2 * i) == sit or hasard(m, 100) < 20:
        if sit in (0, 3, 4, 7) and not neuf:
            return m.o(MANOEUVRE, i)
    niv = m.o(PILOTE, i)
    if sit == 0:
        if m.o(TYPE, m.b(CIBLE + i)) == 13:
            return 0x1D
        if pourcent(m) < m16(niv * 5 + 60):
            return 0x28
        return F_44565(m, i)
    if sit == 1:
        return 0xE
    if sit == 2:
        return 0x27
    if sit == 3:
        if F_46513(m, i) != -1 and pourcent(m) < 10:
            return 0x16
        return F_44565(m, i)
    if sit == 4:
        if hasard(m, 100) < m16(niv * 20 + 30):
            return 0x1D
        return F_44565(m, i)
    if sit == 5:
        return 0x1A
    if sit == 6:
        return 0xF if niv >= 2 else 0xD
    if sit == 7:
        return F_44565(m, i)
    if sit == 8:
        return 0x2A
    return 0xE


def F_44859(m, i, sit):
    cur = m.o(MANOEUVRE, i)
    k = m.b(0xD1A2 + i)
    if k == -1:
        if m.o(EQUIPE, i) == 1:
            r = F_447f2(m, i, sit)
        else:
            r = F_44596(m, i, sit)
    else:
        tab = m16(0x320A + k * 0x51 + sit * 9 + F_44541(m, i) * 3)
        r = F_44740(m, tab, i)
    if cur != r:
        F_45841(m, i, r)


def _octet(v):
    return ((v + 0x80) & 0xFF) - 0x80


def F_448ed(m, i, sit):
    """Agressivite (octet BE4E + i) selon la situation et la sante."""
    niv = m.o(PILOTE, i)
    base = m.b(0x37BC + niv)
    a = m.b(AGRESSIVITE + i)
    if sit in (-1, 2):
        a = _octet(a - m.b(0x37CE + niv))
    elif sit in (3, 4, 7):
        a = _octet(a + base)
    elif sit == 5:
        a = _octet(a - base)
    elif sit == 6:
        a = _octet(a + _octet(base * 2))
    elif sit == 8:
        a = _octet(div16(a, 2))
    m.sb(AGRESSIVITE + i, a)
    h = F_4646e(m, i)
    a = m.b(AGRESSIVITE + i)
    if h < 40:
        a = _octet(a + _octet(base * 2))
    elif h < 75:
        a = _octet(mini(m16(a + base), 28))
    else:
        a = _octet(mini(a, 7))
    m.sb(AGRESSIVITE + i, a)
    if sit == 6 and m.b(AGRESSIVITE + i) >= 30:
        m.sb(AGRESSIVITE + i, 29)
    if m.b(AGRESSIVITE + i) < 0:
        m.sb(AGRESSIVITE + i, 0)


def F_444c9(m, i):
    if i < 12:
        return
    if m.b(0x37BC + m.o(PILOTE, i)) == 0:
        h = 100
    else:
        h = F_4646e(m, i)
    if h < 30:
        v = 30
    elif h < 75:
        v = F_46435(m, 30, 74, h, 29, 15)
    else:
        v = F_46435(m, 75, 100, h, 14, 0)
    m.sb(AGRESSIVITE + i, v)


def F_449d4(m, i):
    """Situation tactique vis-a-vis de la cible (DGROUP:31C4 + 2 i), puis agressivite et
    manoeuvre : -1 plus de cible, 1 cible lente, 2 loin (> 8 000), 3 elle me colle (cos < -60,
    son nez sur moi, < 7 000), 4 face a face, 5 je la colle, 6 vise par un type 11, 7 compteur
    C942, 8 cible en etat 9, 0 sinon."""
    c = m.b(CIBLE + i)
    agr0 = m.b(AGRESSIVITE + i)
    sit, sans = -1, 0
    if F_45589(m, i):
        sit = 6
    elif F_451dd(m, c):
        sans = 1
    elif m.o(ETAT, c) == 9:
        sit = 8
    else:
        sit = 0
        F_27ead(m, i, c)
        if m.w(DIST) > 8000:
            sit = 2
        elif m.b(0xC942 + i) > 0:
            sit = 7
        elif m.w(COS_I) > 55 and m.w(COS_J) < -55:
            sit = 5
        elif m.w(COS_I) > 75 and m.w(COS_J) > 75:
            sit = 4
        elif m.w(COS_I) < -60 and m.w(COS_J) > 85 and m.w(DIST) < 7000:
            sit = 3
        elif m.l(CONSIGNE + 4 * c) < 0x14:
            sit = 1
    F_448ed(m, i, sit)
    if sit != -1:
        F_44859(m, i, sit)
    if sit == -1 and sans:
        if not F_45afa(m, i, 16000):
            F_457a6(m, i, -1)
        else:
            F_43e60(m, i)
        F_444c9(m, i)
    if i == m.w(0x662C) and m.o(TYPE, 0) == 12 and m.b(0xD236 + m.w(0x662C)) == -1:
        # (l'ailier designe : message radio quand il devient agressif, ou rarement quand le
        # joueur faiblit)
        if agr0 < 15 and m.b(AGRESSIVITE + i) >= 15:
            raise NonModelise("message radio (0x24410)")
        h0 = F_4646e(m, 0)
        if c_rand(m) * 1000 // 0x8000 < 4 and h0 < 35:
            raise NonModelise("message radio (0x24410)")
    m.sw(SITUATION + 2 * i, sit)
