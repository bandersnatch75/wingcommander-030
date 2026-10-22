#!/usr/bin/env python3
# Modele du mouvement du vol de l'original (docs/analyse.md, "Logique du vol") : virgule fixe 24.8
# au bit pres (fmul, fdiv, longueur), rotations, reorthonormalisation des axes, vitesse et position
# d'un objet. Reference pour le 68030 ; verifie contre le code original (tools-py/wc/test_vol.py).
# Tables (cosinus, longueur, classes) lues dans le segment des donnees : celui du banc (DGROUP
# vivant) ou celui de WC.EXE (donnees initiales).
import struct

M = 0xFFFFFFFF


def s32(x):
    x &= M
    return x - (1 << 32) if x & 0x80000000 else x


def fmul(a, b):
    """(a x b) >> 8 sur les valeurs absolues (produit 64 bits, 32 bits gardes), signe remis :
    troncature vers 0 (0x8a7a)."""
    r = ((abs(a) & M) * (abs(b) & M) >> 8) & M
    return s32(-r if (a < 0) != (b < 0) else r)


def fdiv(a, b):
    """(a x 256) / b sur les valeurs absolues, division longue de l'original (0x89ec) : 32 tours
    (zeros de tete sautes), puis 8 tours ou le bit sortant du quotient n'entre pas dans le reste ;
    signe remis."""
    q, d, r = abs(a) & M, abs(b) & M, 0
    n = 32
    while True:                         # zeros de tete
        c = q >> 31
        q = (q << 1) & M
        if c:
            break
        n -= 1
        if n == 0:
            q = 0
            break
    if n:
        while True:
            r = ((r << 1) | c) & M
            if r >= d:
                r -= d
                q |= 1
            n -= 1
            if n == 0:
                break
            c = q >> 31
            q = (q << 1) & M
        for _ in range(8):
            q = (q << 1) & M
            r = (r << 1) & M
            if r >= d:
                r -= d
                q |= 1
    return s32(-q if (a < 0) != (b < 0) else q)


