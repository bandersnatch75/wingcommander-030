#!/usr/bin/env python3
# Briefing minimal d'une mission de la campagne : les repliques de BRIEFING.000 en sous-titres, sans
# les scenes (salle, plan, visages animes). Sous-titre comme l'original (verifie au pixel pres sur
# les 24 repliques de la mission 1 : verif_briefing.py) : police 0 de FONTS.FNT, paragraphe centre
# en y = 160 sur toute la largeur, couleur du parleur (table 2E34), codes remplaces (0x355e4).
# BRIEFING.000 : bloc 4 x serie + numero ; en tete, 10 decalages (mots longs) : repliques et textes
# du briefing, du debriefing, puis des conversations du bar. Replique (13 octets) : scene (0 titre,
# 1-5 salle, plan..., 20 commandant, 21 ailier, 29 joueur ; 254 : fin), parleur (couleur), ?, duree,
# decalages du nom, du texte, de la phonetique (mouvement des levres), de l'animation.
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import mission  # noqa: E402
import pilotes as P  # noqa: E402
import texte as T  # noqa: E402

FICHIER = "BRIEFING.000"
COULEURS = 0x2E34                # couleur du parleur (mots)
CHIFFRES = 0x9772                # texte apres les codes
LOCAUX = 0xFC00                  # contexte (0x11) et descripteur (0x10) du sous-titre (cockpit.LOCAUX)
Y_SOUS_TITRE = 160
FIN = 254


def repliques(serie, numero):
    """Repliques du briefing de la mission : (scene, parleur, c, duree, texte, phonetique)."""
    b = mission.bloc(FICHIER, 4 * serie + numero)
    offs = struct.unpack_from("<10I", b, 0)
    rec, txt = b[offs[0]:offs[1]], b[offs[1]:offs[2]]

    def s(o):
        return txt[o:txt.index(b"\0", o)]
    out = []
    for k in range(0, len(rec) - 12, 13):
        a, p, c, d, o1, o2, o3, o4 = struct.unpack_from("<BBBH4H", rec, k)
        out.append((a, p, c, d, s(o2), s(o3)))
        if a == FIN:
            break
    return out


def duree(r):
    """Duree d'une replique en ticks de 60 Hz (approchee : l'original attend la fin de l'animation
    du visage et le chargement des scenes ; mesure : environ la duree du fichier, ou 2 ticks par
    lettre de la phonetique)."""
    return max(r[3], 2 * len(r[5]))


def _strcat(m, t):
    n = len(T.chaine_proche(m, CHIFFRES))
    m.d[CHIFFRES + n:CHIFFRES + n + len(t) + 1] = t + b"\0"


def _dec(v, larg=0):
    return b"%0*d" % (larg, v) if larg else b"%d" % v


def F_355e4(m, src):
    """Texte src (octets) avec ses codes remplaces dans CHIFFRES : $C indicatif du joueur ([C240] +
    0xE), $N / $P son nom, $R son grade (17BE ; '.' double evite), $S nom de la serie (9574), $T heure
    ([9556] : octets heure, minutes : %02d:%02d), $D date ([9558] : jour, annee : %03d.%03d de l'annee
    puis du jour), $E (12E8, 12E6), $K / $L (9E12, 9E16 : %d) ; A, W : hors modele ; autre : rien."""
    m.d[CHIFFRES] = 0
    p = m.w(0xC240) & 0xFFFF
    i = 0
    while True:
        q = src.find(b"$", i)
        if q < 0:
            break
        _strcat(m, src[i:q])
        c = src[q + 1] if q + 1 < len(src) else 0
        i = q + 2
        if c == 0x43:
            _strcat(m, T.chaine_proche(m, p + 0xE))
        elif c in (0x4E, 0x50):
            _strcat(m, T.chaine_proche(m, p))
        elif c == 0x52:
            _strcat(m, T.chaine_proche(m, m.w(0x17BE + 2 * m.w(p + 0x1E))))
            n = len(T.chaine_proche(m, CHIFFRES))
            if m.d[CHIFFRES + n - 1] == 0x2E and i < len(src) and src[i] == 0x2E:
                m.d[CHIFFRES + n - 1] = 0
        elif c == 0x53:
            _strcat(m, T.chaine_proche(m, 0x9574))
        elif c == 0x54:
            a = m.w(0x9556) & 0xFFFF
            _strcat(m, _dec(m.b(a), 2) + b":" + _dec(m.b(a + 1), 2))
        elif c == 0x44:
            a = m.w(0x9558) & 0xFFFF
            _strcat(m, _dec(m.w(a + 2), 3) + b"." + _dec(m.w(a), 3))
        elif c == 0x45:
            _strcat(m, _dec(m.w(0x12E8), 3) + b"." + _dec(m.w(0x12E6), 3))
        elif c == 0x4B:
            _strcat(m, _dec(m.w(0x9E12)))
        elif c == 0x4C:
            _strcat(m, _dec(m.w(0x9E16)))
        elif c in (0x41, 0x57):
            raise ia.NonModelise("code $%c du briefing (0x355e4)" % c)
    _strcat(m, src[i:])
    return CHIFFRES


