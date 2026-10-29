#!/usr/bin/env python3
# Dessin des objets dans la vue du cockpit (docs/analysis.md, "Dessin des objets du vol") : tri
# (0x8818), effacement a l'ancienne place (0x8897), dessin (0x8939), sur les tableaux des objets du
# DGROUP (memoire du modele : ia.Mem ; mots indexes par bx = 2 i, 64 objets). Les pilotes : echelle.py
# (SUPERTM.DRV entrees 0 et 1 ; TM.DRV entrees 6 et 9 : images without echelle).
#
# La vue : descripteur A812 (segment du tampon, table des lignes, decoupe x0, y0, x1, y1 : 232 x 81
# dans le TrainSim) ; ecran = tableau numpy de 320 x 200 dont le coin haut-gauche est celui du
# tampon (les pilotes ne sortent pas de la decoupe). images(p) : bloc "collection" (bytes) du
# pointeur d'images p (mot long : pointeur lointain du PC, ou poignee du Falcon). etat : indicateur
# de la rotation de SUPERTM garde d'un appel a l'autre (cs:[0x4aa]) : rendu par dessiner().
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import echelle  # noqa: E402

N_OBJ = 0x40
PRIS = 0x3C0F            # marques du tri (mots, adresse impaire)
LISTE = 0x42E8           # objets a dessiner (bx), du plus loin au plus proche ; fin -1
PROF = 0xB862            # profondeur (non signee)
X, Y = 0xACC4, 0xAD44    # position a l'ecran relative au centre de la vue ; X = 0x7D00 : absent
TYPE = 0xBD1A
ECH = 0xB8F6             # echelle (0x100 = 1)
DRAP = 0xB7CA            # drapeaux (0x10, 0x20 : miroirs)
VUE = 0xBB02             # image dans le bloc
ANGLE = 0xBEB2
EX, EY = 0xBC0E, 0xBC8E  # place a l'ecran du dernier dessin (pour l'effacement)
IMG = 0xC754             # pointeur des images (mots longs, 4 i)
IMG_DECOR = 0x9F46       # images des types 2 et 4 (objets lointains, poussiere)
FOND = 0x2E25            # couleur de fond de la vue (octet)
DESC = 0xA812
COURANT = 0x3C8F         # objet en cours de dessin
CX, CY = 0x3BE4, 0x3BE6  # centre de la vue


def w(m, a):
    return m.w(a) & 0xFFFF


def decoupe(m):
    return tuple(m.w(DESC + 4 + 2 * k) for k in range(4))


def F_8818(m):
    """Tri par selection, du plus profond au moins profond (premier en cas d'egalite) ; arret a la
    profondeur 0 ; retenus : X != 0x7D00, type != 0, et type <= 4 ou echelle > 4 (signee)."""
    for k in range(N_OBJ):
        m.sw(PRIS + 2 * k, 0)
    di = LISTE
    while True:
        libres = [bx for bx in range(0, 2 * N_OBJ, 2) if w(m, PRIS + bx) == 0]
        if not libres:
            break
        cx, dx = libres[0], w(m, PROF + libres[0])
        for bx in libres[1:]:
            if w(m, PROF + bx) > dx:
                cx, dx = bx, w(m, PROF + bx)
        if dx == 0:
            break
        bx = cx
        t = w(m, TYPE + bx)
        if w(m, X + bx) != 0x7D00 and t != 0 and (t <= 4 or m.w(ECH + bx) > 4):
            m.sw(di, bx)
            di += 2
        m.sw(PRIS + bx, -1)
    m.sw(di, -1)


def objets(m):
    i = LISTE
    while w(m, i) != 0xFFFF:
        yield w(m, i)
        i += 2


