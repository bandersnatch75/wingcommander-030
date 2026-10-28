#!/usr/bin/env python3
# Funerailles (0x3a385 : du joueur apres sa mort, ou d'un ailier mort pendant la mission) : modele des
# fonctions de l'original, memes conventions que mission.py (Mem : DGROUP en petit-boutiste ; frontieres
# : m.affichage). Ceremonie dans la baie de lancement (BRIEFING.VGA bloc 9 en [9AE0]) devant un champ
# d'etoiles (0x3af36 / 0x3b07b, images du decor de la serie [9F46]) ; eloges joues par le moteur du
# briefing (0x34b2e, mode 3 ; repliques de BRIEFING.000 bloc 0 ; scene 17 : la ceremonie, 0x3a314).
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import briefing  # noqa: E402
import cockpit  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import pilotes as P  # noqa: E402
import texte as T  # noqa: E402
from ia import m16  # noqa: E402

SCENE = 0x9ED6
FIXES, MOBILES = 0x9D06, 0x9C86          # etoiles : fixes (x, y, image : 6 octets), mobiles (x, y, dx,
VITESSES, IMAGES = 0x24D2, 0x24F2        #  image : 8 octets) ; par sorte : vitesse, premiere image


def _desc(m):
    d = m.w(0x9D56) & 0xFFFF
    return d, m.w(d + 4), m.w(d + 6), m.w(d + 8), m.w(d + 0xA)


def etoiles_init(m, desc, sens, n):
    """0x3af36 : champ d'etoiles dans desc : 10 n / 16 fixes (images 0x20 a 0x25) et n mobiles (sorte
    0 a 15 : vitesse [24D2] x sens, image [24F2] + 0 a 3), places au hasard dans la decoupe."""
    m.sw(0x9D56, desc)
    m.sw(0x2512, sens)
    _, x0, y0, x1, y1 = _desc(m)
    w, h = m16(x1 - x0), m16(y1 - y0)
    m.sw(0x9D44, int(n * 10 / 16))
    m.sw(0x9D42, int(m16(n << 4) / 16))
    for di in range(m.w(0x9D44)):
        a = FIXES + 6 * di
        m.sw(a, ia.F_ae23(m, w, 0))
        m.sw(a + 2, ia.F_ae23(m, h, 0))
        m.sw(a + 4, ia.F_ae23(m, 5, 0) + 0x20)
    for si in range(m.w(0x9D42)):
        a = MOBILES + 8 * si
        k = ia.F_ae23(m, 0xF, 0)
        m.sw(a, x0 + ia.F_ae23(m, w, 0))
        m.sw(a + 2, y0 + ia.F_ae23(m, h, 0))
        m.sw(a + 4, m.w(VITESSES + 2 * k) * sens)
        m.sw(a + 6, m.w(IMAGES + 2 * k) + ia.F_ae23(m, 3, 0))


def etoiles(m):
    """0x3b07b : decoupe remplie (2E25), etoiles fixes, puis les mobiles (deplacees ; image suivante
    parmi 4 ; sorties d'un cote : nouvelle sorte, de l'autre cote)."""
    d, x0, y0, x1, y1 = _desc(m)
    h = m16(y1 - y0)
    img = m.l(0x9F46)
    if hasattr(m, "ram"):
        P.tm_remplir(m, d, m.b(0x2E25) & 0xFF)
    for di in range(m.w(0x9D44)):
        a = FIXES + 6 * di
        _image(m, d, m.w(a), m.w(a + 2), img, m.w(a + 4))
    for si in range(m.w(0x9D42)):
        a = MOBILES + 8 * si
        _image(m, d, m.w(a), m.w(a + 2), img, m.w(a + 6))
        m.sw(a, m.w(a) + m.w(a + 4))
        i = m.w(a + 6)
        m.sw(a + 6, (i & 0xFC) + ((i + 1) % 4 if i >= -1 else -((-(i + 1)) % 4)))
        if m.w(0x2512) < 0:
            if m.w(a) < x0:
                k = ia.F_ae23(m, 0xF, 0)
                v = m.w(VITESSES + 2 * k)
                m.sw(a, x1 - ia.F_ae23(m, v, 0))
                m.sw(a + 2, y0 + ia.F_ae23(m, h, 0))
                m.sw(a + 4, -v)
                m.sw(a + 6, m.w(IMAGES + 2 * k) + ia.F_ae23(m, 3, 0))
        elif m.w(a) > x1:
            k = ia.F_ae23(m, 0xF, 0)
            v = m.w(VITESSES + 2 * k)
            m.sw(a + 4, v)
            m.sw(a, x0 + ia.F_ae23(m, v, 0))
            m.sw(a + 2, y0 + ia.F_ae23(m, h, 0))
            m.sw(a + 6, m.w(IMAGES + 2 * k) + ia.F_ae23(m, 3, 0))


