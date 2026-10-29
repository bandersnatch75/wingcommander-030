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


BRIEFING, DEBRIEFING = 0, 2              # parties de BRIEFING.000 (repliques ; textes : la suivante)


def repliques(serie, numero, partie=BRIEFING):
    """Repliques du briefing (ou du debriefing) de la mission : (scene, parleur, c, duree, texte,
    phonetique, animation, condition)."""
    return repliques_bloc(mission.bloc(FICHIER, 4 * serie + numero), 4 * partie, 4 * partie + 4)


def repliques_bloc(b, orec, otxt):
    """Repliques d'un bloc de BRIEFING.000 : en tete, aux decalages orec et otxt, ceux des repliques
    et de leurs textes (mots bas des mots longs, comme 0x3a385)."""
    rec = struct.unpack_from("<H", b, orec)[0]
    txt = struct.unpack_from("<H", b, otxt)[0]

    def s(o):
        return b[txt + o:b.index(b"\0", txt + o)]
    out, k = [], rec
    while True:
        a, p, c, d, o1, o2, o3, o4 = struct.unpack_from("<BBBH4H", b, k)
        out.append((a, p, c, d, s(o2), s(o3), s(o4), s(o1)))
        if a == FIN:
            break
        k += 13
    return out


def scene_jouee(r, prec):
    """Scene de la replique r (0x34b2e) : au-dela de 0x3b (6 bits), pas de preparation : celle de la
    precedente continue (255 : la suite d'un gros plan)."""
    return prec if r[0] & 0x3F > 0x3B else r[0] & 0x3F


# --- conditions des repliques (0x3455c) ------------------------------------------------------------
def _etat_ailier(m, p):
    """0x344c2 : ailier p (C260 + 2 p : mission de sa mort, 4 serie + mission ; 0 vivant) : 3 vivant,
    1 mort pendant cette mission, 2 avant ; plus tard : l'original rend ax tel quel (C255)."""
    v = m.w(0xC260 + 2 * p)
    if v == 0:
        return 3
    cur = ia.m16(m.b(0xC256) * 4 + m.b(0xC255))
    if cur == v:
        return 1
    return 2 if cur > v else m.b(0xC255)


def _tous_objectifs(m):                  # 0x34494 : objectifs 0 a BD18 - 1 tous remplis (0x227ac)
    return 1 if all(m.b(0xD25E + 0x19 * k) & 2 for k in range(m.b(0xBD18))) else 0