def F_8897(m, ecran, images):
    """Efface chaque objet de la liste a la place de son dernier dessin (EX, EY), couleur de fond :
    boite de SUPERTM (entree 1), ou rectangle de l'image without echelle (types 2, 4 : TM entree 9)."""
    c, coul = decoupe(m), m.b(FOND) & 0xFF
    for bx in objets(m):
        t = w(m, TYPE + bx)
        if w(m, X + bx) == 0x7D00 or t == 0:
            continue
        if t in (2, 4):
            echelle.effacer_tm(ecran, images(m.l(IMG_DECOR)), w(m, VUE + bx), m.w(EX + bx),
                               m.w(EY + bx), c, coul)
        else:
            echelle.effacer(ecran, images(m.l(IMG + 2 * bx)), w(m, VUE + bx), m.w(EX + bx),
                            m.w(EY + bx), w(m, ECH + bx), m.w(ANGLE + bx), w(m, DRAP + bx), c, coul)


def F_8939(m, ecran, images, etat):
    """Dessine les objets de la liste (du plus loin au plus proche) au centre de la vue + (X, Y),
    place gardee en EX, EY ; types 2, 4 : image without echelle (TM entree 6). Rend l'etat."""
    c = decoupe(m)
    for bx in objets(m):
        t = w(m, TYPE + bx)
        if t == 0:
            continue
        m.sw(COURANT, bx)
        y = (m.w(Y + bx) + m.w(CY)) & 0xFFFF
        m.sw(EY + bx, y)
        x = (m.w(X + bx) + m.w(CX)) & 0xFFFF
        m.sw(EX + bx, x)
        x, y = m.w(EX + bx), m.w(EY + bx)
        if t in (2, 4):
            echelle.dessiner(ecran, images(m.l(IMG_DECOR)), w(m, VUE + bx), x, y, 0x100, 0, 0, c)
        else:
            etat = echelle.dessiner(ecran, images(m.l(IMG + 2 * bx)), w(m, VUE + bx), x, y,
                                    w(m, ECH + bx), m.w(ANGLE + bx), w(m, DRAP + bx), c, etat)
    return etat


def effacer_vue(m, ecran):
    """Toute la vue (decoupe du descripteur) a la couleur de fond : TM entree 11 ([0x7A5E], 0x192f),
    appelee en fin de tour au lieu de 0x8897 quand [B4] est mis, et au changement de vague."""
    x0, y0, x1, y1 = decoupe(m)
    ecran[y0:y1 + 1, x0:x1 + 1] = m.b(FOND) & 0xFF


# --- memes fonctions sur la memoire du PC (pc.MemPC, pilotes.py) : pour le monde du Falcon -----------
def F_8897_pc(m):
    import pilotes as P
    coul = m.b(FOND) & 0xFF
    for bx in objets(m):
        t = w(m, TYPE + bx)
        if w(m, X + bx) == 0x7D00 or t == 0:
            continue
        if t in (2, 4):
            P.tm_erase_image(m, DESC, m.w(EX + bx), m.w(EY + bx), m.l(IMG_DECOR), w(m, VUE + bx), coul)
        else:
            P.su_erase(m, DESC, m.w(EX + bx), m.w(EY + bx), m.l(IMG + 2 * bx), w(m, VUE + bx),
                         m.w(ANGLE + bx), w(m, ECH + bx), w(m, DRAP + bx), coul)


def F_8939_pc(m):
    import pilotes as P
    for bx in objets(m):
        t = w(m, TYPE + bx)
        if t == 0:
            continue
        m.sw(COURANT, bx)
        m.sw(EY + bx, m.w(Y + bx) + m.w(CY))
        m.sw(EX + bx, m.w(X + bx) + m.w(CX))
        x, y = m.w(EX + bx), m.w(EY + bx)
        if t in (2, 4):
            P.tm_image(m, DESC, x, y, m.l(IMG_DECOR), w(m, VUE + bx))
        else:
            P.su_draw(m, DESC, x, y, m.l(IMG + 2 * bx), w(m, VUE + bx), m.w(ANGLE + bx),
                          w(m, ECH + bx), w(m, DRAP + bx))