def _image(m, d, x, y, img, i):          # (banc : pas d'ecran)
    if hasattr(m, "ram"):
        P.tm_image(m, d, x, y, img, i)


def _su(m, d, x, y, img, i, ech):
    if hasattr(m, "ram"):
        P.su_dessiner(m, d, x, y, img, i, 0, ech, 0)


def F_3a15e(m):
    """Une image de la ceremonie (B2 pas sur B2) : etoiles, baie (BRIEFING.VGA bloc 9 [9AE0] : image 0
    en (9A8C, 9A8E)), cercueil (8, a l'echelle 0x7000 / [9AB2], en (9AA8, 9AAA)), garde d'honneur (1,
    [9AB6], [9AB0]), salves (7 traits : image 9 a l'echelle 0x1000 / [9B0C], 9AF0 + 4 i, - 6 par image,
    finies au-dessus de la decoupe), images 7 et 6 en (9B16, 9B18), "THE END" (23B9 : 0x3e665) ;
    montree (0x54f8). -> True si une image est faite."""
    m.sw(0xB0, m.w(0xB0) - 1)
    if m.w(0xB0) >= 1:
        return False
    m.sw(0xB0, m.w(0xB2))
    etoiles(m)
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
            m.affichage(0x3E665, SCENE, 0x38, 0x2462)
    m.affichage(0x54F8)
    return True


# --- deroulement (0x3a385) ---------------------------------------------------------------------------
def listes(m, p):
    """Eloges (BRIEFING.000 bloc 0 ; fichier [1E6A + 2 [9D90]] : campagne de Vega seule) : joueur (p
    = 1) : repliques du commandant selon la serie (k = 2 [239D + 2 [C256]] : decalages 4 (k + 2) et
    4 (k + 3) de l'en-tete), puis l'adieu de l'ailier (0, 4) ; ailier mort (p = 0) : le commandant
    (0x30, 0x34 : conditions 30 selon l'ailier), puis l'adieu du joueur (0x28, 0x2C). -> (premier,
    second)."""
    if m.w(0x9D90) != 0:
        raise ia.NonModelise("funerailles : fichier des eloges [1E6A + 2 [9D90]]")
    b = mission.bloc(briefing.FICHIER, 0)
    if p:
        k = 2 * m.w(0x239D + 2 * mission._s8(m.b(0xC256)))
        return (briefing.repliques_bloc(b, 4 * (k + 2), 4 * (k + 3)),
                briefing.repliques_bloc(b, 0, 4))
    return briefing.repliques_bloc(b, 0x30, 0x34), briefing.repliques_bloc(b, 0x28, 0x2C)


def _texte(m, adr, *args):               # 0x109b2 dans le contexte des sous-titres (A82A)
    if hasattr(m, "ram"):
        T.F_109b2(m, cockpit.chaine_ds(m, adr), *args)
    else:
        m.affichage(0x109B2, adr, *args)


def _remplir(m, desc, coul):
    if hasattr(m, "ram"):
        P.tm_remplir(m, desc, m.b(coul) & 0xFF)


def _images(m, n):
    """n appels de 0x3a15e (images faites : m.image)."""
    for _ in range(n):
        if F_3a15e(m):
            m.image()


def _son(m, adr, v):
    cockpit.son(m, adr, getattr(m, "ds", 0), 0, 0x7F, 0x64, v, 0xA)