class Tables:
    """Tables du segment des donnees (octets de DGROUP)."""

    def __init__(self, dgroup):
        self.d = bytes(dgroup)

    @classmethod
    def depuis_exe(cls, exe):
        """Donnees initiales du segment des donnees dans WC.EXE (fichier 0x1200 + 0x12310) : les
        tables du mouvement y sont (identiques en cours de partie ; classes : acceleration)."""
        d = exe[0x13510:0x13510 + 0x10000]
        return cls(d + bytes(0x10000 - len(d)))

    def mot(self, a):
        return struct.unpack_from("<H", self.d, a)[0]

    def octet(self, a):
        return self.d[a]

    def cos(self, angle):
        """0x8b45 / 0x8ae9 : table de 91 cosinus (DGROUP:3C92, 256 = 1), angle en degres."""
        a = angle % 360 if angle < 0 else angle
        t = lambda k: struct.unpack_from("<h", self.d, 0x3C92 + 2 * k)[0]
        if a < 90:
            return t(a)
        if a < 180:
            return -t(180 - a)
        if a < 270:
            return -t(a - 180)
        return t(360 - a)

    def sin(self, angle):
        a = angle + 360 if angle < 0 else angle
        t = lambda k: struct.unpack_from("<h", self.d, 0x3C92 + 2 * k)[0]
        if a < 90:
            return t(90 - a)
        if a < 180:
            return t(a - 90)
        if a < 270:
            return -t(270 - a)
        return -t(a - 270)

    def facteur(self, A, B):
        """Hypotenuse : facteur f (8.8) tel que hyp(A, B) ~ A x f >> 8 (0x8d72) : rapport B/A
        en 8.8 par une division 16 bits, puis le plus proche des cles d'un arbre binaire
        (cles DGROUP:4008, liens 3F54 / 3F55, facteurs 40BC)."""
        cl = 8
        if A >> 16:
            while A >> 16:
                A >>= 1
                B >>= 1
            while B >> 16:
                A >>= 1
                B >>= 1
            A >>= cl
        elif A == 0:
            return self.mot(0x416E)
        elif B >> 16:
            while B >> 16:
                A >>= 1
                B >>= 1
            A >>= cl
        else:
            while not (B & 0x8000) and cl:
                B = (B << 1) & 0xFFFF
                cl -= 1
            A >>= cl
        if A == 0:
            return self.mot(0x416E)
        q = (B // A) & 0xFFFF
        meilleur_noeud = 0x2A
        d = (q - self.mot(0x4060)) & 0xFFFF
        if q < self.mot(0x4060):
            c = self.octet(0x3F54 + 0x54)
            d = (-d) & 0xFFFF
        else:
            c = self.octet(0x3F55 + 0x54)
        meilleur = d
        while c != 0xFF:
            k = self.mot(0x4008 + 2 * c)
            e = (q - k) & 0xFFFF
            if q < k:
                suiv = self.octet(0x3F54 + 2 * c)
                e = (-e) & 0xFFFF
            else:
                suiv = self.octet(0x3F55 + 2 * c)
            if e < meilleur:
                meilleur = e
                meilleur_noeud = c
            c = suiv
        return self.mot(0x40BC + 2 * meilleur_noeud)

    def longueur(self, v):
        """0x8e41 : longueur approchee, hypotenuses successives depuis la plus grande composante
        (x max : z puis y ; y max : x puis z ; z max : x puis y)."""
        x, y, z = (abs(c) & M for c in v)
        if x > y:
            ordre = (z, x, y) if z > x else (x, z, y)
        else:
            ordre = (z, x, y) if z > y else (y, x, z)
        m, b1, b2 = ordre
        h = (self.facteur(m, b1) * m >> 8) & M
        return (self.facteur(h, b2) * h >> 8) & M


# --- vecteurs (110B) ---------------------------------------------------------------------------
def scalaire(a, b):                     # 0x273f4
    return s32(fmul(a[0], b[0]) + fmul(a[1], b[1]) + fmul(a[2], b[2]))


def vectoriel(a, b):                    # 0x2748e
    return [s32(fmul(a[1], b[2]) - fmul(a[2], b[1])), s32(fmul(a[2], b[0]) - fmul(a[0], b[2])),
            s32(fmul(a[0], b[1]) - fmul(a[1], b[0]))]


def normaliser(t, v):                   # 0x2754f
    n = s32(t.longueur(v))
    if n == 0:
        return list(v)
    return [fdiv(c, n) for c in v]


def tourner(t, angle, a, b, lacet=False):
    """0x27641 (tangage : haut, avant), 0x27957 (roulis : droite, haut) ; 0x277cc (lacet :
    droite, avant, signes inverses)."""
    c, s = t.cos(angle), t.sin(angle)
    a2, b2 = [], []
    for k in range(3):
        if lacet:
            a2.append(s32(fmul(a[k], c) + fmul(b[k], s)))
            b2.append(s32(fmul(b[k], c) - fmul(a[k], s)))
        else:
            a2.append(s32(fmul(a[k], c) - fmul(b[k], s)))
            b2.append(s32(fmul(a[k], s) + fmul(b[k], c)))
    return a2, b2


def reorthonormer(t, droite, haut, avant):      # 0x27c33
    droite = vectoriel(haut, avant)
    haut = vectoriel(avant, droite)
    return normaliser(t, droite), normaliser(t, haut), normaliser(t, avant)


# --- un objet --------------------------------------------------------------------------------
def rotations(t, o):
    """0x2b155 : o = dict(droite, haut, avant, tangage, lacet, roulis) ; chaque rotation non
    nulle est appliquee (puis reorthonormalisation) et sa vitesse ramenee de 1 vers 0."""
    o = dict(o)
    for nom in ("tangage", "lacet", "roulis"):
        a = o[nom]
        if a == 0:
            continue
        if nom == "tangage":
            o["haut"], o["avant"] = tourner(t, a, o["haut"], o["avant"])
        elif nom == "lacet":
            o["droite"], o["avant"] = tourner(t, a, o["droite"], o["avant"], lacet=True)
        else:
            o["droite"], o["haut"] = tourner(t, a, o["droite"], o["haut"])
        o["droite"], o["haut"], o["avant"] = reorthonormer(t, o["droite"], o["haut"], o["avant"])
        o[nom] = a + 1 if a < 0 else a - 1
    return o


def acceleration(t, i, classe, octet_d1a2):
    """0x26bda : acceleration de la classe (DGROUP:49DC + 0x6F x classe, +0x1C, mot long), + un
    tiers (division entiere vers 0) pour les objets 0-9 dont l'octet DGROUP:D1A2 + i depasse 8."""
    a = struct.unpack_from("<i", t.d, 0x49DC + 0x6F * classe + 0x1C)[0]
    if i < 10 and octet_d1a2 > 8:
        a = s32(a + int(a / 3))
    return a


def mouvement(t, o):
    """0x2b1e0, cas normal d'un vaisseau (type >= 11, etat < 5 et different de 1 / 3, mot
    C364 != 1) puis position += vitesse pour tout objet de type > 3. o : dict(i, type, etat,
    position, vitesse, avant, consigne, classe, d1a2, drapeaux_c38c) -> dict (position, vitesse,
    acc : pas de vitesse)."""
    o = dict(o)
    acc = [0, 0, 0]
    if o["type"] >= 11 and o["etat"] < 5 and o["etat"] not in (1, 3) and o["c364"] != 1:
        visee = [fmul(c, o["consigne"]) for c in o["avant"]]
        d = [s32(visee[k] - o["vitesse"][k]) for k in range(3)]
        n = s32(t.longueur(d))
        if n > 0:
            a = acceleration(t, o["i"], o["classe"], o["d1a2"])
            if (o["drapeaux_c38c"] & 1) and (a & M) < 0x500:
                a = 0x500
            cosinus = fdiv(scalaire(d, o["avant"]), n)
            a = (fmul(a, s32(cosinus + 0x200)) & M) >> 1
            r = fdiv(a, n)
            r = r if r <= 0x100 else 0x100
            acc = [fmul(c, r) for c in d]
        o["vitesse"] = [s32(acc[k] + o["vitesse"][k]) for k in range(3)]
    if o["type"] > 3:
        o["position"] = [s32(o["position"][k] + o["vitesse"][k]) for k in range(3)]
    o["acc"] = acc
    return o
