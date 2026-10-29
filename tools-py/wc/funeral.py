#!/usr/bin/env python3
# Funerailles (0x3a385 : du player after sa mort, ou d'un ailier mort pendant la mission) : model des
# fonctions de l'original, memes conventions que mission.py (Mem : DGROUP en petit-boutiste ; boundaries
# : m.display). Ceremonie inside la baie de lancement (BRIEFING.VGA block 9 en [9AE0]) ahead un field
# d'stars (0x3af36 / 0x3b07b, images du scenery de la series [9F46]) ; eloges joues par le moteur du
# briefing (0x34b2e, mode 3 ; replies de BRIEFING.000 block 0 ; scene 17 : la ceremony, 0x3a314).
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import briefing  # noqa: E402
import cockpit  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import pilots as P  # noqa: E402
import wctext as T  # noqa: E402
from ia import m16  # noqa: E402

SCENE = 0x9ED6
FIXED, MOVING = 0x9D06, 0x9C86          # stars : fixes (x, y, image : 6 raw), mobiles (x, y, dx,
SPEEDS, IMAGES = 0x24D2, 0x24F2        #  image : 8 raw) ; par sorte : speed, premiere image


def _desc(m):
    d = m.w(0x9D56) & 0xFFFF
    return d, m.w(d + 4), m.w(d + 6), m.w(d + 8), m.w(d + 0xA)


def stars_init(m, desc, direction, n):
    """0x3af36 : field d'stars inside desc : 10 n / 16 fixes (images 0x20 a 0x25) et n mobiles (sorte
    0 a 15 : speed [24D2] x direction, image [24F2] + 0 a 3), places au random inside la cut."""
    m.sw(0x9D56, desc)
    m.sw(0x2512, direction)
    _, x0, y0, x1, y1 = _desc(m)
    w, h = m16(x1 - x0), m16(y1 - y0)
    m.sw(0x9D44, int(n * 10 / 16))
    m.sw(0x9D42, int(m16(n << 4) / 16))
    for di in range(m.w(0x9D44)):
        a = FIXED + 6 * di
        m.sw(a, ia.F_ae23(m, w, 0))
        m.sw(a + 2, ia.F_ae23(m, h, 0))
        m.sw(a + 4, ia.F_ae23(m, 5, 0) + 0x20)
    for si in range(m.w(0x9D42)):
        a = MOVING + 8 * si
        k = ia.F_ae23(m, 0xF, 0)
        m.sw(a, x0 + ia.F_ae23(m, w, 0))
        m.sw(a + 2, y0 + ia.F_ae23(m, h, 0))
        m.sw(a + 4, m.w(SPEEDS + 2 * k) * direction)
        m.sw(a + 6, m.w(IMAGES + 2 * k) + ia.F_ae23(m, 3, 0))


def stars(m):
    """0x3b07b : cut remplie (2E25), stars fixes, puis les mobiles (deplacees ; image suivante
    parmi 4 ; sorties d'un cote : nouvelle sorte, de l'other cote)."""
    d, x0, y0, x1, y1 = _desc(m)
    h = m16(y1 - y0)
    img = m.l(0x9F46)
    if hasattr(m, "ram"):
        P.tm_fill(m, d, m.b(0x2E25) & 0xFF)
    for di in range(m.w(0x9D44)):
        a = FIXED + 6 * di
        _image(m, d, m.w(a), m.w(a + 2), img, m.w(a + 4))
    for si in range(m.w(0x9D42)):
        a = MOVING + 8 * si
        _image(m, d, m.w(a), m.w(a + 2), img, m.w(a + 6))
        m.sw(a, m.w(a) + m.w(a + 4))
        i = m.w(a + 6)
        m.sw(a + 6, (i & 0xFC) + ((i + 1) % 4 if i >= -1 else -((-(i + 1)) % 4)))
        if m.w(0x2512) < 0:
            if m.w(a) < x0:
                k = ia.F_ae23(m, 0xF, 0)
                v = m.w(SPEEDS + 2 * k)
                m.sw(a, x1 - ia.F_ae23(m, v, 0))
                m.sw(a + 2, y0 + ia.F_ae23(m, h, 0))
                m.sw(a + 4, -v)
                m.sw(a + 6, m.w(IMAGES + 2 * k) + ia.F_ae23(m, 3, 0))
        elif m.w(a) > x1:
            k = ia.F_ae23(m, 0xF, 0)
            v = m.w(SPEEDS + 2 * k)
            m.sw(a + 4, v)
            m.sw(a, x0 + ia.F_ae23(m, v, 0))
            m.sw(a + 2, y0 + ia.F_ae23(m, h, 0))
            m.sw(a + 6, m.w(IMAGES + 2 * k) + ia.F_ae23(m, 3, 0))