def debut(m, p):
    """0x3a385 jusqu'au premier eloge : musique (0x3f764, 0x7eeb ; hors modele), 7732 = 1, eloges
    (BRIEFING.000 bloc 0 charge), 23B9 = 0 ("THE END" cache), joueur : 9D60 = fichier 9 bloc 1 ; scene
    (0x542b ; tampon 9ED6 = l'ecran a partir de la ligne 24 sur le Falcon), cercueil (9AA8, 9AAA :
    0xB4, 0x46 ; echelle 0x7000 / [9AB2] : 0x70), baie en (9A8C, 9A8E) = (0, 0), images 7 et 6 en
    (0x1E, 0), salves (9B0C = 0x10, 7 traits 9AF0 effaces), garde d'honneur (9AB6 = 2, 9AB0 = 4) ;
    sous-titres (0x54aa), decor de la serie 0 (0x3eeda : [9F46], les etoiles), BRIEFING.VGA bloc 9 en
    [9AE0] ; scene remplie (2E25), champ d'etoiles (0x3af36 : 16 mobiles vers la gauche). -> eloges
    (premier, second)."""
    m.affichage(0x3F764, 0x20)
    m.sw(0x7732, 1)
    m.affichage(0x7EEB, 0x20, 1, 0)
    reps = listes(m, p)
    m.affichage_l(0x72DB, m.w(0x1E6A + 2 * m.w(0x9D90)), 0, 0)
    m.sw(0x23B9, 0)
    if p:
        m.sl(0x9D60, m.affichage_l(0x72DB, 9, 1, 0))
    m.affichage(0x542B)
    for a, v in ((0x9AA8, 0xB4), (0x9AAA, 0x46), (0x9A8E, 0), (0x9A8C, 0), (0x9B16, 0x1E), (0x9B18, 0),
                 (0x9AB2, 0x70), (0x9B0C, 0x10), (0x9AB6, 2), (0x9AB0, 4)):
        m.sw(a, v)
    for di in range(7):
        m.sw(0x9AF0 + 4 * di, 0)
    mission.F_54aa(m)
    m.affichage(0x3EEDA, 0)
    m.sl(0x9AE0, m.affichage_l(0x72DB, 4, 9, 0))
    _remplir(m, SCENE, 0x2E25)
    etoiles_init(m, SCENE, -1, 0x10)
    return reps


def eloge_debut(m):
    """0x34b2e (mode 3) avant les repliques : [9770] = 3 (fonds des gros plans : 2E25), aucun parleur
    (9886 : couleur du premier)."""
    m.sw(0x9770, 3)


def eloge_fin(m):
    """0x34b2e apres les repliques : sous-titre efface (A98E rempli de 2E16), visage et yeux rendus
    (0x34af1 : 9890, 9888) ; contexte de texte des scenes (A82A ; Falcon : celui des sous-titres des
    repliques, LOCAUX, avant)."""
    _remplir(m, 0xA98E, 0x2E16)
    T.F_d820(m, 0xA82A)
    for a in (0x9890, 0x9888):
        m.frontiere(0x70C4, a, 0)
        m.sl(a, 0)


def ceremonie(m):
    """Apres le premier eloge : scene (2E25) et sous-titre (2E16) effaces ; 10 images ; "Company..."
    (couleur 2E18), 15 images ; "Atten-SHUN!" (son 0x636 a la premiere des 10 images) ; garde
    d'honneur au garde-a-vous (9AB6 = 3), 10 images ; "Prepare arms!", 10 images ; armes presentees
    (9AB0 = 5 ; son 0x60e), 10 images. (B0 = 1 avant chaque groupe ; une touche abrege : hors
    modele.)"""
    _remplir(m, SCENE, 0x2E25)
    _remplir(m, 0xA98E, 0x2E16)
    m.sw(0xB0, 1)
    _images(m, 0xA)
    _texte(m, 0x2475, 0, 0xA0, m.b(0x2E18) & 0xFF)
    m.sw(0xB0, 1)
    _images(m, 0xF)
    _remplir(m, 0xA98E, 0x2E16)
    m.sw(0xB0, 1)
    _texte(m, 0x2488, 0, 0xA0)
    for si in range(0xA):
        if F_3a15e(m):
            m.image()
        if si == 0:
            _son(m, 0x636, 1)
    m.sw(0x9AB6, 3)
    m.sw(0xB0, 1)
    _images(m, 0xA)
    _remplir(m, 0xA98E, 0x2E16)
    m.sw(0xB0, 1)
    _texte(m, 0x249A, 0, 0xA0)
    _images(m, 0xA)
    m.sw(0x9AB0, 5)
    m.sw(0xB0, 1)
    for si in range(0xA):
        if F_3a15e(m):
            m.image()
        if si == 0:
            _son(m, 0x60E, 1)