SCENE = 0x9ED6                   # descripteur du tampon de la scene
TABLE_SCENE = 0x830C + 2 * 24    # (Falcon : lignes 24 a 151 de l'ecran, TABLE_VGA de monde.py)


def debut(m):
    """Ecran efface (noir) avant la premiere replique ; sur le Falcon, tampon de la scene = l'ecran a
    partir de la ligne 24 (l'original : tampon hors ecran recopie en y = 24) ; images de la salle."""
    P.tm_remplir(m, 0x9EA2, 0)
    for k, v in enumerate((0xA000, TABLE_SCENE, 0, 0, 319, 127, 0, 0xA000)):
        m.sw(SCENE + 2 * k, v)
    charger_images(m)


def sous_titre(m, r):
    """Replique r : zone du sous-titre (y 160 a 199) effacee, texte centre (police 0, couleur du
    parleur [2E34 + 2 p]). Contexte et descripteur dans LOCAUX (copies de 9EE6 et de l'ecran 9EA2) ;
    police 0 chargee une fois, gardee en 9EB4 (comme 0x74e5)."""
    c, desc = LOCAUX, LOCAUX + 0x12
    m.d[desc:desc + 0x10] = bytes(m.d[0x9EA2:0x9EB2])
    for k, v in enumerate((0, Y_SOUS_TITRE, 319, 199)):
        m.sw(desc + 4 + 2 * k, v)
    P.tm_remplir(m, desc, 0)
    m.d[c:c + 0x11] = bytes(m.d[0x9EE6:0x9EE6 + 0x11])
    m.sw(c, desc)
    if m.l(0x9EB4) == 0:
        m.sl(0x9EB4, m.frontiere(0x72DB, 0, 0, 0))
    m.sl(c + 6, m.l(0x9EB4))
    m.sb(c + 0xA, m.w(COULEURS + 2 * r[1]))
    F_355e4(m, r[4])
    T.F_7597(m, c, 0, Y_SOUS_TITRE, CHIFFRES, 2)


# --- scenes (premiere image de chacune ; les animations ne sont pas faites) -------------------------
# Tampon de la scene : descripteur (320 x 128 ; l'original : 9ED6, hors ecran, recopie en y = 24) ;
# images : [988C] BRIEFING.VGA bloc 0 (fonds), [975A] bloc 1 (ecran mural), [987E] bloc 4 (corps du
# public), [9872] bloc 5 (tetes), [9888] bloc 2 (commandant devant l'ecran) ; fichier 4 = BRIEFING.VGA.
# Public : 8 fiches de 16 octets en 136E (x, y du corps, x, y de la tete, echelle, presence 1378,
# image de la tete 1379, nombre d'images 137A, table des images par trame [137B]) ; par trame f :
# angle de la tete 14E8 + 0x18 p + 2 f, decalages 1428 / 1488 + 0xC p + f (octets).
FICH_BRIEFING = 4
FICH_COCKPIT = 8                 # COCKPIT.VGA (bloc 2 : cadre du plan de navigation)
IMAGES = ((0x988C, 0), (0x975A, 1), (0x987E, 4), (0x9872, 5))


def charger_images(m):
    """Images de la salle (0x33310 : debut du briefing ; 0x10:0x23b = chargement d'un bloc)."""
    for a, bloc in IMAGES:
        if m.l(a) == 0:
            m.sl(a, m.frontiere(0x72DB, FICH_BRIEFING, bloc, 0))


def F_35151(m, D, p, f, v):
    """Pilote p du public, trame f : tete (SUPERTM, image [1379] (+ v si v < [137A]), angle, echelle
    [1376]) puis corps (image f, sans angle) ; rien si absent (1378 = 0)."""
    a = 0x136E + 16 * p
    if m.b(a + 0xA) == 0:
        return
    di = m.b(a + 0xB)
    if m.b(a + 0xC) > v:
        di += v
    ech = m.w(a + 8)
    angle = m.w(0x14E8 + 0x18 * p + 2 * f)
    x = ia.m16(m.w(a + 4) + m.b(0x1428 + 0xC * p + f))
    y = ia.m16(m.w(a + 6) + m.b(0x1488 + 0xC * p + f))
    P.su_dessiner(m, D, x, y, m.l(0x9872), di, angle, ech, 0)
    P.su_dessiner(m, D, m.w(a), ia.m16(m.w(a + 2) + 0xA), m.l(0x987E), f, 0, ech, 0)


