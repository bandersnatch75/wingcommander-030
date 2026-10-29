#!/usr/bin/env python3
# Preparation d'une mission du TrainSim (docs/analysis.md, "Preparation d'une mission") : modele des
# fonctions de l'original, memes noms (F_xxxxx) et memes conventions que ia.py (Mem : DGROUP en
# petit-boutiste). Verifie par verif_ia.py -p (crochets poses avant le clic sur l'adversaire).
# Hors modele (frontieres, ecritures relevees puis rejouees comme les affichages) : chargement et
# liberation des blocs des fichiers (0x72db, 0x10612), images des classes et du cockpit (0x307f9,
# 0x3eeda, 0x3f587, 0x3e96f, 0x3f068).
import struct
from pathlib import Path

import ia
import vol
from ia import m16, s32, ldiv
from conteneur import blocs

GAMEDAT = Path(__file__).resolve().parents[2] / "orig/gog/GAMEDAT"
_BLOCS = {}


def bloc(nom, n):
    """Bloc n (decompresse) du fichier nom de GAMEDAT (copie du joueur)."""
    nom = nom.upper()
    if nom not in _BLOCS:
        _BLOCS[nom] = [b[3] for b in blocs((GAMEDAT / nom).read_bytes())]
    return _BLOCS[nom][n]


def chaine(m, a):
    s = bytearray()
    while m.d[a & 0xFFFF]:
        s.append(m.d[a & 0xFFFF])
        a += 1
    return s.decode("latin-1")


def fichier(m, n):
    """Nom du fichier n : table des fichiers (DGROUP, [8A54] + 16 n : nom, puis disque...)."""
    return chaine(m, m.w(0x8A54) + 16 * n)


def F_3601a(m, a, b):
    """Donnees de la mission b de la serie a, lues dans le fichier des missions (nom en DGROUP,
    numero en 1E6E + 2 x [9D90] : MODULE.000...) : fiche (955C, 0x18), 16 vagues (687C, 0x4D
    chacune), 9156 (0x400), 32 pilotes (6E80, 0x2A chacun), 959C (0x28), 9574 (0x28, par serie)."""
    nom = fichier(m, m.w(0x1E6E + 2 * m.w(0x9D90)))
    for k, (off, n, dest) in enumerate((
            ((4 * a + b) * 0x18, 0x18, 0x955C),
            ((64 * a + 16 * b) * 0x4D, 0x4D0, 0x687C),
            ((a << 12) + (b << 10), 0x400, 0x9156),
            ((128 * a + 32 * b) * 0x2A, 0x540, 0x6E80),
            ((4 * a + b) * 0x28, 0x28, 0x959C),
            (a * 0x28, 0x28, 0x9574))):
        m.affichage(0x72DB)              # (chargement du bloc k)
        d = bloc(nom, k)[off:off + n]
        m.d[dest:dest + n] = d
        m.affichage(0x10612)             # (liberation)


def F_3f51e(m, a):
    """Objets remis a zero (0x286e6, 0 a 63) et variables du vol ; images (hors modele)."""
    if m.w(0x2E12) == 1:
        return
    m.sw(0x2E12, 1)
    m.sb(0x3BEE, -1)
    for i in range(0x40):
        ia.F_286e6(m, i)
    m.sw(0xC752, 0)
    m.sw(0xC0B8, 0)
    m.sw(0x3BCE, 0)
    m.sw(0x6643, 0)
    m.sw(0x6626, -1)
    m.sw(0x662A, -1)
    m.sw(0x662E, -1)
    for k in range(4):
        m.sb(0xC13A + 0xD * k, -1)
    m.affichage(0x3EEDA, a)
    m.affichage(0x3F587)


def F_46068(m, p):
    """Vague de la mission qui contient la fiche de pilote p : la premiere active (octet +0x1E =
    1), sinon la vague active qui precede la premiere qui la contient ; -1 si aucune."""
    prem = -1
    for v in range(16):
        f = 0x687C + 0x4D * v
        for k in range(10):
            if m.w(f + 0x39 + 2 * k) == p:
                if m.b(f + 0x1E) == 1:
                    return v
                if prem == -1:
                    prem = v
    if prem == -1:
        return -1
    v = prem
    while m.b(0x687C + 0x4D * v + 0x1E) > 1:
        v -= 1
    return v


def F_319f2(m, ax, ay, x, z):           # point de la carte (x / 100 / 256, z / 100 / 256)
    m.sw(ax, m16(ldiv(x, 100) >> 8))
    m.sw(ay, m16(ldiv(z, 100) >> 8))
    if m.w(0x1114):
        raise ia.NonModelise("carte agrandie (0x319c3)")


def F_31c3e(m):
    """Points de navigation de la mission (fiches de 0x40 octets en 9156, fin : -1) -> table de
    0x19 octets en D256 (x, y de la carte, type, indice, pointeurs, position) ; points
    selectionnables en C462 ; choix du premier (0x229d5)."""
    m.sw(0x1114, 0)                      # 0x3198e(0)
    m.sb(0xBD18, 0)
    si, di = 0, 0x9156
    loc = [0, 0, 0]
    bp6 = 0
    while m.w(di) != -1:
        t = m.w(di)
        p = m.w(di + 2)
        n = m.b(0xBD18)
        r = 0x19 * n
        m.sb(0xD25E + r, 0)
        if 0 <= t <= 4:
            if t == 0:
                loc = m.vec(0x689B + 0x4D * p)
                bp6 = 0x687C + 0x4D * p
            else:
                f = 0x6E80 + 0x2A * p
                bp6 = m.w(0x49DC + 0x6F * m.w(f))
                loc = [s32(u + v) for u, v in zip(m.vec(0x689B + 0x4D * m.b(f + 8)), m.vec(f + 9))]
            m.sb(0xC462 + si, n)
            si += 1
        m.sw(0xD25B + r, t)
        m.sb(0xD25D + r, m.b(di + 2))
        m.sw(0xD261 + r, di + 4)
        m.svec(0xD263 + r, loc)
        F_319f2(m, 0xD256 + r, 0xD258 + r, loc[0], loc[2])
        m.sw(0xD25F + r, bp6)
        m.sb(0xBD18, m.b(0xBD18) + 1)
        di += 0x40
    m.sb(0xC462 + si, -1)
    m.sw(0xD25B + 0x19 * m.b(0xBD18), -1)
    m.sb(0xC684, 0)
    m.sb(0x660D, 0)
    if m.b(0xBD18):
        while not F_229d5(m, m.b(0xC684)):         # (premier point selectionnable)
            m.sb(0xC684, m.b(0xC684) + 1)


def F_30627(m):
    """Vaisseaux de la mission : le joueur (fiche 9560), puis les fiches 9562.. (8) dont le
    pilote est disponible et la vague active ; points de navigation ; 8CF4 = premiere fiche de
    type 8."""
    for a in (0xC27E, 0x9D94, 0x9E16, 0x9E12, 0x9E42, 0x9E2C):
        m.sw(a, 0)
    di = m.w(0x9560)
    f = 0x6E80 + 0x2A * di
    m.sw(0xC242, m.w(f))
    m.affichage(0x307F9, m.w(0xC242), 0)  # (images de la classe du joueur)
    ia.F_2cacc(m, 0, m.w(0xC242), -1)
    m.sb(f + 8, m.b(0x955C))
    if m.w(0x3077) == 0 and m.w(0xC0) != -1:
        m.sb(f + 8, m.b(0xC0))
    ia.F_314aa(m, 0, di, -1)
    for k in range(9):
        m.sb(0xD24C + k, 0)
    m.sw(0xD92, 1)
    m.sw(0x662C, -1)
    for k in range(8):
        p = m.w(0x9562 + 2 * k)
        if p == -1:
            continue
        v = m.w(0x6E80 + 0x2A * p + 0x20)
        if not ia.F_30538(m, v):
            continue
        if F_46068(m, p) != -1:
            continue
        ia.F_3166d(m, p, m.w(0x955C))
        if m.w(0x662C) == -1 and 4 < v < 14:
            m.sw(0x662C, m.w(0x6607))
    m.sw(0xD92, 0)
    F_31c3e(m)
    n = 0
    if getattr(m, "falcon", False):      # Falcon : parmi les 32 fiches de la mission (l'original
        while n < 32 and m.w(0x6E80 + 0x2A * n) != 8:   # va au-dela, jusqu'a faire le tour du
            n += 1                                      # segment ; 8CF4 ne sert pas au TrainSim)
        if n == 32:
            n = -1
    else:
        while m.w(0x6E80 + 0x2A * n) != 8:
            n += 1
    m.sw(0x8CF4, n)
    m.sb(0xC9C, 0)
    m.sw(0x6641, 0)