def _image(m, d, x, y, img, i):          # (bench : step d'scrn)
    if hasattr(m, "ram"):
        P.tm_image(m, d, x, y, img, i)


def _su(m, d, x, y, img, i, scl):
    if hasattr(m, "ram"):
        P.su_draw(m, d, x, y, img, i, 0, scl, 0)


def F_3a15e(m):
    """Une image de la ceremony (B2 step sur B2) : stars, baie (BRIEFING.VGA block 9 [9AE0] : image 0
    en (9A8C, 9A8E)), cercueil (8, a l'scale 0x7000 / [9AB2], en (9AA8, 9AAA)), kept d'honneur (1,
    [9AB6], [9AB0]), volleys (7 traits : image 9 a l'scale 0x1000 / [9B0C], 9AF0 + 4 i, - 6 par image,
    finies au-dessus de la cut), images 7 et 6 en (9B16, 9B18), "THE END" (23B9 : 0x3e665) ;
    montree (0x54f8). -> True si une image est faite."""
    m.sw(0xB0, m.w(0xB0) - 1)
    if m.w(0xB0) >= 1:
        return False
    m.sw(0xB0, m.w(0xB2))
    stars(m)
    m.sw(0x9AB4, int(0x7000 / m.w(0x9AB2)))
    img = m.l(0x9AE0)
    bx, by = m.w(0x9A8C), m.w(0x9A8E)
    _image(m, SCENE, bx, by, img, 0)
    _su(m, SCENE, m.w(0x9AA8), m.w(0x9AAA), img, 8, m.w(0x9AB4))
    _image(m, SCENE, bx, by, img, 1)
    _image(m, SCENE, bx, by, img, m.w(0x9AB6))
    _image(m, SCENE, bx, by, img, m.w(0x9AB0))
    m.sw(0x9B0E, int(0x1000 / m.w(0x9B0C)))
    for si in range(7):
        a = 0x9AF0 + 4 * si
        if m.w(a) != 0:
            _su(m, SCENE, m.w(a), m.w(a + 2), img, 9, m.w(0x9B0E))
            m.sw(a, m.w(a) - 6)
            m.sw(a + 2, m.w(a + 2) - 6)
            if m.w(a + 2) < m.w(0x9EDC):
                m.sw(a, 0)
    _image(m, SCENE, m.w(0x9B16), m.w(0x9B18), img, 7)
    _image(m, SCENE, m16(m.w(0x9B16) + 0xB4), m.w(0x9B18), img, 6)
    if m.w(0x23B9):
        if hasattr(m, "ram"):
            cockpit.F_3e665(m, SCENE, 0x38, 0x2462)
        else:
            m.display(0x3E665, SCENE, 0x38, 0x2462)
    m.display(0x54F8)
    return True


# --- deroulement (0x3a385) ---------------------------------------------------------------------------
def lists(m, p):
    """Eloges (BRIEFING.000 block 0 ; fname [1E6A + 2 [9D90]] : campagne de Vega seule) : player (p
    = 1) : replies du commandant selon la series (k = 2 [239D + 2 [C256]] : decalages 4 (k + 2) et
    4 (k + 3) de l'en-head), puis l'adieu de l'ailier (0, 4) ; ailier mort (p = 0) : le commandant
    (0x30, 0x34 : conditions 30 selon l'ailier), puis l'adieu du player (0x28, 0x2C). -> (first,
    second)."""
    if m.w(0x9D90) != 0:
        raise ia.NonModelise("funeral : fname des eloges [1E6A + 2 [9D90]]")
    b = mission.block(briefing.FILE, 0)
    if p:
        k = 2 * m.w(0x239D + 2 * mission._s8(m.b(0xC256)))
        return (briefing.replies_block(b, 4 * (k + 2), 4 * (k + 3)),
                briefing.replies_block(b, 0, 4))
    return briefing.replies_block(b, 0x30, 0x34), briefing.replies_block(b, 0x28, 0x2C)


def _text(m, addr, *args):               # 0x109b2 inside le contexte des sub-titres (A82A)
    if hasattr(m, "ram"):
        T.F_109b2(m, cockpit.string_ds(m, addr), *args)
    else:
        m.display(0x109B2, addr, *args)


def _fill(m, desc, col):
    if hasattr(m, "ram"):
        P.tm_fill(m, desc, m.b(col) & 0xFF)


def _images(m, n):
    """n calls de 0x3a15e (images faites : m.image)."""
    for _ in range(n):
        if F_3a15e(m):
            m.image()


def _sound(m, addr, v):
    cockpit.sound(m, addr, getattr(m, "ds", 0), 0, 0x7F, 0x64, v, 0xA)