def condition(m, cond):
    """0x3455c : condition d'une replique (octets : operation, puis des nombres separes par des
    virgules, le dernier etant la replique visee) -> numero de la replique visee (premiere operation
    vraie), ou None. Operations : 1 aller ; 2 / 3 C27E < / >= a ; 4 / 5 ailier p (0x344c2) != / == 3 ;
    6 / 7 victoires (9E12) nulles / non ; 8 / 9 victoires de l'ailier (9E16) ; 10 2FFA nul ; 11 / 12
    objectif k non rempli / rempli (0x227ac) ; 13 976E == 4 ; 14 976E < 3 ; 15 976E == 3 ; 16 2FFC !=
    1 ; 17 2FFE nul ; 18 2FFE == 1 et C27A == 1 ; 19 3000 != 1 ; 20-23 classe C242 != 0, 2, 3, 1 ; 24
    C242 != 1 et C242 < 3002 ; 25 C242 == 1 ou C242 >= 3002 ; 26 2FFE == 1 et C27A > 1 ; 27 / 28
    objectif k bit 2 (0x22766) / non ; 29 / 30 ailier == 2 / == 1 ; 31 / 32 drapeau 1 de C270 + p non /
    oui (0x44d10) ; 33 drapeaux 2 et 1 non ; 34 drapeau 2 ; 35 points remplis == possibles (0x402af,
    0x4026e) ; 36 < ; 37 / 38 tous les objectifs / non (0x34494) ; autre : rien."""
    i = 0

    def nombre():                        # 0x34518 : jusqu'a ',' ou ')' (atoi)
        nonlocal i
        j = i
        while cond[i] not in (0x2C, 0x29):
            i += 1
        t = cond[j:i].strip()
        i += 1
        try:
            return int(t)
        except ValueError:
            n = b""
            for ch in t:
                if not (48 <= ch <= 57 or (not n and ch in b"+-")):
                    break
                n += bytes([ch])
            return int(n) if n not in (b"", b"+", b"-") else 0
    while i < len(cond):
        op = cond[i]
        i += 1
        c = m.w(0xC242)
        if op == 1:
            return nombre()
        if op in (2, 3, 4, 5, 11, 12, 27, 28, 29, 30, 31, 32, 33, 34):
            a = nombre()
            n = nombre()
            if op == 2:
                vrai = m.w(0xC27E) < a
            elif op == 3:
                vrai = m.w(0xC27E) >= a
            elif op == 4:
                vrai = _etat_ailier(m, a) != 3
            elif op == 5:
                vrai = _etat_ailier(m, a) == 3
            elif op == 11:
                vrai = not m.b(0xD25E + 0x19 * a) & 2
            elif op == 12:
                vrai = bool(m.b(0xD25E + 0x19 * a) & 2)
            elif op == 27:
                vrai = bool(m.b(0xD25E + 0x19 * a) & 4)
            elif op == 28:
                vrai = not m.b(0xD25E + 0x19 * a) & 4
            elif op == 29:
                vrai = _etat_ailier(m, a) == 2
            elif op == 30:
                vrai = _etat_ailier(m, a) == 1
            else:
                f = m.d[(0xC270 + a) & 0xFFFF]
                if op == 31:
                    vrai = f & 1 == 0
                elif op == 32:
                    vrai = f & 1 != 0
                elif op == 33:
                    vrai = f & 2 == 0 and f & 1 == 0
                else:
                    vrai = f & 2 != 0
        elif 6 <= op <= 38 and op not in (27, 28):
            n = nombre()
            vrai = {6: m.w(0x9E12) == 0, 7: m.w(0x9E12) != 0, 8: m.w(0x9E16) == 0, 9: m.w(0x9E16) != 0,
                    10: m.w(0x2FFA) == 0, 13: m.w(0x976E) == 4, 14: m.w(0x976E) < 3, 15: m.w(0x976E) == 3,
                    16: m.w(0x2FFC) != 1, 17: m.w(0x2FFE) == 0,
                    18: m.w(0x2FFE) == 1 and m.w(0xC27A) == 1, 19: m.w(0x3000) != 1, 20: c != 0, 21: c != 2,
                    22: c != 3, 23: c != 1, 24: c != 1 and c < m.w(0x3002),
                    25: c == 1 or c >= m.w(0x3002), 26: m.w(0x2FFE) == 1 and m.w(0xC27A) > 1,
                    35: _points(m, True) == _points(m, False), 36: _points(m, True) < _points(m, False),
                    37: _tous_objectifs(m) != 0, 38: _tous_objectifs(m) == 0}.get(op)
            if vrai is None:             # (operations sans effet : seul le nombre est lu)
                continue
        else:
            continue
        if vrai:
            return n
    return None


def _points(m, remplis):
    return mission.F_402af(m) if remplis else mission.F_4026e(m)


def suite(m, reps):
    """Repliques jouees (0x34b2e : conditions evaluees avant chaque replique, saut sans la jouer) :
    numeros dans l'ordre, jusqu'a la fin (254)."""
    k, out = 0, []
    while reps[k][0] != FIN:
        if reps[k][7]:
            n = condition(m, reps[k][7])
            if n is not None and n != k:
                k = n
                continue
        out.append(k)
        k += 1
    return out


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
    m.sb(c + 0xA, m.w(0x9886) if r[1] == 0xFF else m.w(COULEURS + 2 * r[1]))   # (0xff : le precedent)
    F_355e4(m, r[4])
    T.F_7597(m, c, 0, Y_SOUS_TITRE, CHIFFRES, 2)