def F_305c7(m, a, b):
    """Preparation de la mission b de la serie a (TrainSim : depuis l'ecran du choix)."""
    F_3601a(m, a, b)
    F_3f51e(m, a)
    r = m.affichage_l(0x3E96F, 0x2D22, 0, m.l(0x9D7E))   # (images, dans la memoire libre : rend
                                                          #  ce qu'il en reste)
    m.sl(0x9D88, r)
    m.sl(0x5D57, m.l(0x5CE8))
    F_30627(m)
    m.affichage(0x3F068, 4 if a == 0 else m.w(0xC242))   # (cockpit de la classe : hors modele)


# --- debut de la boucle du vol (0x6e29, avant le premier tour) ------------------------------------
def F_3f6f7(m):
    m.sw(0x65A, 1)
    m.sw(0x656, 1)
    m.sw(0x658, 0)


from asteroides import F_4879a, F_487be  # noqa: E402  (objets du champ rendus)


def F_22fc2(m, n):                       # point de navigation n : un vaisseau (types 1 a 4) ?
    return 1 if m.w(0xD25B + 0x19 * n) in (1, 2, 3, 4) else 0


def F_45f74(m, p):                       # fiche de pilote p absente ou detruite (+0x26 = 3)
    return 1 if p == -1 or m.b(0x6E80 + 0x2A * p + 0x26) == 3 else 0


def F_460dc(m, p, out):
    """Position du vaisseau de la fiche p : le vaisseau en vol, sinon le point de navigation de
    sa vague + son decalage (1), sinon (absent, ou dans aucune vague) 0 et un vecteur nul."""
    s = ia.F_45353(m, p)
    if s != -1:
        m.svec(out, m.vec(ia.pv(s)))
        return 1
    if F_45f74(m, p):
        return 0
    v = F_46068(m, p)
    if v != -1:
        m.svec(out, [s32(a + b) for a, b in zip(m.vec(0x689B + 0x4D * v), m.vec(0x6E89 + 0x2A * p))])
        return 1
    m.svec(out, [0, 0, 0])
    return 0


def F_228ee(m, n):
    """Point de navigation n a sauter : nom (D25F, D261 : chaines) commencant par '.', vaisseau de
    pilote nomme ([6EA6] de sa fiche), ou le dernier point de la table est un point du joueur
    (type 0) et le point n est un vaisseau de type 7 present."""
    r = 0x19 * n
    if m.b(m.w(0xD25F + r)) == 0x2E or m.b(m.w(0xD261 + r)) == 0x2E:
        return 1
    p = m.b(0xD25D + r)
    if F_22fc2(m, n) and m.b(0x6EA6 + 0x2A * p) != 0:
        return 1
    if F_22fc2(m, n) and m.w(0xD25B + 0x19 * m.b(0xBD18)) == 0:
        j = ia.F_45353(m, p)
        if m.w(0x6E86 + 0x2A * p) == 7 and j != -1:
            return 1
    return 0


def F_230d2(m, f):
    """Distance au point de navigation choisi (660D) : C686 = longueur du vecteur dans le repere
    du joueur, entier (le rendu de 0x27262 >> 8) ; rend (longueur, azimut, elevation) : f (radar,
    0x231de) : point du radar (0x22ed7, fait par l'appelant : instruments.py)."""
    n = m.b(0x660D)
    F_22b25(m, n)
    v = [s32(b - a) for a, b in zip(m.vec(ia.pv(0)), m.vec(0xD263 + 0x19 * n))]
    L, az, el = ia._spherique(m, ia._dans_repere(m, v, 0))
    m.sl(0xC686, s32(s32(L) >> 8))
    return s32(L), az, el


def F_229d5(m, n):
    """Choix du point de navigation n (C684, ramene dans la liste C462 ; -1 : dernier) ; rend 0 si
    le point est a sauter (0x228ee), sinon 660D, type du point dans CDE2, distance (0x230d2)."""
    if n < 0:
        n = 0
        while m.b(0xC462 + n) != -1 and m.b(0xBD18) > n:
            n += 1
        n -= 1
    if m.b(0xBD18) < n:
        n = 0
    if m.b(0xC462 + n) == -1:
        n = 0
    m.sb(0xC684, n)
    if F_228ee(m, m.b(0xC462 + n)):
        return 0
    m.sb(0x660D, m.b(0xC462 + m.b(0xC684)))
    m.sw(0xCDE2, m.w(0xD25B + 0x19 * m.b(0x660D)))
    F_230d2(m, 0)
    return 1


def F_22b25(m, n):                       # position du point de navigation n (vaisseaux)
    if F_22fc2(m, n):
        return F_460dc(m, m.b(0xD25D + 0x19 * n), 0xD263 + 0x19 * n)
    return -1


def F_21aea(m):
    for a in (0x8D2B, 0x8D2D, 0x8D3A, 0x8D3C):
        m.sw(a, 0)
    m.sb(0x8D2A, 0)
    m.sb(0x8D39, 0)


def F_304a9(m):                          # ailier : ordre 8 (vole avec le joueur)
    m.sw(0x6641, 0)
    m.sb(0xC284, -1)
    c = m.w(0x662C)
    if c != -1:
        m.sb(0xC284 + c, -1)
        m.sw(0x6647, -1)
        ia.F_457a6(m, c, 8)
    F_21aea(m)


def F_30e9f(m, v):
    """Debut de la vague v (point de navigation C178) : vaisseaux 1-9 liberes (detruits s'ils
    sont a l'ecran), objets de 6610 liberes, vague (0x30dfc), ses vaisseaux (0x3166d), etat des
    vagues suivantes, positions des points de navigation, ailier."""
    m.sw(0xC178, v)
    f = 0x687C + 0x4D * v
    m.sw(0x660B, 2 if m.b(f + 0x6B) == 2 else -1)
    m.sw(0x31C2, 0x7FFF)
    for i in range(1, 10):
        t = m.o(ia.TYPE, i)
        if t == 0 or m.b(0xC16E + i) == -1:
            continue
        if t >= 12 and m.o(0xAE4C, i) == 5:
            m.sb(0x6EA6 + 0x2A * m.o(0xC974, i), 3)
        if t == 13:
            m.affichage(0x70C4, 0xC754 + 4 * i)   # (memoire des images rendue)
        if m.o(ia.ECRAN_X, i) != -0x7FFF:
            ia.F_2e7c5(m, -1, i)
        else:
            ia.F_286e6(m, i)
    F_487be(m)
    m.sw(0xBFF6, 0)
    ia.F_30dfc(m, f)
    for k in range(10):
        p = m.w(f + 0x39 + 2 * k)
        if p != -1:
            ia.F_3166d(m, p, v)
    for k in range(0, 8, 2):
        if m.b(f + 0x2D + k) != -1:
            m.sb(0x687C + 0x4D * m.b(f + 0x2E + k) + 0x1E, m.b(f + 0x2D + k))
    for n in range(m.b(0xBD18)):
        F_22b25(m, n)
    F_304a9(m)
    m.sb(0xC9C, 0)


def F_2a893(m):
    """Decor : objets 0x22-0x29 autour de la camera (0x2a78b), 0x2A-0x30 (type 2) au loin, dans
    une direction au hasard (axes de l'objet 63 tournes), image au hasard."""
    p = m.vec(0xC9F)
    for s in range(0x22, 0x31):
        if s < 0x2A:
            d = ia.F_ae23(m, 0x578, 0)
            r1 = s32(ia.F_44de3(m, d) << 8)
            r2 = s32(ia.F_44de3(m, d) << 8)
            ia.F_2a78b(m, s, p, d, r2, r1)
        else:
            m.so(ia.TYPE, s, 2)
            m.sw(0x914E, ia.F_44de3(m, 0x2D))
            m.sw(0x914C, ia.F_44de3(m, 0x2D))
            ia.F_27bc4(m, 0x3D, 0x3F)
            d, a = vol.tourner(m.t, m.w(0x914C), m.vec(0xB1AA), m.vec(0xB7AA), lacet=True)
            m.svec(0xB1AA, d)
            m.svec(0xB7AA, a)
            h, a = vol.tourner(m.t, m.w(0x914E), m.vec(0xB4AA), m.vec(0xB7AA))
            m.svec(0xB4AA, h)
            m.svec(0xB7AA, a)
            m.svec(ia.pv(s), [ia.fmul(c, 0x3A9800) for c in m.vec(0xB7AA)])
            m.so(0xBB02, s, m16(ia.F_ae23(m, 5, 0) + 0x20))