def begin(m, p):
    """0x3a385 jusqu'au first eulogy : music (0x3f764, 0x7eeb ; outside model), 7732 = 1, eloges
    (BRIEFING.000 block 0 loaded), 23B9 = 0 ("THE END" cache), player : 9D60 = fname 9 block 1 ; scene
    (0x542b ; buffer 9ED6 = l'scrn a partir de la line 24 sur le Falcon), cercueil (9AA8, 9AAA :
    0xB4, 0x46 ; scale 0x7000 / [9AB2] : 0x70), baie en (9A8C, 9A8E) = (0, 0), images 7 et 6 en
    (0x1E, 0), volleys (9B0C = 0x10, 7 traits 9AF0 effaces), kept d'honneur (9AB6 = 2, 9AB0 = 4) ;
    sub-titres (0x54aa), scenery de la series 0 (0x3eeda : [9F46], les stars), BRIEFING.VGA block 9 en
    [9AE0] ; scene remplie (2E25), field d'stars (0x3af36 : 16 mobiles to la gauche). -> eloges
    (first, second)."""
    m.display(0x3F764, 0x20)
    m.sw(0x7732, 1)
    m.display(0x7EEB, 0x20, 1, 0)
    reps = lists(m, p)
    m.display_l(0x72DB, m.w(0x1E6A + 2 * m.w(0x9D90)), 0, 0)
    m.sw(0x23B9, 0)
    if p:
        m.sl(0x9D60, m.display_l(0x72DB, 9, 1, 0))
    m.display(0x542B)
    for a, v in ((0x9AA8, 0xB4), (0x9AAA, 0x46), (0x9A8E, 0), (0x9A8C, 0), (0x9B16, 0x1E), (0x9B18, 0),
                 (0x9AB2, 0x70), (0x9B0C, 0x10), (0x9AB6, 2), (0x9AB0, 4)):
        m.sw(a, v)
    for di in range(7):
        m.sw(0x9AF0 + 4 * di, 0)
    mission.F_54aa(m)
    m.display(0x3EEDA, 0)
    m.sl(0x9AE0, m.display_l(0x72DB, 4, 9, 0))
    _fill(m, SCENE, 0x2E25)
    stars_init(m, SCENE, -1, 0x10)
    return reps


def eulogy_start(m):
    """0x34b2e (mode 3) before les replies : [9770] = 3 (bgs des gros plans : 2E25), aucun parleur
    (9886 : colour du first)."""
    m.sw(0x9770, 3)


def eulogy_end(m):
    """0x34b2e after les replies : sub-title efface (A98E rempli de 2E16), visage et eyes rendus
    (0x34af1 : 9890, 9888) ; contexte de wctext des scenes (A82A ; Falcon : celui des sub-titres des
    replies, LOCALS, before)."""
    _fill(m, 0xA98E, 0x2E16)
    T.F_d820(m, 0xA82A)
    for a in (0x9890, 0x9888):
        m.boundary(0x70C4, a, 0)
        m.sl(a, 0)


def ceremony(m):
    """Apres le first eulogy : scene (2E25) et sub-title (2E16) effaces ; 10 images ; "Company..."
    (colour 2E18), 15 images ; "Atten-SHUN!" (sound 0x636 a la premiere des 10 images) ; kept
    d'honneur au kept-a-vous (9AB6 = 3), 10 images ; "Prepare arms!", 10 images ; armes presentees
    (9AB0 = 5 ; sound 0x60e), 10 images. (B0 = 1 before chaque group ; une touche abrege : outside
    model.)"""
    _fill(m, SCENE, 0x2E25)
    _fill(m, 0xA98E, 0x2E16)
    m.sw(0xB0, 1)
    _images(m, 0xA)
    _text(m, 0x2475, 0, 0xA0, m.b(0x2E18) & 0xFF)
    m.sw(0xB0, 1)
    _images(m, 0xF)
    _fill(m, 0xA98E, 0x2E16)
    m.sw(0xB0, 1)
    _text(m, 0x2488, 0, 0xA0)
    for si in range(0xA):
        if F_3a15e(m):
            m.image()
        if si == 0:
            _sound(m, 0x636, 1)
    m.sw(0x9AB6, 3)
    m.sw(0xB0, 1)
    _images(m, 0xA)
    _fill(m, 0xA98E, 0x2E16)
    m.sw(0xB0, 1)
    _text(m, 0x249A, 0, 0xA0)
    _images(m, 0xA)
    m.sw(0x9AB0, 5)
    m.sw(0xB0, 1)
    for si in range(0xA):
        if F_3a15e(m):
            m.image()
        if si == 0:
            _sound(m, 0x60E, 1)