def _salle(m, D, mural, v):
    for a, bloc in IMAGES[2:]:                   # (public rendu par une scene du commandant : recharge)
        if m.l(a) == 0:
            m.sl(a, m.frontiere(0x72DB, FICH_BRIEFING, bloc, 0))
    P.tm_image(m, D, 0, 0, m.l(0x988C), 0)
    P.tm_image(m, D, 0xF1, 0x3C, m.l(0x975A), mural)
    P.tm_image(m, D, 0xF1, 0x40, m.l(0x975A), 0x16)
    for p in range(8):
        F_35151(m, D, p, 0, v(p))


def _commandant(m, D, image):
    """Commandant devant l'ecran (bloc 2 de BRIEFING.VGA, charge pour la scene) : fonds 1 et 2 (x -0x60
    et 0xE0), commandant en (0xF0, 0x7F), fond 3 en (0xFC, 0x7F)."""
    for a in (0x9888, 0x987E, 0x9872):           # (images rendues : 0x10:0x24)
        if m.l(a):
            m.frontiere(0x70C4, a, 0)
            m.sl(a, 0)
    m.sl(0x9888, m.frontiere(0x72DB, FICH_BRIEFING, 2, 0))
    P.tm_image(m, D, -0x60, 0, m.l(0x988C), 1)
    P.tm_image(m, D, 0xE0, 0, m.l(0x988C), 2)
    P.tm_image(m, D, 0xF0, 0x7F, m.l(0x9888), image)
    P.tm_image(m, D, 0xFC, 0x7F, m.l(0x988C), 3)


FICH_VISAGES = 6                         # TALKING.VGA
# 0x357c2 : fond des gros plans selon [1659] (0 -> 4, 1 -> 5... ; -1 (5-7, au-dela de 13) : rempli de
# 2E16 ; 2, 8 : effet de zoom (0x4c0:0x2a), hors modele)
FONDS_VISAGE = {0: 4, 1: 5, 3: 1, 4: 2, 5: -1, 6: -1, 7: -1, 9: 2, 10: 0, 11: 1, 12: 0, 13: 1}


def _visage(m, D, si):
    """Gros plan du parleur si (scene 20 + si : 0x357c2 puis 0x35b0c(-1, -1)) : fond [165D] (image de
    [988C]), visage (TALKING.VGA bloc si, image 0) ; yeux et bouche (positions 12EA + 8 si) : par
    l'animation, pas sur la premiere image ; avant-plans [9AE0] (1659 = 5 : image 10 ; 6 : 10 et 11)."""
    c = m.w(0x1659)
    if c in (2, 8):
        raise ia.NonModelise("fond %d d'un gros plan (0x357c2 : zoom)" % c)
    m.sw(0x165D, FONDS_VISAGE.get(c, -1))
    if m.w(0x165B) != si and m.l(0x9888):
        m.frontiere(0x70C4, 0x9888, 0)
        m.sl(0x9888, 0)
    if m.l(0x9888) == 0:
        m.sl(0x9888, m.frontiere(0x72DB, FICH_VISAGES, si, 0))
    m.sw(0x165B, si)
    if m.l(0x9890) == 0:
        m.sl(0x9890, m.frontiere(0x72DB, FICH_VISAGES, 0xB, 0))
    for k, a in enumerate((0x98A4, 0x98A6, 0x98A0, 0x98A2)):
        m.sw(a, m.w(0x12EA + 8 * si + 2 * k))
    if m.w(0x165F) == 1 or m.w(0x1661) != 0:
        raise ia.NonModelise("gros plan avec effet ou accessoire (0x35b0c)")
    t = m.w(0x9770)
    if t == 3:
        P.tm_remplir(m, D, m.b(0x2E25) & 0xFF)
    elif not 0 <= t <= 5:
        P.tm_remplir(m, D, m.b(0x2E16) & 0xFF)
    elif m.w(0x165D) != -1:
        P.tm_image(m, D, 0, 0, m.l(0x988C), m.w(0x165D))
    else:
        P.tm_remplir(m, D, m.b(0x2E16) & 0xFF)
    P.tm_image(m, D, 0, 0, m.l(0x9888), 0)
    if c in (5, 6):
        if c == 6:
            P.tm_image(m, D, 0, 0, m.l(0x9AE0), 0xA)
        P.tm_image(m, D, 0, 0, m.l(0x9AE0), 0xB if c == 6 else 0xA)