def F_2a1bd(m, v, obj):
    """Vue v (6624) sur l'objet obj (6600) ; distance de coupure C42A = max(10, rayon) ; images
    de la vue (0x3ea73, hors modele) ; camera (0x2988d) ; decor (0x2a893)."""
    if v == m.w(0x6624):
        if v == 4:
            m.sw(0xC9D, 1 - m.w(0xC9D))
        return
    if v == 6 and m.w(0x6626) == -1:
        return
    m.sb(0x6600, obj)
    if v == 4 and m.o(ia.TYPE, ia._octet(obj)) == 13:
        v = 8
    m.sw(0x6624, v)
    m.sw(0xC42A, ia.maxi(m.o(ia.RAYON, obj), 10) if obj != -1 else 10)
    if 0 <= v <= 3:
        m.affichage(0x3EA73, v)
    elif v == 4:                         # poursuite (mort du joueur) : plein ecran ; camera a 1 200
        m.affichage(0x3EA73, 4)          #  derriere l'objet 6600, ses axes, immobile
        if m.w(0x3BCE) == 0:
            t = m.b(0x6600)
            k = 0x3D
            d = [ia.fmul(c, -0x4B000) for c in m.vec(ia.AVANT + 12 * t)]
            m.svec(ia.POS + 12 * k, [s32(a + b) for a, b in zip(m.vec(ia.pv(t)), d)])
            m.svec(ia.HAUT + 12 * k, m.vec(ia.HAUT + 12 * t))
            m.svec(ia.AVANT + 12 * k, d)
            ia.F_27c33(m, k)
            m.svec(ia.VIT + 12 * k, [0, 0, 0])
    elif v == 9:                         # (mort du joueur) plein ecran 320 x 200
        m.affichage(0x3EA73, 6)
    elif v == 10:                        # (ejection) dans la capsule
        m.affichage(0x3EA73, 7)
    elif v in (11, 15):                  # (ejection) vers la capsule, (appontage) camera libre ;
                                         #  rotations de la camera nulles
        m.affichage(0x3EA73, 4)
        for a in (0xCE98, 0xCA3A, 0xD24A):
            m.sw(a, 0)
        for a in (0x6605, 0x6603, 0x6601):
            m.sw(a, 1)
    elif v == 13:                        # (pilote perdu) joueur et 662C immobiles ; camera aux axes
        m.affichage(0x3EA73, 4)          #  de 6600, vers le chef de la vague du joueur (0x45353),
        m.svec(ia.VIT, [0, 0, 0])        #  10 dessous et 400 derriere elle, reculant de 35 par pas
        if m.w(0x662C) != -1:
            m.svec(ia.VIT + 12 * m.w(0x662C), [0, 0, 0])
        k = ia.CAMERA_OBJET
        ia.F_27bc4(m, m.b(0x6600), k)
        ia._orienter(m, k, m.vec(ia.pv(ia.F_45353(m, m.w(0x8CF4)))))   # (0x26c90)
        m.svec(ia.pv(k), ia.F_26cfa(m, k, 0, -10, -400))
        m.svec(ia.VIT + 12 * k, [ia.fmul(c, -0x2300) for c in m.vec(ia.AVANT + 12 * k)])
    elif v == 12:                        # (pilote automatique) vue plein ecran, camera devant le
        m.affichage(0x3EA73, 4)          #  joueur (500 a droite, 2000 devant), immobile, sur lui
        ia.F_27bc4(m, 0, 0x3D)
        m.svec(ia.POS + 12 * 0x3D, ia.F_26cfa(m, 0, 0x1F4, 0, 0x7D0))
        m.svec(ia.VIT + 12 * 0x3D, [0, 0, 0])
        ia._orienter(m, 0x3D, m.vec(ia.POS))          # (0x26c90)
    else:
        raise ia.NonModelise("vue %d (0x2a1bd)" % v)
    if m.w(0x3BCE) == 1:
        m.sw(0x3BCE, 0)
        ia.F_2988d(m)
        m.sw(0x3BCE, 1)
    else:
        ia.F_2988d(m)
    F_2a893(m)


# --- lancement (0x3b4ee) et etape du TrainSim (0x419ee) -------------------------------------------
def F_6d7d(m):                           # pas, ecran recopie (B0 <= 1), rendu
    ia.F_5515(m)
    if m.w(0xB0) <= 1:
        m.affichage(0x5415)
    return ia.F_6b06(m)


def F_2a1a4(m, v, obj):                  # vue v imposee (meme si c'est deja la vue courante)
    m.sw(0x6624, -1)
    F_2a1bd(m, v, obj)


def F_3b4ee(m):
    """Lancement : 40 pas (0x6d7d) depuis la vue du cockpit, le texte de la mission grossissant
    (0xc800 / taille, de 400 a 100 par pas de 10 ; 0x3e516, 0x53bb : hors modele) ; AC = 1
    pendant le lancement."""
    m.sl(0x9D60, m.affichage_l(0x72DB, 9, 1))
    m.sw(0xAC, 1)
    F_2a1a4(m, 0, 0)
    si = 0x190
    m.sw(0xB0, 1)
    for _ in range(0x28):                # (une touche arrete le lancement : hors modele)
        if F_6d7d(m):
            m.affichage(0x3E516, ldiv(0xC800, si) & 0xFFFF)   # ("Get Ready" a l'echelle 0xc800 / si)
            m.affichage(0x53BB)
        if si > 0x64:
            si -= 10
    m.affichage(0x10612)
    m.affichage(0x5415)
    m.sw(0xAC, 0)
    m.affichage(0x83F6)


def F_debut_boucle(m, di):
    """Debut de la boucle du vol (0x6e29, avant le premier tour) : vague di (-1 : celle de la
    fiche du joueur), vue du cockpit, camera, curseur au centre de la vue."""
    m.sw(0xB0, 1)
    m.sw(0x8501, 0xA812)
    F_3f6f7(m)
    if di == -1:
        di = m.b(0x6E88 + 0x2A * m.w(0x9560))
    F_30e9f(m, di)
    F_2a1bd(m, 0, 0)
    ia.F_27bc4(m, 0, 0x3E)
    m.entree("curseur")
    m.sw(0xC6, 0)
    m.sw(0xAE, 0)


def F_3c0bb(m):
    """Lancement d'une mission de la campagne : musique, vue du cockpit imposee, son, 25 pas
    (0x6d7d) avec le tube de lancement (0x3c000, 4 traits ; 0x53bb, 0x24bba : hors modele) ; AC = 1
    pendant le lancement. (Une touche l'arrete : hors modele.)"""
    m.affichage(0x7EEB)
    m.sl(0x9D58, m.affichage_l(0x72DB, 1, 7, 0))
    m.sw(0xAC, 1)
    F_2a1a4(m, 0, 0)
    if m.w(0x654):
        m.son()
    m.sw(0xB0, 1)
    tube = [m.w(0x25BA + 2 * k) for k in range(4)]   # (copie locale de 25BA ; pas qui croit)
    pas = 1
    for n in range(0x19):
        if F_6d7d(m):
            for k in range(4):
                m.affichage(0x3C000, tube[k])
                tube[k] = m16(tube[k] - pas)
            m.affichage(0x53BB)
            m.affichage(0x24BBA)
        if n % 5 == 0:
            pas += 1
    m.affichage(0x10612)
    m.affichage(0x5415)
    m.sw(0xAC, 0)
    m.affichage(0x83F6)


TABLE_SERIES = 0xDFCE                    # table des series de la campagne (CAMP.000 bloc 1, tas proche)


def campagne_etat(m, a, b):
    """Etat de la campagne avant la mission (l'original : chargement de la partie, hors du vol) :
    table des series (CAMP.000 bloc 1) en DFCE (9A88), serie a (C256), mission b (C255)."""
    t = bloc("CAMP.000", 1)
    m.d[TABLE_SERIES:TABLE_SERIES + len(t)] = t
    m.sw(0x9A88, TABLE_SERIES)
    m.sb(0xC256, a)
    m.sb(0xC255, b)


def F_mission(m, a, b):
    """Mission b de la serie a de la campagne (0x40514 : a = C256, b = C255) : etat de la campagne,
    preparation, lancement (0x3c0bb), puis le debut de la boucle (0x6e29(-1))."""
    campagne_etat(m, a, b)
    F_305c7(m, a, b)
    F_3c0bb(m)
    F_debut_boucle(m, -1)


def F_etape_trainsim(m):
    """Une etape du TrainSim (0x41adb, [3079] = 0 a 3), jusqu'au premier tour de la boucle."""
    m.sw(0x3077, 1)
    ia.F_6b9b(m)
    F_305c7(m, 0, m.w(0x3079))
    F_3b4ee(m)
    if m.w(0x3004):                      # (nouvelle campagne : vague imposee, trainsim.py)
        import trainsim
        trainsim.forced_wave(m)
    m.affichage(0x221A9)
    m.affichage(0x221A9)
    F_debut_boucle(m, m.w(0x307B))


# --- mort du joueur (0x3b300, apres la boucle du vol : AE = 4) -----------------------------------------
def F_30771(m):                          # images des types 13 rendues
    for s in range(10):
        if m.o(ia.TYPE, s) == 13:
            m.affichage(0x70C4, 0xC754 + 4 * s)
            m.so(0xBFE0, s, -1)


def F_30cea(m):                          # images des escortes rendues (tampon de la vue rendu, puis rendu)
    m.affichage(0x5363)
    F_30771(m)
    for si in range(3):
        if m.b(0xC13A + 0xD * si) != -1:
            m.affichage(0x30AFB, si)
    m.affichage(0x5386)


