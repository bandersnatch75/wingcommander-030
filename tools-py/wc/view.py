#!/usr/bin/env python3
# Dessin des objects inside la view du cockpit (docs/analysis.md, "Dessin des objects du flight") : tri
# (0x8818), effacement a l'ancienne place (0x8897), dessin (0x8939), sur les tableaux des objects du
# DGROUP (memoire du model : ia.Mem ; words indexes par bx = 2 i, 64 objects). Les pilots : scale.py
# (SUPERTM.DRV entrees 0 et 1 ; TM.DRV entrees 6 et 9 : images without scale).
#
# La view : descripteur A812 (segment du buffer, table des lines, cut x0, y0, x1, y1 : 232 x 81
# inside le TrainSim) ; scrn = tableau numpy de 320 x 200 dont le coin haut-gauche est celui du
# buffer (les pilots ne sortent step de la cut). images(p) : block "collection" (bytes) du
# pointeur d'images p (word long : pointeur lointain du PC, ou handle du Falcon). state : indicateur
# de la rotation de SUPERTM kept d'un call a l'other (cs:[0x4aa]) : render par draw().
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import scale  # noqa: E402

N_OBJ = 0x40
TAKEN = 0x3C0F            # marques du tri (words, address impaire)
LIST = 0x42E8           # objects a draw (bx), du plus far au plus near ; over -1
PROF = 0xB862            # profondeur (non signee)
X, Y = 0xACC4, 0xAD44    # position a l'scrn relative au centre de la view ; X = 0x7D00 : absent
TYPE = 0xBD1A
SCL = 0xB8F6             # scale (0x100 = 1)
FLAGS = 0xB7CA            # flags (0x10, 0x20 : miroirs)
VIEW = 0xBB02             # image inside le block
ANGLE = 0xBEB2
EX, EY = 0xBC0E, 0xBC8E  # place a l'scrn du last dessin (pour l'effacement)
IMG = 0xC754             # pointeur des images (words longs, 4 i)
IMG_SCENERY = 0x9F46       # images des types 2 et 4 (objects lointains, poussiere)
BG = 0x2E25            # colour de bg de la view (octet)
DESC = 0xA812
CURRENT = 0x3C8F         # objet en cours de dessin
CX, CY = 0x3BE4, 0x3BE6  # centre de la view


def w(m, a):
    return m.w(a) & 0xFFFF


def cut(m):
    return tuple(m.w(DESC + 4 + 2 * k) for k in range(4))


def F_8818(m):
    """Tri par selection, du plus profond au moins profond (first en case d'egalite) ; stop a la
    profondeur 0 ; retenus : X != 0x7D00, type != 0, et type <= 4 ou scale > 4 (signee)."""
    for k in range(N_OBJ):
        m.sw(TAKEN + 2 * k, 0)
    di = LIST
    while True:
        free = [bx for bx in range(0, 2 * N_OBJ, 2) if w(m, TAKEN + bx) == 0]
        if not free:
            break
        cx, dx = free[0], w(m, PROF + free[0])
        for bx in free[1:]:
            if w(m, PROF + bx) > dx:
                cx, dx = bx, w(m, PROF + bx)
        if dx == 0:
            break
        bx = cx
        t = w(m, TYPE + bx)
        if w(m, X + bx) != 0x7D00 and t != 0 and (t <= 4 or m.w(SCL + bx) > 4):
            m.sw(di, bx)
            di += 2
        m.sw(TAKEN + bx, -1)
    m.sw(di, -1)


def objects(m):
    i = LIST
    while w(m, i) != 0xFFFF:
        yield w(m, i)
        i += 2


def F_8897(m, scrn, images):
    """Efface chaque objet de la lst a la place de sound last dessin (EX, EY), colour de bg :
    box de SUPERTM (entree 1), ou rectangle de l'image without scale (types 2, 4 : TM entree 9)."""
    c, col = cut(m), m.b(BG) & 0xFF
    for bx in objects(m):
        t = w(m, TYPE + bx)
        if w(m, X + bx) == 0x7D00 or t == 0:
            continue
        if t in (2, 4):
            scale.erase_tm(scrn, images(m.l(IMG_SCENERY)), w(m, VIEW + bx), m.w(EX + bx),
                               m.w(EY + bx), c, col)
        else:
            scale.erase(scrn, images(m.l(IMG + 2 * bx)), w(m, VIEW + bx), m.w(EX + bx),
                            m.w(EY + bx), w(m, SCL + bx), m.w(ANGLE + bx), w(m, FLAGS + bx), c, col)


def F_8939(m, scrn, images, state):
    """Dessine les objects de la lst (du plus far au plus near) au centre de la view + (X, Y),
    place gardee en EX, EY ; types 2, 4 : image without scale (TM entree 6). Rend l'state."""
    c = cut(m)
    for bx in objects(m):
        t = w(m, TYPE + bx)
        if t == 0:
            continue
        m.sw(CURRENT, bx)
        y = (m.w(Y + bx) + m.w(CY)) & 0xFFFF
        m.sw(EY + bx, y)
        x = (m.w(X + bx) + m.w(CX)) & 0xFFFF
        m.sw(EX + bx, x)
        x, y = m.w(EX + bx), m.w(EY + bx)
        if t in (2, 4):
            scale.draw(scrn, images(m.l(IMG_SCENERY)), w(m, VIEW + bx), x, y, 0x100, 0, 0, c)
        else:
            state = scale.draw(scrn, images(m.l(IMG + 2 * bx)), w(m, VIEW + bx), x, y,
                                    w(m, SCL + bx), m.w(ANGLE + bx), w(m, FLAGS + bx), c, state)
    return state


def erase_view(m, scrn):
    """Toute la view (cut du descripteur) a la colour de bg : TM entree 11 ([0x7A5E], 0x192f),
    appelee en over de turn au place de 0x8897 when [B4] est mis, et au changement de vague."""
    x0, y0, x1, y1 = cut(m)
    scrn[y0:y1 + 1, x0:x1 + 1] = m.b(BG) & 0xFF


# --- memes fonctions sur la memoire du PC (pc.MemPC, pilots.py) : pour le world du Falcon -----------
def F_8897_pc(m):
    import pilots as P
    col = m.b(BG) & 0xFF
    for bx in objects(m):
        t = w(m, TYPE + bx)
        if w(m, X + bx) == 0x7D00 or t == 0:
            continue
        if t in (2, 4):
            P.tm_erase_image(m, DESC, m.w(EX + bx), m.w(EY + bx), m.l(IMG_SCENERY), w(m, VIEW + bx), col)
        else:
            P.su_erase(m, DESC, m.w(EX + bx), m.w(EY + bx), m.l(IMG + 2 * bx), w(m, VIEW + bx),
                         m.w(ANGLE + bx), w(m, SCL + bx), w(m, FLAGS + bx), col)


def F_8939_pc(m):
    import pilots as P
    for bx in objects(m):
        t = w(m, TYPE + bx)
        if t == 0:
            continue
        m.sw(CURRENT, bx)
        m.sw(EY + bx, m.w(Y + bx) + m.w(CY))
        m.sw(EX + bx, m.w(X + bx) + m.w(CX))
        x, y = m.w(EX + bx), m.w(EY + bx)
        if t in (2, 4):
            P.tm_image(m, DESC, x, y, m.l(IMG_SCENERY), w(m, VIEW + bx))
        else:
            P.su_draw(m, DESC, x, y, m.l(IMG + 2 * bx), w(m, VIEW + bx), m.w(ANGLE + bx),
                          w(m, SCL + bx), w(m, FLAGS + bx))