# --- scenes (premiere image de chacune ; animations : jouer, plus bas) ----------------------------
# Tampon de la scene : descripteur (320 x 128 ; l'original : 9ED6, hors ecran, recopie en y = 24) ;
# images : [988C] BRIEFING.VGA bloc 0 (fonds), [975A] bloc 1 (ecran mural), [975E] bloc 3 (gestes du
# commandant), [987E] bloc 4 (corps du public), [9872] bloc 5 (tetes), [9888] bloc 2 (commandant
# devant l'ecran) ; fichier 4 = BRIEFING.VGA.
# Public : 8 fiches de 16 octets en 136E (x, y du corps, x, y de la tete, echelle, presence 1378,
# image de la tete 1379, nombre d'images 137A, table des images par trame [137B]) ; par trame f :
# angle de la tete 14E8 + 0x18 p + 2 f, decalages 1428 / 1488 + 0xC p + f (octets).
FICH_BRIEFING = 4
FICH_COCKPIT = 8                 # COCKPIT.VGA (bloc 2 : cadre du plan de navigation)
IMAGES = ((0x988C, 0), (0x975A, 1), (0x975E, 3), (0x987E, 4), (0x9872, 5))
PUBLIC = IMAGES[3:]              # (corps et tetes : rendus par les scenes du commandant)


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
    for a, bloc in PUBLIC:                   # (public rendu par une scene du commandant : recharge)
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
    if c in (2, 8):                      # stars behind the character (the bar : 0x34b2e mode 2)
        import funerailles
        m.sw(0x165D, c // 8)             # (2 : background 0, stars in the scene cut at y 0x4C ; 8 :
        m.affichage(0x3EEDA, 0)          #  background 1, stars in the whole scene)
        if c == 2:
            m.d[0x9D46:0x9D56] = m.d[D:D + 0x10]
            m.sw(0x9D50, 0x4C)
        funerailles.etoiles_init(m, 0x9D46 if c == 2 else D, -1, 0x10)
        m.sw(0x165F, 1)
    else:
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
    _visage_image(m, D, -1, -1)


def _visage_image(m, D, bouche, yeux):
    """0x35b0c : image d'un gros plan : fond (selon [9770] et [165D]), visage [9888] image 0, yeux
    (image yeux + 0xB en (98A4, 98A6)) et bouche (image bouche + 1 en (98A0, 98A2)) si > -1,
    avant-plans [9AE0] (1659 = 5 : image 10 ; 6 : 10 et 11)."""
    c = m.w(0x1659)
    if m.w(0x165F) == 1:                 # (stars : 0x3b07b)
        import funerailles
        funerailles.etoiles(m)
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
    if yeux > -1:
        P.tm_image(m, D, m.w(0x98A4), m.w(0x98A6), m.l(0x9888), yeux + 0xB)
    if bouche > -1:
        P.tm_image(m, D, m.w(0x98A0), m.w(0x98A2), m.l(0x9888), bouche + 1)
    if m.w(0x1661):                      # accessory (scene + 0x40) : [9890] image max(speaker, 1)
        P.tm_image(m, D, 0, 0, m.l(0x9890), max(m.w(0x165B), 1))
    if c in (5, 6):
        if c == 6:
            P.tm_image(m, D, 0, 0, m.l(0x9AE0), 0xA)
        P.tm_image(m, D, 0, 0, m.l(0x9AE0), 0xB if c == 6 else 0xA)


def _salle_debrief(m, D):
    """0x3422f : salle du debriefing (BRIEFING.VGA bloc 6, [988C]) : fond (images 2, 3 en x [164F]),
    plans (4, 5 en [1651] ; 8 en [1657] ; 7 en [1653]), l'ailier de la serie (D90 : image D90 + 9, et
    6, en [1655]) s'il est vivant (C260)."""
    img = m.l(0x988C)
    P.tm_image(m, D, m.w(0x164F), 0, img, 2)
    P.tm_image(m, D, ia.m16(m.w(0x164F) + 0x140), 0, img, 3)
    P.tm_image(m, D, ia.m16(m.w(0x1651) - 1), 0x7F, img, 4)
    P.tm_image(m, D, m.w(0x1651), 0x7F, img, 5)
    P.tm_image(m, D, m.w(0x1657), 0x7F, img, 8)
    a = m.w(0xD90)
    if m.w(0xC260 + 2 * a) == 0:
        if a != 0:
            P.tm_image(m, D, m.w(0x1655), 0x20, img, a + 9)
        P.tm_image(m, D, m.w(0x1655), 0x20, img, 6)
        if a == 0:
            P.tm_image(m, D, m.w(0x1655), 0x20, img, a + 9)
    P.tm_image(m, D, m.w(0x1653), 0x7F, img, 7)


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
    elif s in (10, 11):                  # (debriefing : rien avant l'animation)
        pass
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


# --- animations (un pas par retour de balayage du VGA : 70 Hz ; durees en ticks de 60 Hz) -----------
# Chaque replique est jouee pas a pas (jouer : generateur) : a chaque pas, "image" si une image est
# affichee (l'original : 0x54f8, attente du retour de balayage puis recopie du tampon), sinon "pas".
# Sur le Falcon, 7 pas tous les 5 VBL (70 Hz) ; l'image affichee est le dernier etat.
IMAGE, PAS = "image", "pas"


def pas_de(duree):
    """Duree en ticks de 60 Hz -> pas de 70 Hz."""
    return duree * 7 // 6


def liste_phonetique(m, t):
    """0x3553e : bouche de chaque lettre (table 167A ; '$' : 9) et son nombre de pas (chiffres qui
    suivent, 1 sinon) ; autres caracteres : rien. Fin : -1."""
    out, i = [], 0
    while i < len(t):
        c = t[i]
        i += 1
        if c == 0x24:
            v = 9
        elif 0x61 <= c <= 0x7A:
            v = m.w(0x167A + 2 * c)
        else:
            continue
        n, ch = 1, b""
        while i < len(t) and 0x30 <= t[i] <= 0x39:
            ch += t[i:i + 1]
            i += 1
            n = int(ch)
        out.append((v, n))
    return out + [(-1, 0)]


def liste_animation(t):
    """0x354a0 : "RA45,81,01," -> R : reprise (-2) ; sinon (chiffre hexadecimal, nombre jusqu'a la
    virgule) : image des yeux et son nombre de pas. Fin : -1."""
    out, i, k = [], 0, 0
    while i < len(t):
        c = t[i]
        i += 1
        if c == 0x52:
            out.append((-2, k))
            continue
        v = c - 0x37 if 0x41 <= c <= 0x46 else c - 0x30
        ch = b""
        while i < len(t) and t[i] != 0x2C:
            ch += t[i:i + 1]
            i += 1
        i += 1
        out.append((v, int(ch or b"0")))
        k += 1
    return out + [(-1, 0)]


class _Liste:
    """Lecture d'une liste (0x3595f, 0x36424) : compteur de pas ; au premier pas, l'element 0 est
    saute (le pointeur avance avant la lecture, comme l'original)."""

    def __init__(self, l):
        self.l, self.k, self.n, self.v = l, 0, 0, 0

    def pas(self):
        """-> "fin" la premiere fois que la fin est lue, sinon None ; self.v : valeur courante."""
        n = self.n
        self.n -= 1
        if n != 0:
            return None
        if self.l[self.k][0] != -1:
            self.k += 1
        if self.l[self.k][0] == -2:
            self.k = 0
        v, c = self.l[self.k]
        if v == -1:
            self.v = -1
            return "fin"
        self.v, self.n = v, 2 * c
        return None

    def finie(self):
        return self.l[self.k][0] == -1


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def _attendre(n):
    for _ in range(n):
        yield PAS


def _ceremonie(m, r, d):
    """Scene 17 (preparation : 165B = -1 ; animation 0x3a314) : sous-titre (0x355e4 ; A98E rempli de
    2E16, 0x109b2 "%X%Y%F%s%P" : x 0, y 160, couleur [9886]) ; puis une image de la ceremonie
    (funerailles.F_3a15e, B0 = 1 d'abord) par pas jusqu'a la fin de la duree."""
    import cockpit
    import funerailles
    if r[0] == 17:
        m.sw(0x165B, -1)
    F_355e4(m, r[4])
    P.tm_remplir(m, 0xA98E, m.b(0x2E16) & 0xFF)
    T.F_d820(m, 0xA82A)                  # (contexte des scenes : les autres sous-titres, LOCAUX)
    T.F_109b2(m, cockpit.chaine_ds(m, 0x246A), 0, 0xA0, m.w(0x9886) & 0xFF, CHIFFRES)
    m.sw(0xB0, 1)
    for _ in range(pas_de(d)):
        yield IMAGE if funerailles.F_3a15e(m) else PAS


def _salle_trame(m, si):                 # 0x33c57 : trame si (ecran mural si, tetes du public)
    _salle(m, SCENE, si, lambda p: m.b((m.w(0x137B + 16 * p) & 0xFFFF) + si))


def jouer(m, r, prec):
    """Replique r jouee pas a pas (prec : scene de la precedente, None au debut) : preparation de la
    scene si elle change (premiere image : affichee), sous-titre, puis l'animation de la scene ;
    attentes de la duree de la replique (0x7adb, minuterie 0x2d0:0xe)."""
    if r[0] != 0xFF:                         # (accessory : bit 0x40 of the scene)
        m.sw(0x1661, 1 if r[0] & 0x40 else 0)
    if r[2] != 0xFE:
        m.sw(0x1659, r[2] - 256 if r[2] > 127 else r[2])
    s_, d = scene_jouee(r, prec), r[3]
    if r[1] != 0xFF:                         # couleur du parleur (0xff : celle du precedent)
        m.sw(0x9886, m.w(COULEURS + 2 * r[1]))
    if prec == 4 and s_ != 4:
        fin_plan(m)
    if s_ == 4:
        plan(m)
        sous_titre(m, r)
        yield IMAGE
        yield from _attendre(pas_de(d))
        return
    if s_ == 17:                             # 0x3a314 : ceremonie des funerailles (funerailles.py)
        yield from _ceremonie(m, r, d)
        return
    change = s_ != prec
    if change and s_ in (1, 2) or change and 20 <= s_ <= 30:
        scene(m, SCENE, s_)                  # (0x33da0, 0x35061, 0x357c2 : affichee)
        sous_titre(m, r)
        yield IMAGE
    else:
        sous_titre(m, r)
    if s_ == 0:                              # 0x33c57 : 22 trames
        for si in range(0x16):
            _salle_trame(m, si)
            yield IMAGE
        yield from _attendre(pas_de(d))
    elif s_ == 1:                            # 0x36424 (1) : rien, attente
        yield from _attendre(pas_de(d))
    elif s_ == 2:                            # 0x36424 (2) : gestes du commandant (bloc 3)
        ph = _Liste(liste_phonetique(m, r[5]))
        while not ph.finie():
            if ph.pas() == "fin":
                minuterie = pas_de(d)
            if ph.v > -1:
                P.tm_image(m, SCENE, 0xE1, 0x22, m.l(0x975E), ph.v)
            yield IMAGE
            if ph.finie():
                if minuterie <= 0:               # (minuterie echue : sortie sans attente)
                    return
                break
        yield from _attendre(pas_de(d))
    elif s_ == 3:                            # 0x34037 : travelling (32 trames)
        x0, xc, xf, di = -0x60, 0xF0, 0xFC, 0
        v8 = va = vc = 0
        _commandant(m, SCENE, m.b(0x15FA))
        for si in range(0x20):
            P.tm_image(m, SCENE, x0, 0, m.l(0x988C), 1)
            P.tm_image(m, SCENE, s16(x0 + 0x140), 0, m.l(0x988C), 2)
            P.tm_image(m, SCENE, xc, 0x7F, m.l(0x9888), m.b(0x15FA + di))
            P.tm_image(m, SCENE, xf, 0x7F, m.l(0x988C), 3)
            yield IMAGE
            if di < 0x22:
                di += 1
            if si < 0xC:
                v8, va, vc = m.w(0x15B2 + 2 * si), m.w(0x15CA + 2 * si), m.w(0x15E2 + 2 * si)
            if si > 0x18:
                v8 = m.w(0x15B2 + 2 * (0x23 - si))
            x0, xc, xf = s16(x0 + v8), s16(xc + va), s16(xf + vc)
        yield from _attendre(pas_de(d))
        m.frontiere(0x70C4, 0x9888, 0)
        m.sl(0x9888, 0)
    elif s_ == 10:                           # 0x3436e : travelling de la salle du debriefing (48)
        for a, v in ((0x164F, 0), (0x1651, 0x50), (0x1653, 0x116), (0x1655, 0xC8), (0x1657, 0x158)):
            m.sw(a, v)
        for si in range(0x30):
            t = m.b(0x161D + si)
            for a, k in ((0x164F, 0), (0x1651, 1), (0x1657, 2), (0x1655, 3), (0x1653, 3)):
                m.sw(a, m.w(a) - ia.maxi(t + k, 0))
            _salle_debrief(m, SCENE)
            yield IMAGE
        yield from _attendre(pas_de(d))
    elif s_ == 11:                           # 0x36424 (11) : gestes du commandant dans cette salle
        ph = _Liste(liste_phonetique(m, r[5]))
        while not ph.finie():
            if ph.pas() == "fin":
                minuterie = pas_de(d)
            _salle_debrief(m, SCENE)
            if ph.v > -1:
                P.tm_image(m, SCENE, m.w(0x1657), 0x35, m.l(0x988C), ph.v + 0x11)
            yield IMAGE
            if ph.finie():
                if minuterie <= 0:
                    return
                break
        yield from _attendre(pas_de(d))
    elif s_ == 5:                            # 0x33e5e : le public se leve (40 trames)
        debout = list(m.d[0x15A8:0x15B2])
        for p in range(8):
            m.sb(0x137D + 16 * p, 0)
        for _ in range(0x28):
            for a, bloc in PUBLIC:
                if m.l(a) == 0:
                    m.sl(a, m.frontiere(0x72DB, FICH_BRIEFING, bloc, 0))
            P.tm_image(m, SCENE, 0, 0, m.l(0x988C), 0)
            P.tm_image(m, SCENE, 0xF1, 0x3C, m.l(0x975A), 0)
            P.tm_image(m, SCENE, 0xF1, 0x40, m.l(0x975A), 0x16)
            for p in range(8):
                if debout[p] == 0 and ia.hasard(m, 5) == 0:
                    debout[p] = 1
                f = m.b(0x137D + 16 * p)
                F_35151(m, SCENE, p, f, 0)
                if debout[p] == 1 and f < 0xB:
                    m.sb(0x137D + 16 * p, f + 1)
            yield IMAGE
        yield from _attendre(pas_de(d))
    elif 20 <= s_ <= 30:                     # 0x3595f : gros plan, bouche et yeux
        ph = _Liste(liste_phonetique(m, r[5]))
        an = _Liste(liste_animation(r[6]) if r[6] else [(-1, 0)])
        minuterie = None
        m.sw(0xB0, 1)
        while not (ph.finie() and an.finie()):
            if ph.pas() == "fin" and minuterie is None:
                minuterie = pas_de(d)
            an.pas()
            if an.v == 0xA:
                an.v = -1
            m.sw(0xB0, m.w(0xB0) - 1)            # (an image every [B2] steps)
            if m.w(0xB0) < 1:
                m.sw(0xB0, m.w(0xB2))
                _visage_image(m, SCENE, ph.v, an.v)
                yield IMAGE
            else:
                yield PAS
            if minuterie is not None:            # (0x260:6 : minuterie echue)
                if minuterie <= 0:
                    return
                minuterie -= 1
        if minuterie is None:
            _visage_image(m, SCENE, -1, -1)
            yield IMAGE
            yield from _attendre(pas_de(d))
    else:
        raise ia.NonModelise("animation de la scene %d du briefing" % s_)


# --- debriefing du commandant (0x35cf8) -------------------------------------------------------------
def debriefing_debut(m, serie, numero):
    """0x35cf8, avant les repliques : musique selon la reussite (points remplis > 70 % ou aucun
    point : 0x21, sinon 0x22 ; hors modele), donnees de la mission (0x3601a), scene et contexte des
    sous-titres (0x542b, 0x54aa ; A98E rempli de 2E16), salle du debriefing (BRIEFING.VGA bloc 6 en
    [988C])."""
    pts, rem = mission.F_4026e(m), mission.F_402af(m)
    k = 0x21 if pts == 0 or int(rem * 100 / pts) > 0x46 else 0x22
    m.affichage(0x3F764, k)
    m.affichage(0x7EEB, k, 2, 1)
    mission.F_3601a(m, serie, numero)
    m.affichage(0x542B)
    mission.F_54aa(m)
    if hasattr(m, "ram"):
        P.tm_remplir(m, m.w(0xA82A) & 0xFFFF, m.b(0x2E16) & 0xFF)
    T.F_d820(m, 0xA82A)
    m.sl(0x988C, m.affichage_l(0x72DB, FICH_BRIEFING, 6, 0))


def debriefing_fin(m):
    """0x35cf8, apres les repliques : images rendues, police 0, scene rendue (0x5490), musique."""
    m.affichage(0x10612, m.l(0x988C))
    m.sl(0x988C, 0)
    m.affichage(0x10612, m.l(0x989C))
    m.affichage(0x7550, 0)
    m.affichage(0x5490)
    m.affichage(0x7F11)
    m.affichage(0x3F7B4, 0x21)
    m.affichage(0x3F7B4, 0x22)


def promotion(m):
    """0x406fa (sans ejection) : tirage 0 a 5 ; C27C + tirage > 7 -> C27C = 0, promotion (2FFC) si le
    grade (+0x1E de la fiche C240) est sous 3 (9D90 nul) ou sous 4 (9D90 positif) ; 2FFA aussi."""
    r = ia.F_ae23(m, 5, 0)
    if (m.w(0xC27C) + r) & 0xFFFF > 7:
        m.sw(0xC27C, 0)
        g = m.w((m.w(0xC240) & 0xFFFF) + 0x1E)
        p = 1 if (m.w(0x9D90) == 0 and g < 3) or (m.w(0x9D90) > 0 and g < 4) else 0
        m.sw(0x2FFC, p)
        m.sw(0x2FFA, 1 if m.w(0x2FFA) or p else 0)