def F_30d29(m):                          # images des escortes rechargees
    m.affichage(0x5363)
    F_30771(m)
    for si in range(3):
        c = m.b(0xC13A + 0xD * si)
        if c != -1:
            m.affichage(0x307F9, c, si)


def F_3e946(m, liste, arg):              # pointeurs d'une liste (6 octets par entree, fin 0) rendus
    si = liste
    while m.w(si) != 0:
        p = m.w(si) & 0xFFFF
        if m.l(p) != 0:
            m.affichage(0x70C4, p)          # (arg : non utilise par le modele)
        si += 6


def F_25f61(m):                          # visage de la radio et ses images rendus
    m.affichage(0x70C4, (0x8E90 + 4 * m.w(0xB08)) & 0xFFFF)
    for a in (0x808, 0x810, 0x80C):
        m.affichage(0x70C4, a)
    for a in (0xB06, 0xB04, 0xB08):
        m.sw(a, -1)


def F_31063(m):                          # textes et visages de la radio (14 parleurs) rendus
    for p in range(14):
        for k in range(11):
            a = 0x8ED6 + 0x2C * p + 4 * k
            if m.l(a) != 0:
                m.affichage(0x70C4, a)
            if m.l(0x8E90 + 4 * p) != 0:
                m.affichage(0x70C4, 0x8E90 + 4 * p)


def F_3f459(m):
    """Cockpit rendu (2E10) : tampon de la vue, table des vues, police 2, images des listes 2DD0 /
    2DB2, du cockpit (75B, 769, 75F, 926), de la radio."""
    if m.w(0x2E10) == 0:
        return
    m.sw(0x2E10, 0)
    m.affichage(0x5363)
    if m.w(0x9EB2):
        m.affichage(0x4A10, m.w(0x9EB2))
        m.sw(0x9EB2, 0)
    m.affichage(0x7550, 2)
    if m.l(0xA88C) != 0:
        m.affichage(0xE101, 0xA96E)
        m.affichage(0xE101, 0x9F14)
    m.sb(0x9D64, m.b(0xBFF4) + 0x11)
    F_3e946(m, 0x2DD0, 4)
    F_3e946(m, 0x2DB2, 0)
    for a in (0x75B, 0x769, 0x75F, 0x926):
        m.affichage(0x70C4, a)
    F_25f61(m)
    F_31063(m)
    m.affichage(0x4A10, m.w(0x8CBE))