def _advance(m, q):
    """Le cercueil s'eloigne (after la premiere salve) : 9AA8 - 1, 9AAA - 1 si 9AA8 est pair,
    scale 9AB2 + 1 ; passe x 0xA0 : la baie (9A8C + 1) et les images 7 et 6 (9B16 + 2) suivent."""
    if q > 0:
        m.sw(0x9AA8, m.w(0x9AA8) - 1)
        if m.w(0x9AA8) % 2 == 0:
            m.sw(0x9AAA, m.w(0x9AAA) - 1)
        m.sw(0x9AB2, m.w(0x9AB2) + 1)
        if m.w(0x9AA8) < 0xA0:
            m.sw(0x9A8C, m.w(0x9A8C) + 1)
            m.sw(0x9B16, m.w(0x9B16) + 2)


def volleys(m, p):
    """Apres le second eulogy : scene effacee (2E25) ; trois volleys (q) : "Fire!" (colour 2E18 ; sound
    0x606 a la deuxieme), 10 images, sub-title efface ; 7 traits (table 2383 + baie, scale 0x10 :
    9B0C + 1 a chaque image ; sound 0x5fe), 24 images ; le cercueil advance a partir de la deuxieme
    (_advance). Puis il s'eloigne (0xc942 : music) jusqu'a la 160e image (sur le Falcon : 772C = 0 ;
    sinon over de la music, 0x7f2e) ; player : "THE END" a partir de la 110e (23B9). Fin : 9D60 render
    (player), eloges et images rendus, scenery render (0x3ef82), font 0 rendue, scene rendue (0x5490),
    fade a la colour 2E16 (0xee9b), scrn rempli, palette rendue ; music (outside model)."""
    _fill(m, SCENE, 0x2E25)
    for q in range(3):
        _fill(m, 0xA98E, 0x2E16)
        _text(m, 0x24AE, 0, 0xA0, m.b(0x2E18) & 0xFF)
        if q == 1:
            _sound(m, 0x606, 2)
        m.sw(0xB0, 1)
        for _ in range(0xA):
            if F_3a15e(m):
                m.image()
            _advance(m, q)
        _fill(m, 0xA98E, 0x2E16)
        m.sw(0x9B0C, 0x10)
        for di in range(7):
            m.sw(0x9AF0 + 4 * di, m.w(0x2383 + 4 * di) + m.w(0x9A8C))
            m.sw(0x9AF2 + 4 * di, m.w(0x2385 + 4 * di) + m.w(0x9A8E))
        _sound(m, 0x5FE, 1)
        m.sw(0xB0, 1)
        for _ in range(0x18):
            if F_3a15e(m):
                m.image()
            _advance(m, q)
            m.sw(0x9B0C, m.w(0x9B0C) + 1)
    si = 0
    m.sw(0xB0, 1)
    m.display(0xC942, 0, 0, 0)
    while True:
        if F_3a15e(m):
            m.image()
        m.sw(0x9AA8, m.w(0x9AA8) - 1)    # (la baie et les images 7 et 6 suivent without condition)
        if m.w(0x9AA8) % 2 == 0:
            m.sw(0x9AAA, m.w(0x9AAA) - 1)
        m.sw(0x9AB2, m.w(0x9AB2) + 1)
        m.sw(0x9A8C, m.w(0x9A8C) + 1)
        m.sw(0x9B16, m.w(0x9B16) + 2)
        m.sw(0x9B0C, m.w(0x9B0C) + 1)
        si += 1
        if si == 0x6E and p:
            m.sw(0x23B9, 1)
        c = m.w(0x772C)
        if c == 0 or m.w(0x652) == 0 or c == 3:
            if si > 0xA0:
                break
        elif m.display(0x7F2E):
            break
    if p:
        m.boundary(0x70C4, 0x9D60, 0)
        m.sl(0x9D60, 0)
    m.display(0x10612, 0)
    m.display(0x10612, m.l(0x9AE0))
    mission.F_3ef82(m)
    m.display(0x7550, 0)
    m.display(0x5490)
    m.display(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    _fill(m, 0x9EA2, 0x2E16)
    m.display(0xCC00)
    for off in (0xA318, 0xE86E):
        m.display(off)
    m.sw(0x7732, 0)
    m.display(0x7F11)
    m.display(0x3F70E)
    m.display(0x3F7B4, 0x20)


def F_3a385(m, p):
    """Funerailles (p = 1 : du player ; 0 : d'un ailier mort, 9E42), d'un seul tenant : begin, first
    eulogy, ceremony, second eulogy, volleys (images : m.image ; replies : briefing.play)."""
    a, b = begin(m, p)
    for reps in (a, b):
        eulogy(m, reps)
        if reps is a:
            ceremony(m)
    volleys(m, p)


def eulogy(m, reps):
    """0x34b2e (3, replies) : conditions (briefing.rest), chaque reply jouee (images : m.image)."""
    eulogy_start(m)
    prev = None
    for j in briefing.rest(m, reps):
        for e in briefing.play(m, reps[j], prev):
            if e == briefing.IMAGE:
                m.image()
        prev = briefing.scene_played(reps[j], prev)
    eulogy_end(m)