def scene(m, D, s, c=0xFE):
    """Premiere image de la scene s au tampon D (c : 3e octet de la replique, garde en 1659 sauf FE) :
    0 salle et ecran mural (0x33c57, trame 0), 1 salle (0x33da0), 5 fin (0x33e5e, trame 0) ; 2 et 3
    commandant devant l'ecran (0x35061 ; 0x34037 : image [15FA] de son animation) ; 20 a 30 gros plan
    du parleur s - 20 (0x357c2). Autres scenes (4 : plan de navigation) : hors modele."""
    if c != 0xFE:
        m.sw(0x1659, c - 256 if c > 127 else c)
    if 20 <= s <= 30:
        _visage(m, D, s - 20)
    elif s == 0:
        _salle(m, D, 0, lambda p: m.b(m.w(0x137B + 16 * p) & 0xFFFF))
    elif s == 1:
        _salle(m, D, 0x15, lambda p: 0)
    elif s == 5:
        _salle(m, D, 0, lambda p: 0)
    elif s == 2:
        _commandant(m, D, 0)
        m.frontiere(0x70C4, 0x9888, 0)           # (rendu apres l'image : 0x35061)
        m.sl(0x9888, 0)
    elif s == 3:
        _commandant(m, D, m.b(0x15FA))
    else:
        raise ia.NonModelise("scene %d du briefing" % s)


TABLE_PLAN = 0x830C + 2 * 4     # (Falcon : plan a l'ecran a partir de la ligne 4)


def preparer(m, serie, numero):
    """Avant le briefing (comme l'original au debut du briefing) : donnees de la mission (0x3601a) et
    points de navigation (0x31c3e), que le plan montre."""
    mission.F_3601a(m, serie, numero)
    mission.F_31c3e(m)


def plan(m):
    """Scene 4 (0x3633b, 0x32c84) : zone de la scene effacee (2E16), point choisi 660D = [1659], plan
    de navigation (carte.F_32a62 : cadre COCKPIT.VGA bloc 2 en [117C], positions des points de
    vaisseau 0x22b25) dans un tampon de 260 x 156 que l'original recopie a l'ecran en y = 4 ; sur le
    Falcon, ce tampon est l'ecran a partir de la ligne 4 (puis le descripteur de la scene est rendu ;
    police 2 rendue : 0x7550)."""
    import carte
    P.tm_remplir(m, SCENE, m.b(0x2E16) & 0xFF)
    m.sb(0x660D, m.w(0x1659))
    sauve = bytes(m.d[SCENE:SCENE + 0x10])
    m.sl(0x117C, m.frontiere(0x72DB, FICH_COCKPIT, 2, 0))
    for k, v in enumerate((0xA000, TABLE_PLAN, 0, 0, 0x103, 0x9B, 0, 0xA000)):
        m.sw(SCENE + 2 * k, v)
    P.tm_remplir(m, SCENE, m.b(0x2E16) & 0xFF)
    for n in range(m.b(0xBD18)):
        mission.F_22b25(m, n)
    carte.F_32a62(m, 0x12C4, 0)
    m.sl(0x9EBC, 0)
    m.d[SCENE:SCENE + 0x10] = sauve


def fin_plan(m):
    """Fin de la scene 4 (0x3633b) : ecran rempli de 2E16 de la ligne 4 (haut de la recopie du plan,
    9EA8 = 4) a la ligne 151."""
    d = LOCAUX + 0x12
    m.d[d:d + 0x10] = bytes(m.d[0x9EA2:0x9EB2])
    for k, v in enumerate((0, 4, 319, 0x97)):
        m.sw(d + 4 + 2 * k, v)
    P.tm_remplir(m, d, m.b(0x2E16) & 0xFF)


def replique(m, r, prec):
    """Replique r (prec : scene de la precedente, None au debut) : [1659] = 3e octet (sauf FE) ; scene
    redessinee si elle change (le plan, scene 4 : a chaque replique, le point choisi suivant [1659]) ;
    sous-titre."""
    if r[2] != 0xFE:
        m.sw(0x1659, r[2] - 256 if r[2] > 127 else r[2])
    if prec == 4 and r[0] != 4:
        fin_plan(m)
    if r[0] == 4:
        plan(m)
    elif r[0] != prec:
        scene(m, SCENE, r[0])
    sous_titre(m, r)