def fondu(dac, ecran, couleur):
    """Fondu 0xee9b (affichage seul, reference du 68030 : mort.i) : couleurs presentes a l'ecran
    (0xefd6, par ordre croissant), leurs composantes (6 bits) menees ensemble vers celles de la
    couleur cible par 0xf039 (Bresenham : ecarts |d|, plus grand ecart M, erreurs M / 2 ; a chaque
    pas, erreur + |d|, au-dela de M : -M et un cran vers la cible) ; M pas, une VBL (70 Hz) avant
    chacun -> DAC apres chaque pas."""
    presents = sorted(set(ecran))
    cur = [dac[3 * k + j] for k in presents for j in range(3)]
    cible = [dac[3 * couleur + j] for _ in presents for j in range(3)]
    d = [abs(a - b) for a, b in zip(cur, cible)]
    sens = [1 if a < b else -1 for a, b in zip(cur, cible)]
    mx = max(d, default=0)
    err = [mx // 2] * len(d)
    out, dac = [], bytearray(dac)
    for _ in range(mx):
        for i in range(len(d)):
            err[i] += d[i]
            if err[i] > mx:
                err[i] -= mx
                cur[i] += sens[i]
        for i, k in enumerate(presents):
            dac[3 * k:3 * k + 3] = bytes(cur[3 * i:3 * i + 3])
        out.append(bytes(dac))
    return out


def F_3b300(m):
    """Mort du joueur (AE = 4) : AC = 1, cockpit rendu, musique ; vue 9 (plein ecran, camera a sa
    place vers l'arriere) : 7 pas avec le cockpit brise (fichier du cockpit, bloc 3) et le pilote
    qui se protege du souffle (PILOTANM.VGA, bloc 0, images 0 a 7 en (160, 199)), la 8e sur le fond
    (2E17) ; puis vue 4 (poursuite) : 60 pas, le joueur explose au 3e ; ecran passe en fondu a la
    couleur 2E16 (0xee9b : fondu, affichage seul), rempli, palette rendue (0xcc00). (Une touche abrege : hors modele.)"""
    import cockpit
    import pilotes as P
    m.sw(0xAC, 1)
    F_30cea(m)
    F_3f459(m)
    m.affichage(0x7F11)
    if m.w(0x9D86) == 1:
        m.affichage(0x7CC4, 0x20)
    m.affichage(0x7EEB, 0x20, 2, 1)
    expl = m.affichage_l(0x72DB, 2, 0, 0)
    brise = m.affichage_l(0x72DB, m.b(0x9D64), 3, 0)
    cockpit.son(m, 0x536, getattr(m, "ds", 0), 0, 0x7F, 0x40, 0x1E, 0xA)
    F_2a1bd(m, 9, 0)
    m.sw(0xB0, 1)
    for f in range(8):
        if f == 7:
            P.tm_remplir(m, 0xA812, m.b(0x2E17) & 0xFF)
        else:
            F_6d7d(m)
            P.tm_image(m, 0xA812, 0, 0, brise, 0)
        P.tm_image(m, 0xA812, 0xA0, 0xC7, expl, f)
        m.affichage(0x53BB)
        m.image()
    m.affichage(0x5363)
    m.affichage(0x70C4, None)            # (images rendues : pointeurs de la pile)
    m.affichage(0x70C4, None)
    F_30d29(m)
    F_2a1bd(m, 4, 0)
    m.sw(0xB0, 1)
    for f in range(0x3C):
        if F_6d7d(m):
            m.affichage(0x53BB)
        if f == 2:
            ia.F_2e449(m, 0)
        m.image()
    F_30cea(m)
    m.sw(0x9EA8, 0)
    m.sw(0x9EAC, 0xC7)
    m.affichage(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    P.tm_remplir(m, 0x9EA2, m.b(0x2E16) & 0xFF)
    m.affichage(0xCC00)


# --- ejection (Ctrl E : AE = 2 ; 0x40514 : 0x3b960, 0x249ea, puis 0x3be82 si AE = 3) -------------
def F_3b960(m):
    """Ejection : cockpit rendu, musique ; vue 9 : 10 pas, le cockpit sans verriere (fichier du
    cockpit, bloc 3) et le pilote qui monte (PILOTANM.VGA bloc 1 : images 2530 / 253A, 5) ; table
    des vues de la capsule (fichier 8 -> 9EB2), capsule (classe 0x38, objet 6628, au joueur,
    vitesse = haut x -5 + celle du joueur) ; vue 10 (dans la capsule) : 10 pas, son cockpit
    (blocs 0 et 5) qui descend ; camera scriptee (DGROUP:2544, 0x4a6e5 : vues 11, 10, 4) : la
    capsule tourne (tangage 4), le chasseur abandonne explose au 10e pas ; 200 pas au plus (ou
    fin de la musique, 0x7f2e) ; fondu a la couleur 2E16 (0xee9b), ecran rempli, palette rendue.
    (Une touche abrege : hors modele.)"""
    import cockpit
    import pilotes as P
    ds = getattr(m, "ds", 0)
    F_30cea(m)
    F_3f459(m)
    m.affichage(0x3F764, 0x1F)
    m.affichage(0x7EEB, 0x1F, 2, 1)
    F_2a1bd(m, 9, 0)
    cpt = m.affichage_l(0x72DB, m.b(0x9D64), 3, 0)
    pil = m.affichage_l(0x72DB, 2, 1, 0)
    cockpit.son(m, 0x61E, ds, 0, 0x7F, 0x40, 1, 0xA)
    y, di = 0xC7, 4
    m.sw(0xB0, 1)
    for si in range(10):
        if F_6d7d(m):
            P.tm_image(m, 0xA812, 0, 0, cpt, 0)
            k = min(si, 4)
            P.tm_image(m, 0xA812, 0xA0, y, pil, m.w(0x2530 + 2 * k))
            if m.w(0x253A + 2 * k) != -1:
                P.tm_image(m, 0xA812, 0xA0, y, pil, m.w(0x253A + 2 * k))
            P.tm_image(m, 0xA812, 0xA0, y + 1, pil, 5)
            m.affichage(0x53BB)
        if si > 1:
            y -= di
            di = min(di + 4, 0x14)
        m.image()
    m.affichage(0x10612, pil)
    m.affichage(0x10612, cpt)
    m.affichage(0x5363)
    m.affichage(0x76E1, 8)               # table des vues de la capsule (fichier 8)
    n = m.affichage(0x113E1, 8, 8)           # (taille du bloc 8 du fichier 8)
    p = m.affichage(0x4ADF, n)
    m.sw(0x9EB2, p)
    if p == 0:
        raise ia.NonModelise("memoire epuisee (0x61bd)")
    m.affichage(0x71F0, 8, 8, p)
    m.sl(0x628B, m.affichage_l(0x72DB, 2, 2, 0))
    s = ia.F_286b8(m)                    # capsule
    m.sw(0x6628, s)
    ia.F_2cacc(m, s, 0x38, -1)
    m.so(0xBB8E, s, 0x7D00)
    ia.F_27bc4(m, 0, s)
    m.svec(ia.pv(s), m.vec(ia.POS))
    ia.v_fois(m, ia.HAUT + 12 * s, -0x500, ia.VIT + 12 * s)
    ia.v_plus(m, ia.VIT + 12 * s, ia.VIT, ia.VIT + 12 * s)
    F_2a1bd(m, 10, s)
    cpt = m.affichage_l(0x72DB, m.b(0x9D64), 0, 0)
    cpt5 = m.affichage_l(0x72DB, m.b(0x9D64), 5, 0)
    cockpit.son(m, 0x626, ds, 0, 0x7F, 0x40, 1, 0xA)
    y = 0x28
    m.sw(0xB0, 1)
    for _ in range(10):
        if F_6d7d(m):
            P.tm_image(m, 0xA812, 0, y, cpt, 0)
            P.tm_image(m, 0xA812, 0, y - 1, cpt5, 0)
            m.affichage(0x53BB)
        y += di
        m.image()
    m.affichage(0x10612, cpt5)
    m.affichage(0x10612, cpt)
    F_30d29(m)
    k = ia.CAMERA_OBJET                  # camera : axes du joueur (avant = son haut, haut = -son
    m.svec(ia.AVANT + 12 * k, m.vec(ia.HAUT))   # avant), 600 sous la capsule
    m.svec(ia.DROITE + 12 * k, m.vec(ia.DROITE))
    m.svec(ia.HAUT + 12 * k, m.vec(ia.AVANT))
    ia.v_neg(m, ia.HAUT + 12 * k)
    d = [ia.fmul(c, -0x25800) for c in m.vec(ia.HAUT + 12 * s)]
    m.svec(ia.pv(k), [ia.s32(a + b) for a, b in zip(m.vec(ia.pv(s)), d)])
    m.sw(0x3BCC, s)
    ia.F_4a6e5(m, 0x2544)
    m.sw(0xB0, 1)
    m.affichage(0xC942, 0, 0, 0)
    si = 0
    while True:
        ia._tourner_objet(m, s, 4, "tangage")
        if F_6d7d(m):
            m.affichage(0x53BB)
        if si == 10:                     # le chasseur abandonne explose
            ia.F_2e449(m, 0)
            cockpit.son(m, 0x536, ds, 0, 0x7F, 0x40, 0x1F, 0xC)
        si += 1
        m.image()
        if si > 0xC8 or m.affichage(0x7F2E):
            break
    m.sw(0x3BCE, 0)
    if m.w(0x9EB2):
        m.affichage(0x4A10, m.w(0x9EB2))
        m.sw(0x9EB2, 0)
    m.affichage(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    P.tm_remplir(m, 0x9EA2, m.b(0x2E16) & 0xFF)
    m.affichage(0xCC00)
    F_30cea(m)
    m.affichage(0x7F11)
    m.affichage(0x3F7B4, 0x1F)


def F_249ea(m):
    """Apres l'ejection (campagne) : vague du joueur dans l'etat 3 et pas d'ennemi a moins de
    30 000 -> AE = 3 (pilote perdu)."""
    if m.w(0x3077) == 0 and m.b(0x6EA6 + 0x2A * m.w(0x8CF4)) == 3 and ia.F_45afa(m, 0, 0x7530) == 0:
        m.sw(0xAE, 3)


def F_3be82(m):
    """Pilote perdu (AE = 3 apres l'ejection) : AC = 1, cockpit rendu, vue 13 imposee (la camera
    s'eloigne du joueur immobile) ; 400 pas, avec a partir du 160e le texte [255A] (y 0x32), du
    300e le texte 0x25B1 (y 0x38) (0x3e665 : hors modele) ; fondu a la couleur 2E16, ecran
    rempli, palette rendue. (Une touche abrege : hors modele.)"""
    import pilotes as P
    m.sw(0xAC, 1)
    F_3f459(m)
    F_2a1a4(m, 0xD, 0)
    m.sl(0x9D60, m.affichage_l(0x72DB, 9, 1, 0))
    for si in range(0x190):
        if F_6d7d(m):
            if si >= 0x12C:
                m.affichage(0x3E665, 0xA812, 0x38, 0x25B1)
            elif si >= 0xA0:
                m.affichage(0x3E665, 0xA812, 0x32, m.w(0x255A))
            m.affichage(0x53BB)
        m.image()
    F_30cea(m)
    m.affichage(0x70C4, 0x9D60)
    m.sw(0x9EA8, 0)
    m.sw(0x9EAC, 0xC7)
    m.affichage(0xEE9B, 1, m.b(0x2E16) & 0xFF, 0x9EA2)
    P.tm_remplir(m, 0x9EA2, m.b(0x2E16) & 0xFF)
    m.affichage(0xCC00)


# --- appontage (AE = 1 ; 0x40514 : 0x3f459, 0x3c22e(662E), puis 0x3f63c, debriefing 0x39c55) -----
SPRITES = 0x2042                         # lutins des scenes (overlay 0x38ea0) : 0x16 octets chacun


def _s8(v):
    return ((v & 0xFF) ^ 0x80) - 0x80


def F_39424(m, i, x, y, dx, dy, img, ech, angle, drap):
    """Lutin i : position, deplacement par image, image, echelle, angle, drapeaux ; animation
    remise au debut (+9 = 0) sauf s'il est fixe (+9 = FF)."""
    a = SPRITES + 0x16 * i
    for k, v in enumerate((x, y, dx, dy)):
        m.sw(a + 2 * k, v)
    m.sl(a + 0xD, img)
    if m.d[a + 9] != 0xFF:
        m.sb(a + 9, 0)
    m.sw(a + 0x13, ech)
    m.sw(a + 0x11, angle)
    m.sb(a + 0x15, drap)


def F_392a5(m, i):
    """Lutin i dessine (SUPERTM, [9AAE]) : animation (script [+B], un octet par mot : 0x00-0x3F
    image suivante, 0x40 recul, 0x80 | n saut a n), image + base (+8), position += deplacement,
    a (9AE6, 9AE8) pres."""
    import pilotes as P
    a = SPRITES + 0x16 * i
    f = 0
    if m.d[a + 9] != 0xFF:
        n = (m.d[a + 9] + 1) & 0xFF
        while True:
            f = m.d[(m.w(a + 0xB) + 2 * _s8(n)) & 0xFFFF]
            g = f & 0xC0
            if g == 0:
                m.sb(a + 9, m.d[a + 9] + 1)
            elif g == 0x40:
                m.sb(a + 0xA, 0)
                n = (n - 1) & 0xFF
            elif g == 0x80:
                n = f & 0x3F
                m.sb(a + 9, n)
            if not f & 0xC0:
                break
    f = (f + m.d[a + 8]) & 0xFF
    m.sw(a, m.w(a) + m.w(a + 4))
    x = m16(m.w(0x9AE6) + m.w(a))
    m.sw(a + 2, m.w(a + 2) + m.w(a + 6))
    y = m16(m.w(0x9AE8) + m.w(a + 2))
    if hasattr(m, "ram"):                # (banc : pas d'ecran ; verifie par aff68)
        P.su_dessiner(m, m.w(0x9AAE) & 0xFFFF, x, y, m.l(a + 0xD), _s8(f), m.w(a + 0x11),
                      m.w(a + 0x13), _s8(m.b(a + 0x15)))


def F_30d62(m):                          # vaisseaux 0-9 retires (0x286e6)
    for s in range(10):
        ia.F_286e6(m, s)


def F_3c22e(m, s):
    """Appontage sur le porte-avions s : vaisseaux retires, musique ; camera scriptee (264A) ;
    100 pas : le pont vu de dessus (SCRAMBLE.VGA bloc 8 a la place de l'image du porte-avions) et
    le chasseur (image de la classe C242), objets 0 et s dessines a des places imposees a l'ecran
    (ACC4 / AD44, echelle B8F6), pas faits ici (0x556c, 0x2acf9, 0x2b06b, 0x28d7b, 0x2a9a6, 0x8818,
    0x8939) ; puis la camera sur le porte-avions, 35 pas dans le hangar (lutins 0, 1, 3, 4 :
    SCRAMBLE.VGA bloc 4 ; chasseur a l'echelle 0x6000 / n), 50 pas d'arrivee (tables 260A, 261C).
    (Une touche abrege : hors modele.)"""
    import cockpit
    import pilotes as P
    ds = getattr(m, "ds", 0)
    e, f15 = 0xB4, 0x10
    m.sw(0x2E06, 0)
    for k in (1, 2, 3):
        m.affichage(0x30AFB, k)
    F_30d62(m)
    m.affichage(0x83F6)
    m.affichage(0x3F764, 0x1C)
    m.affichage(0x7EEB, 0x1C, 2, 1)
    pont = m.affichage_l(0x72DB, 1, 8, 0)
    hangar = m.affichage_l(0x72DB, 1, 4, 0)
    img = m.l(0x4A43 + 0x6F * m.w(0xC242))
    m.sw(0x9AAE, 0xA812)
    m.sw(0x3BCC, s)
    ia.F_4a6e5(m, 0x264A)
    m.sw(0x9AE6, 0x208)
    m.sw(0x9AE8, 0x40)
    x, di = 0x14, 0x40
    m.sl(0xC754, img)
    m.sw(0xB7CA, 0)
    m.sw(0xBB02, 0x24)
    m.sw(0xBEB2, 0xB4)
    m.sw(0xB862, 0x12C)
    m.sl(0xC754 + 4 * s, pont)
    m.so(0xB7CA, s, 0)
    m.so(0xBB02, s, 3)
    m.so(0xBEB2, s, 0)
    m.so(0xB8F6, s, 0x100)
    m.so(0xB862, s, 0x7D0)
    n = 0x14
    m.sw(0xB0, 1)
    for si in range(0x64):
        m.so(ia.TYPE, 0, 0)
        m.so(ia.TYPE, s, 0)
        ia.F_2988d(m)
        m.sw(0xB0, m.w(0xB0) - 1)
        if m.w(0xB0) < 1:
            m.sw(0xB0, m.w(0xB2))
            m.sw(0xC752, m.w(0xC752) + 1)
            ia.F_556c(m)
            m.affichage(0x5415)
            ia.F_2acf9(m)
            ia.F_2b06b(m)
            ia.F_28d7b(m)
            ia.F_2a9a6(m)
            if si < 0x18:
                di = m16(di + m.w(0x25C2 + 2 * si))
                m.sw(0xBB02, m.b(0x25F2 + si))
            elif si < 0x30:
                di = m16(di - m.w(0x25C2 + 2 * (0x2F - si)))
                m.sw(0xBB02, m.b(0x25F2 + 0x2F - si))
            q = ((((m.w(0xC6D2) & 0xFFFF) << 4) & 0xFFFF) // (n & 0xFFFF)) & 0xFFFF
            m.sw(ia.ECRAN_X, x - m.w(0x3BE4))
            m.sw(0xAD44, di - m.w(0x3BE6))
            m.sw(0xB8F6, q)
            m.so(ia.ECRAN_X, s, m.w(0x9AE6) - m.w(0x3BE4))
            m.so(0xAD44, s, m.w(0x9AE8) - m.w(0x3BE6))
            m.so(ia.TYPE, 0, 0xC)
            m.so(ia.TYPE, s, 0xC)
            m.affichage(0x8818)
            m.affichage(0x8939)
            m.affichage(0x53BB)
        m.sw(0xC0B8, m.w(0xC0B8) + 1)
        m.sw(0x9AE6, m.w(0x9AE6) - 2)
        x, n = m16(x + 2), m16(n + 2)
        m.sw(0xB862, m.w(0xB862) + 0xA)
        k = ia.CAMERA_OBJET
        m.svec(ia.pv(k), [ia.s32(a + b) for a, b in zip(m.vec(ia.pv(k)), m.vec(ia.VIT + 12 * k))])
        m.image()
    m.so(ia.TYPE, 0, 0)
    m.so(ia.TYPE, s, 0)
    ia.F_27bc4(m, s, ia.CAMERA_OBJET)
    m.svec(ia.pv(ia.CAMERA_OBJET), m.vec(ia.pv(s)))
    m.sw(0xC42A, m.o(ia.RAYON, s))
    m.sw(0x9AE6, 0)
    m.sw(0x9AE8, 0)
    x, di, n = 0xC8, 0x20, 0x64
    F_39424(m, 0, 0x64, 0x50, 1, 0, hangar, 0x100, 0, 0)
    F_39424(m, 1, 0x74, 0x82, 0, 0, hangar, 0x100, 0, 0)
    F_39424(m, 3, 0x12C, 0x6E, -4, 0, hangar, 0xC0, 0, 0x10)
    F_39424(m, 4, 0x12D, 0x6E, -4, 0, hangar, 0xC0, 0, 0x10)
    son = cockpit.son(m, 0x5A6, ds, 1, 0x7F, 0, 0, 0xA)
    bx, by = 0x3C, 0xA

    def scene(q):
        P.tm_image(m, 0xA812, m.w(0x9AE6) + 0xEF, m.w(0x9AE8), pont, 0)
        P.tm_image(m, 0xA812, m.w(0x9AE6) + 0xF0, m.w(0x9AE8), pont, 1)
        F_392a5(m, 0)
        P.su_dessiner(m, 0xA812, x, di, img, f15, 0, q, 0)
        for i in (3, 4, 1):
            F_392a5(m, i)
        P.tm_image(m, 0xA812, m.w(0x9AE6) + bx, m.w(0x9AE8) + by, hangar, 0x10)
        P.tm_image(m, 0xA812, m.w(0x9AE6) + 0x50, m.w(0x9AE8) + 0x86, hangar, 8)
        P.tm_image(m, 0xA812, e, m.w(0x9AE8), pont, 2)
        m.affichage(0x53BB)

    q = 0
    m.sw(0xB0, 1)
    for si in range(0x23):
        ia._tourner_objet(m, ia.CAMERA_OBJET, -1, "lacet")
        if F_6d7d(m):
            q = m16(int(0x6000 / n))
            scene(q)
        m.sw(0x9AE6, m.w(0x9AE6) + 2)
        e, n, x, di = m16(e + 4), m16(n - 1), m16(x - 2), m16(di + 1)
        if son:
            m.affichage(0xB4CE, son, 0xA, 4 * si, 0)
        m.image()
    m.sw(0xB0, 1)
    for si in range(0x32):
        if F_6d7d(m):
            scene(q)
        k = si + 1
        if k < 9:
            x = m16(x + m.w(0x260A + 4 * k))
            di = m16(di + m.w(0x260C + 4 * k))
        elif k < 0x17:
            if k == 9:
                son = cockpit.son(m, 0x56E, ds, 0, 0x7F, int(2 * x / 5), 0, 0xA)
            di = m16(di + m.w(0x261C + 2 * k))
        if k == 0x17:
            m.affichage(0x8494, son, 0)
            cockpit.son(m, 0x5AE, ds, 0, 0x7F, int(2 * x / 5), 1, 0xA)
        bx += 1
        if k % 7 == 0:
            by -= 1
        m.image()
    m.affichage(0x83F6)
    m.affichage(0x7F11)
    m.affichage(0x3F7B4, 0x1C)
    m.affichage(0x30AFB, 0)
    m.affichage(0x10612, pont)
    m.affichage(0x10612, hangar)
    m.sw(0x3BCE, 0)
    m.sw(0x2E06, 1)


# --- debriefing (apres l'appontage : 0x39c55(0x6f38())) -------------------------------------------
def F_6f38(m):
    """Etat du chasseur (0 a 3) : pannes (C17A x 5), carburant perdu (D22C x 30 / classe +0x10),
    blindages perdus (2 x somme de 4 (max - reste) / max, classe +5F a +65) ; seuils 5, 40, 70."""
    cl = 0x49DC + 0x6F * m.w(ia.CLASSE)
    di = m16(m.w(0xC17A) * 5)
    di = m16(di + int((m.b(0xD22C) * 0x1E) / m.w(cl + 0x10)))
    dx = 0
    for k, a in enumerate((0xC85E, 0xC860, 0xC862, 0xC864)):
        mx = m.w(cl + 0x5F + 2 * k)
        dx = m16(dx + int(m16(m16(mx - m.w(a)) * 4) / mx))
    di = m16(di + m16(dx * 2))
    return 0 if di < 5 else 1 if di < 0x28 else 2 if di < 0x46 else 3


def F_74e5(m, c, f, coul, fond):
    """Contexte de texte c : police f (FONTS.FNT bloc f, chargee une fois en 9EB4 + 4 f), couleurs ;
    contexte courant (0xd820)."""
    import texte as T
    if m.l(0x9EB4 + 4 * f) == 0:
        m.sl(0x9EB4 + 4 * f, m.affichage_l(0x72DB, 0, f, 0x10 if f == 1 else 0))
    m.sl(c + 6, m.l(0x9EB4 + 4 * f))
    m.sb(c + 0xA, coul)
    m.sb(c + 0xB, fond)
    T.F_d820(m, c)


def F_54aa(m):
    """Contexte des sous-titres des scenes (A82A) : A98E = l'ecran entier (A83C) a partir de la
    ligne 152, tampon A8A6, police 0, couleurs 2E17 / 2E16."""
    m.d[0xA98E:0xA99E] = bytes(m.d[0xA83C:0xA84C])
    m.sw(0xA994, 0x98)
    m.sw(0xA82A, 0xA98E)
    m.sw(0xA836, 0xA8A6)
    m.sb(0xA83A, 2)
    F_74e5(m, 0xA82A, 0, m.b(0x2E17), m.b(0x2E16))
    import texte as T
    T.F_d820(m, 0xA82A)


def _image_scene(m, x, y, img, i):       # (banc : pas d'ecran)
    if hasattr(m, "ram"):
        import pilotes as P
        P.tm_image(m, 0x9ED6, x, y, img, i)


def F_394d3(m):
    """Une image de la scene du debriefing (si le compteur B0 arrive a 0 : B2 pas sur B2) dans
    9ED6 : hangar (SCRAMBLE.VGA bloc 1), lutins 0, 3, 4, 2, chasseur (fichier du cockpit, bloc 8 :
    selon la classe C242), ses degats (bloc 9 : table 20B0 + 0xA0 c, 5 octets par degat ; ordre
    9A90), le mecanicien (bloc 5) et sa bouche (bloc 6, image 9AE4) ; montree (0x54f8)."""
    m.sw(0xB0, m.w(0xB0) - 1)
    if m.w(0xB0) >= 1:
        return
    m.sw(0xB0, m.w(0xB2))
    x0, y0 = m.w(0x9AB8), m.w(0x9ABA)
    _image_scene(m, m16(m.w(0x9AE6) - 1), m.w(0x9AE8), m.l(0x9ABC), 0)
    _image_scene(m, m.w(0x9AE6), m.w(0x9AE8), m.l(0x9ABC), 1)
    for i in (0, 3, 4, 2):
        F_392a5(m, i)
    if m.b(0x9ADC) == 0:
        _image_scene(m, m16(x0 + 0x28), m16(y0 - 0x28), m.l(0x9AD4), m.w(0x9AE4))
    c = m.w(0xC242)
    ch = m.l(0x9AD8)
    if 0 <= c <= 3:
        _image_scene(m, m16(x0 + 0xA), m16(y0 - (0x19, 0x10, 0xF, 0xB)[c]), m.l(0x9AC4), m.w(0x9B10))
        _image_scene(m, x0, y0, ch, 0)
        if c == 0:                       # (verriere tournee, 0x7a8a)
            if hasattr(m, "ram"):
                import pilotes as P
                P.su_dessiner(m, 0x9ED6, m.w(0x9ACC), m.w(0x9ACE), ch, 1, m.w(0x9AEA), 0xFF, 0)
        else:
            dx, dy = ((0x99, 5), (0x94, 0), (0x9E, 6))[c - 1]
            _image_scene(m, m16(x0 + dx), m16(y0 + dy), ch, 2)
            _image_scene(m, m.w(0x9ACC), m.w(0x9ACE), ch, 1)
    for di in range(m.w(0x9ADE)):
        si = (0x20B0 + c * 0xA0 + _s8(m.b(0x9A90 + di)) * 5) & 0xFFFF
        _image_scene(m, m16(x0 + m.w(si + 1)), m16(y0 + m.w(si + 3)), m.l(0x9B12), m.b(si))
    if m.b(0x9ADC) == 1:
        if m.w(0x9AEC) != -1000:
            _image_scene(m, m.w(0x9AEC), m.w(0x9AEE), m.l(0x9AC0), 0)
        _image_scene(m, 0x64, 0x7F, m.l(0x9AD4), m.w(0x9AE4))
    m.affichage(0x54F8)
    m.image()


def F_39c55(m, g):
    """Debriefing (etat g du chasseur, 0x6f38) : scene du hangar (tampon 9ED6, 0x542b ; sous-titres
    0x54aa) ; degats tires au hasard ([2330 + 2 g] parmi 32, sans doublon : 9A90) ; images
    (cockpit bloc 8 ; SCRAMBLE.VGA blocs 1, 3, 4, 9, 5, 6) ; lutins 3, 4, 0, 2 ; 30 images (le
    chasseur avance), 30 avec le mecanicien qui parle (bouche : octets [237B + 2 g] apres la 7e) ;
    sous-titre [2338 + 2 g] (0x109b2, "%X%Y%F%s%P" : x 0, y 160, couleur 2E18) ; attente de 300
    ticks ou d'une touche (0x7adb). (Une touche abrege : hors modele.)"""
    import cockpit
    import texte as T
    ds = getattr(m, "ds", 0)
    m.affichage(0x3F764, 0x1D)
    m.affichage(0x7EEB, 0x1D, 2, 1)
    m.affichage(0xEA79, 0x184, 0x168)
    m.affichage(0x542B)
    m.sw(0x9ADE, m.w(0x2330 + 2 * g))
    for di in range(m.w(0x9ADE)):
        while True:
            r = ia.F_ae23(m, 0x1F, 0) & 0xFF
            if all(m.d[0x9A90 + k] != r for k in range(di)):
                break
        m.sb(0x9A90 + di, r)
    m.sb(0x9D64, m.b(0xC242) + 0x11)
    m.sl(0x9AD8, m.affichage_l(0x72DB, m.b(0x9D64), 8, 0))
    m.sl(0x9ABC, m.affichage_l(0x72DB, 1, 1, 0))
    m.sl(0x9AC4, m.affichage_l(0x72DB, 1, 3, 0))
    loc = m.affichage_l(0x72DB, 1, 4, 0)
    m.sl(0x9B12, m.affichage_l(0x72DB, 1, 9, 0))
    m.sl(0x9AC0, m.affichage_l(0x72DB, 1, 5, 0))
    m.sb(0x9ADC, 1)
    m.sl(0x9AD4, m.affichage_l(0x72DB, 1, 6, 0))
    F_54aa(m)
    m.sw(0x9AAE, 0x9ED6)
    m.sw(0x9AE6, 0x20)
    m.sw(0x9AE8, 0)
    F_39424(m, 3, 0x8C, 0x58, 2, 0, loc, 0x80, 0, 0)
    F_39424(m, 4, 0x8B, 0x58, 2, 0, loc, 0x80, 0, 0)
    F_39424(m, 0, 0xF0, 0x5E, -1, 0, loc, 0x100, 0, 0x10)
    F_39424(m, 2, 0xA0, 0x78, 0, 0, loc, 0x100, 0, 0)
    m.sw(0x9AE4, 0)
    m.sw(0x9B10, 0x22)
    m.sw(0x9AEC, -1000)
    c = m.w(0xC242)
    if 0 <= c <= 3:                      # place du chasseur, de sa verriere
        y, dx, dy = ((0x8C, -0x37, -0x19), (0x82, -0x1E, -5), (0x86, 0, -2), (0x7E, -0x1C, -0xD))[c]
        m.sw(0x9AB8, 0x7C)
        m.sw(0x9ABA, y)
        m.sw(0x9ACC, 0x7C + dx)
        m.sw(0x9ACE, y + dy)
        if c == 0:
            m.sw(0x9AEA, 0x168)
    son = cockpit.son(m, 0x59E, ds, 0, 0x60, 0x40, 0, 9)
    m.sw(0xB0, 1)
    for _ in range(0x1E):
        F_394d3(m)
        m.sw(0x9ABA, m.w(0x9ABA) - 2)
        m.sw(0x9ACE, m.w(0x9ACE) - 2)
    m.affichage(0x8494, son, 0)
    m.sw(0x9AEC, m.w(0x9AB8) + 0xB4)
    m.sw(0x9AEE, m.w(0x9ABA) + 0x32)
    p = m.w(0x237B + 2 * g) & 0xFFFF
    son = cockpit.son(m, 0x58E, ds, 0, 0x60, 0x40, 0, 9)
    m.sw(0xB0, 1)
    for si in range(0x1E):
        if m.w(0xC752) == 0x1D:
            m.sw(0xB0, 1)
        F_394d3(m)
        m.sw(0x9AEC, m.w(0x9AEC) - 4)
        m.sw(0x9AEE, m.w(0x9AEE) - 1)
        if c == 0:
            m.sw(0x9AEA, m.w(0x9AEA) - 2)
        elif c in (1, 3) or c == 2 and si:
            m.sw(0x9ACC, m.w(0x9ACC) + 2)
        elif c == 2:
            m.sw(0x9ACE, m.w(0x9ACE) - 1)
        if si > 6 and m.d[p] != 0x40:
            m.sw(0x9AE4, _s8(m.d[p]))
            p += 1
    m.affichage(0x8494, son, 0)
    if hasattr(m, "ram"):
        import pilotes as P
        P.tm_remplir(m, 0xA98E, m.b(0x2E16) & 0xFF)
    args = (0, 0xA0, m.b(0x2E18) & 0xFF, m.w(0x2338 + 2 * g) & 0xFFFF)
    if hasattr(m, "ram"):
        T.F_109b2(m, cockpit.chaine_ds(m, 0x2457), *args)
    else:                                # (banc : frontiere, ecritures relevees)
        m.affichage(0x109B2, 0x2457, *args)
    m.affichage(0x7550, 0)
    m.affichage(0x7ADB, 0x12C)
    m.affichage(0x7F4F)
    for a in (0x9AD8, 0x9ABC, 0x9AC4):
        m.affichage(0x10612, m.l(a))
    m.affichage(0x10612, loc)
    for a in (0x9B12, 0x9AC0, 0x9AD4):
        m.affichage(0x10612, m.l(a))
    m.affichage(0x5490)
    if hasattr(m, "ram"):
        import pilotes as P
        P.tm_remplir(m, 0xA98E, m.b(0x2E16) & 0xFF)
    m.affichage(0x7F11)
    m.affichage(0x3F7B4, 0x1D)


# --- fin de la mission (0x40514 : 0x3f63c avant le debriefing ; 0x40143, 0x40301 apres) ------------
def F_3eeb7(m, s):                       # objet de decor s rendu (image, fin)
    m.affichage(0x70C4, (0xC754 + 4 * s) & 0xFFFF)
    ia.F_286e6(m, s)


def F_3ef82(m):                          # decor de la serie rendu (9F46, objets 2E08)
    m.affichage(0x70C4, 0x9F46)
    for si in range(4):
        di = m.w(0x2E08 + 2 * si)
        if di != -1:
            F_3eeb7(m, di)
            m.sw(0x2E08 + 2 * si, -1)


def F_3f66b(m):
    """Images des listes 2CDA / 2D22 rendues, escorte 3 ; pointeurs d'images des classes remis
    (comme avant la preparation)."""
    F_3e946(m, 0x2CDA, 0)
    F_3e946(m, 0x2D22, 0)
    m.affichage(0x30AFB, 3)
    for a in (0x5667, 0x57B4, 0x5745, 0x5618, 0x5765, 0x56F6):
        m.sl(a, 0)
    for a in (0x5E35, 0x5DC6, 0x5C79, 0x5C0A):
        m.sl(a, m.l(0x5EA4))
    m.sl(0x5D57, m.l(0x5CE8))


def F_3f63c(m):
    """Fin de la mission (si 2E12) : tampon de la vue, decor, asteroides (0x487be), objets 0 a 63
    (0x286e6), images rendus."""
    import asteroides as AST
    if m.w(0x2E12) == 0:
        return
    m.sw(0x2E12, 0)
    m.affichage(0x5363)
    m.sw(0xC2, 0)
    F_3ef82(m)
    AST.F_487be(m)
    for s in range(0x40):
        ia.F_286e6(m, s)
    F_3f66b(m)


def F_40120(m, p, n, k):                 # fiche du pilote p (98CA + 2 p) : missions + n, victoires + k
    f = m.w(0x98CA + 2 * p) & 0xFFFF
    m.sw(f + 0x20, m.w(f + 0x20) + n)
    m.sw(f + 0x22, m.w(f + 0x22) + k)


def F_40143(m):
    """Fiche du joueur (C240) : seuils de victoires 5 (C250) et 25 (C251), classe pilotee (C24C),
    missions (+0x20 : 1, 5, 10, 15 -> C24B / C252 a C254), victoires (+0x22 : + 9E12 ; un palier de
    5 franchi -> C27C + 1) ; ailiers 0-7 : celui de la mission (662C, D1A2) une mission et 9E16
    victoires, les autres vivants (C260) une chance sur 3 de rien, sinon une mission et 0 a 9E12."""
    c = m.w(0xC240) & 0xFFFF
    si, k = m.w(c + 0x22), m.w(0x9E12)
    if si < 5 and si + k >= 5:
        m.sb(0xC250, 1)
    elif si < 0x19 and si + k >= 0x19:
        m.sb(0xC251, 1)
    cl = m.w(0xC242)
    if m.b(0xC24C + cl) == 0:
        m.sb(0xC24C + cl, 1)
    si = int(si / 5)
    m.sw(c + 0x20, m.w(c + 0x20) + 1)
    n = m.w(c + 0x20)
    if n == 1:
        m.sb(0xC24B, 1)
    if n in (1, 5):
        m.sb(0xC252, 1)
    elif n == 10:
        m.sb(0xC253, 1)
    elif n == 15:
        m.sb(0xC254, 1)
    m.sw(c + 0x22, m.w(c + 0x22) + k)
    if int(m.w(c + 0x22) / 5) > si:
        m.sw(0xC27C, m.w(0xC27C) + 1)
    for di in range(8):
        if m.w(0x662C) != -1 and m.b(0xD1A2 + m.w(0x662C)) == di:
            F_40120(m, di, 1, m.w(0x9E16))
        elif m.w(0xC260 + 2 * di) == 0:
            r = ia.F_ae23(m, 2, 0)
            F_40120(m, di, r, 0 if r == 0 else ia.F_ae23(m, m.w(0x9E12), 0))


def _fiche_mission(m):                   # 9A88 + 0x5A (serie - 1) + 0x14 mission + 0xA
    return (m.w(0x9A88) + (m.b(0xC256) - 1) * 0x5A + m.b(0xC255) * 0x14 + 0xA) & 0xFFFF


def F_4026e(m):                          # points possibles de la mission (16 objectifs)
    f = _fiche_mission(m)
    return m16(sum(m.b(f + 4 + si) for si in range(0x10)))


def F_402af(m):                          # points des objectifs remplis (0x227ac : D25E + 0x19 i, bit 1)
    f = _fiche_mission(m)
    return m16(sum(m.b(f + 4 + si) for si in range(0x10) if m.b(0xD25E + 0x19 * si) & 2))


def F_40301(m):
    """Bilan : date (12E6) ; points (0x402af / 0x4026e : tous -> C27C + 1) cumules (C280) ; mission
    suivante (C255) ; fin de la serie : serie et classe suivantes selon les points (fiche de la
    serie : +2 missions, +3 seuil, +5 cinematique 3008, +6/+7 si atteint, +8/+9 sinon ; 300A),
    series faites (C258, C257), changement de chasseur (3000, 2FFA) ; medaille (3006) : seuil de la
    mission (+2) et 9D94 (C27E - 15 au moins 0, si 9E42)."""
    p = m.w(0x9558) & 0xFFFF
    m.sl(0x12E6, m.l(p))
    si = (m.w(0x9A88) + (m.b(0xC256) - 1) * 0x5A) & 0xFFFF
    di = _fiche_mission(m)
    a, b = F_402af(m), F_4026e(m)
    if a == b:
        m.sw(0xC27C, m.w(0xC27C) + 1)
    m.sw(0xC280, m.w(0xC280) + a)
    m.sb(0xC255, m.b(0xC255) + 1)
    if m.b(0xC255) >= m.b(si + 2):
        m.sw(0x3002, m.w(0xC242))
        m.sw(0x3008, m.b(si + 5))
        m.sb(0xC258 + m.b(0xC257), m.b(0xC256))
        m.sb(0xC257, m.b(0xC257) + 1)
        if m.w(si + 3) <= m.w(0xC280):
            m.sb(0xC256, m.b(si + 6))
            m.sw(0xC242, m.b(si + 7))
            m.sw(0x300A, 0)
        else:
            m.sb(0xC256, m.b(si + 8))
            m.sw(0xC242, m.b(si + 9))
            m.sw(0x300A, 1)
        if m.w(0x3002) != m.w(0xC242):
            m.sw(0x3000, 1)
            m.sw(0x2FFA, 1)
        m.sw(0xC280, 0)
        m.sb(0xC255, 0)
        bx = (m.w(0x9A88) + m.b(0xC256) * 0x5A) & 0xFFFF
        if m.b(bx + 5) == m.w(0x3008) and m.w(0x3008) < 0x40:
            m.sw(0x3008, -1)
    if m.w(0x9E42):
        m.sw(0x9D94, ia.maxi(m16(m.w(0xC27E) - 0xF), 0))   # (5, 10 ou 15 : toujours 15, l'original)
    if m.w(di + 2) <= m.w(0x9D94) and m.w(0x3006) == -1:
        m.sl(0x12E6, m.l(p))
        m.sw(0x3006, m.w(di))


def fin_avant_debrief(m, a, b):
    """0x406e0 : serie et mission suivantes gardees, celles de la mission (a, b) remises ; sans
    ejection (2FFE), promotion (briefing.promotion) et debriefing du commandant -> (serie et mission
    suivantes, debriefing joue)."""
    import briefing
    ns, nm = m.b(0xC256), m.b(0xC255)
    m.sb(0xC256, a)
    m.sb(0xC255, b)
    if m.w(0x2FFE):
        return ns, nm, False
    briefing.promotion(m)
    return ns, nm, True


def fin_apres_debrief(m, ns, nm, joue):
    """Apres le debriefing : promu (2FFC) -> grade + 1. (Puis les scenes qui suivent, la serie et la
    mission de celle qui vient de finir : funerailles d'un ailier... ; enfin fin_suivante.)"""
    if joue and m.w(0x2FFC):
        f = (m.w(0xC240) & 0xFFFF) + 0x1E
        m.sw(f, m.w(f) + 1)


def fin_suivante(m, ns, nm):
    """0x4082a : serie et mission suivantes remises."""
    m.sb(0xC256, ns)
    m.sb(0xC255, nm)