def _avance(m, q):
    """Le cercueil s'eloigne (apres la premiere salve) : 9AA8 - 1, 9AAA - 1 si 9AA8 est pair,
    echelle 9AB2 + 1 ; passe x 0xA0 : la baie (9A8C + 1) et les images 7 et 6 (9B16 + 2) suivent."""
    if q > 0:
        m.sw(0x9AA8, m.w(0x9AA8) - 1)
        if m.w(0x9AA8) % 2 == 0:
            m.sw(0x9AAA, m.w(0x9AAA) - 1)
        m.sw(0x9AB2, m.w(0x9AB2) + 1)
        if m.w(0x9AA8) < 0xA0:
            m.sw(0x9A8C, m.w(0x9A8C) + 1)
            m.sw(0x9B16, m.w(0x9B16) + 2)


def salves(m, p):
    """Apres le second eloge : scene effacee (2E25) ; trois salves (q) : "Fire!" (couleur 2E18 ; son
    0x606 a la deuxieme), 10 images, sous-titre efface ; 7 traits (table 2383 + baie, echelle 0x10 :
    9B0C + 1 a chaque image ; son 0x5fe), 24 images ; le cercueil avance a partir de la deuxieme
    (_avance). Puis il s'eloigne (0xc942 : musique) jusqu'a la 160e image (sur le Falcon : 772C = 0 ;
    sinon fin de la musique, 0x7f2e) ; joueur : "THE END" a partir de la 110e (23B9). Fin : 9D60 rendu
    (joueur), eloges et images rendus, decor rendu (0x3ef82), police 0 rendue, scene rendue (0x5490),
    fondu a la couleur 2E16 (0xee9b), ecran rempli, palette rendue ; musique (hors modele)."""
    _remplir(m, SCENE, 0x2E25)
    for q in range(3):
        _remplir(m, 0xA98E, 0x2E16)
        _texte(m, 0x24AE, 0, 0xA0, m.b(0x2E18) & 0xFF)
        if q == 1:
            _son(m, 0x606, 2)
        m.sw(0xB0, 1)
        for _ in range(0xA):
            if F_3a15e(m):
                m.image()
            _avance(m, q)
        _remplir(m, 0xA98E, 0x2E16)
        m.sw(0x9B0C, 0x10)
        for di in range(7):
            m.sw(0x9AF0 + 4 * di, m.w(0x2383 + 4 * di) + m.w(0x9A8C))
            m.sw(0x9AF2 + 4 * di, m.w(0x2385 + 4 * di) + m.w(0x9A8E))
        _son(m, 0x5FE, 1)
        m.sw(0xB0, 1)
        for _ in range(0x18):
            if F_3a15e(m):
                m.image()
            _avance(m, q)
            m.sw(0x9B0C, m.w(0x9B0C) + 1)
    si = 0
    m.sw(0xB0, 1)
    m.affichage(0xC942, 0, 0, 0)
    while True:
        if F_3a15e(m):
            m.image()
        m.sw(0x9AA8, m.w(0x9AA8) - 1)    # (la baie et les images 7 et 6 suivent sans condition)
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
        elif m.affichage(0x7F2E):
            break
    if p:
        m.frontiere(0x70C4, 0x9D60, 0)
        m.sl(0x9D60, 0)
    m.affichage(0x10612, 0)
    m.affichage(0x10612, m.l(0x9AE0))
    mission.F_3ef82(m)
    m.affichage(0x7550, 0)
    m.affichage(0x5490)
    m.affichage(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    _remplir(m, 0x9EA2, 0x2E16)
    m.affichage(0xCC00)
    for off in (0xA318, 0xE86E):
        m.affichage(off)
    m.sw(0x7732, 0)
    m.affichage(0x7F11)
    m.affichage(0x3F70E)
    m.affichage(0x3F7B4, 0x20)


def F_3a385(m, p):
    """Funerailles (p = 1 : du joueur ; 0 : d'un ailier mort, 9E42), d'un seul tenant : debut, premier
    eloge, ceremonie, second eloge, salves (images : m.image ; repliques : briefing.jouer)."""
    a, b = debut(m, p)
    for reps in (a, b):
        eloge(m, reps)
        if reps is a:
            ceremonie(m)
    salves(m, p)


def eloge(m, reps):
    """0x34b2e (3, repliques) : conditions (briefing.suite), chaque replique jouee (images : m.image)."""
    eloge_debut(m)
    prec = None
    for j in briefing.suite(m, reps):
        for e in briefing.jouer(m, reps[j], prec):
            if e == briefing.IMAGE:
                m.image()
        prec = briefing.scene_jouee(reps[j], prec)
    eloge_fin(m)
