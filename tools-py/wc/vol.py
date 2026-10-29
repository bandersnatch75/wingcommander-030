#!/usr/bin/env python3
# Modele du mouvement du vol de l'original (docs/analysis.md, "Logique du vol") : virgule fixe 24.8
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
                next = self.octet(0x3F54 + 2 * c)
                e = (-e) & 0xFFFF
            else:
                next = self.octet(0x3F55 + 2 * c)
            if e < meilleur:
                meilleur = e
                meilleur_noeud = c
            c = next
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
    """0x2b1e0 : vaisseau (type >= 11, etat < 5, mot C364 != 1) : vitesse visee (etat 1,
    postcombustion : avant x vitesse de postcombustion, -200 de carburant ; etat 3 : nulle, -140 ;
    minuteur C68A decompte, a 0 l'etat revient a -1 et la consigne reprend ; sinon avant x
    consigne), pas de vitesse borne par l'acceleration (doublee en etats 1 et 3) ; puis, pour
    tout objet de type > 3, position += vitesse. o : dict(i, type, etat, minuteur, carburant,
    position, vitesse, avant, consigne, classe, d1a2, drapeaux_c38c, c364) -> dict mis a jour
    (+ acc : pas de vitesse ; c458 : octet d'etat du dessin, 2 ou 3, None si inchange). Les
    etats 5 et 6 (avant la vitesse : tirages au hasard) ne sont pas modelises."""
    o = dict(o)
    acc = [0, 0, 0]
    o["c458"] = None
    if o["type"] >= 11 and o["etat"] < 5 and o["c364"] != 1:
        visee = None
        if o["etat"] in (1, 3):
            o["minuteur"] = ((o["minuteur"] - 1 + 0x8000) & 0xFFFF) - 0x8000
            if o["minuteur"] == 0:
                o["etat"] = -1
            elif o["etat"] == 1:
                rec = 0x49DC + 0x6F * classe_(o)
                v = struct.unpack_from("<h", t.d, rec + 0x14)[0]
                v = (((v * 2 + 0x28) + 0x8000) & 0xFFFF) - 0x8000
                visee = [fmul(c, s32(v << 8)) for c in o["avant"]]
                o["carburant"] = s32(o["carburant"] - 200)
                o["c458"] = 3
            else:
                visee = [0, 0, 0]
                o["carburant"] = s32(o["carburant"] - 140)
        if visee is None:
            visee = [fmul(c, o["consigne"]) for c in o["avant"]]
        d = [s32(visee[k] - o["vitesse"][k]) for k in range(3)]
        n = s32(t.longueur(d))
        if n > 0:
            a = acceleration(t, o["i"], o["classe"], o["d1a2"])
            if (o["drapeaux_c38c"] & 1) and a < 0x500:
                a = 0x500
            if o["etat"] in (1, 3):
                a = s32(a << 1)
            cosinus = fdiv(scalaire(d, o["avant"]), n)
            a = (fmul(a, s32(cosinus + 0x200)) & M) >> 1
            r = fdiv(a, n)
            r = r if r <= 0x100 else 0x100
            acc = [fmul(c, r) for c in d]
            if o["etat"] != 1:
                o["c458"] = 2
        o["vitesse"] = [s32(acc[k] + o["vitesse"][k]) for k in range(3)]
    if o["type"] > 3:
        o["position"] = [s32(o["position"][k] + o["vitesse"][k]) for k in range(3)]
    o["acc"] = acc
    return o


def classe_(o):
    return o["classe"]


# --- commandes du joueur ---------------------------------------------------------------------
def m16(x):
    return ((x + 0x8000) & 0xFFFF) - 0x8000


def div16(a, b):
    """idiv : division vers 0."""
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q


def rotations_joueur(t, o):
    """0x5a2e : vitesses de rotation du joueur depuis le manche (C3AA tangage, C3AC lacet,
    C3AE roulis, -9..9) et les maximums de sa classe (DGROUP:C242 ; +0x20 lacet, +0x22 tangage,
    +0x24 roulis, degres par pas) : tangage = max x manche / 8, lacet et roulis : - max x manche
    / 8 (produit tronque a 16 bits, division vers 0). Etat 8 (vrille ?) : si BB8E = -1, sortie
    de l'etat quand les trois maximums depassent les vitesses, sinon le manche les freine.
    o : dict(classe, manche_tangage, manche_lacet, manche_roulis, etat, bb8e, tangage, lacet,
    roulis) -> dict mis a jour."""
    o = dict(o)
    rec = 0x49DC + 0x6F * o["classe"]
    mx = lambda k: struct.unpack_from("<h", t.d, rec + k)[0]
    if o["etat"] == 8:
        if o["bb8e"] != -1:
            return o
        if mx(0x20) > o["lacet"] and mx(0x22) > o["tangage"] and mx(0x24) > o["roulis"]:
            o["etat"] = -1
            return o
        o["lacet"] = m16(o["lacet"] - o["manche_lacet"])
        o["tangage"] = m16(o["tangage"] - o["manche_tangage"])
        return o
    o["tangage"] = div16(m16(mx(0x22) * o["manche_tangage"]), 8)
    o["lacet"] = div16(m16(-m16(mx(0x20) * o["manche_lacet"])), 8)
    o["roulis"] = div16(m16(-m16(mx(0x24) * o["manche_roulis"])), 8)
    return o


# touche (code du PC) -> axes du manche : (axis, +1 / -1) ; pave 7 9 1 3 : deux touches
_DIAG = {0x47: (0x48, 0x4B), 0x49: (0x48, 0x4D), 0x4F: (0x50, 0x4B), 0x51: (0x50, 0x4D)}
_AXES = {0x48: ("manche_tangage", 1), 0x50: ("manche_tangage", -1),
         0x4D: ("manche_lacet", 1), 0x4B: ("manche_lacet", -1),
         0x34: ("manche_roulis", 1), 0x53: ("manche_roulis", 1),
         0x33: ("manche_roulis", -1), 0x52: ("manche_roulis", -1)}


def manche_clavier(o):
    """0x5725 : manche au clavier. o : dict(touche (DGROUP:6609, octet signe), precedente
    (DGROUP:660A), maj (une touche Maj enfoncee), manche_*) -> dict (manche_*, c6 = 0 si un axis
    a bouge, rendu : 1 - nombre de keys inconnues). Un axis : sens oppose -> 0 ; Maj -> +-9 ;
    sous 9 : +1 ; a 9 : +1 si la touche precedente est relachee (bit 7), sinon -1 (de meme en
    negatif). Pave 5 : manche au centre (et curseur recentre)."""
    o = dict(o)
    k = o["touche"]
    liste = list(_DIAG.get(k, (k,)))
    rendu = 1
    for c in liste:
        if c == 0x4C:
            o["manche_tangage"] = o["manche_lacet"] = o["manche_roulis"] = 0
            continue
        if c not in _AXES:
            rendu -= 1
            continue
        axis, sens = _AXES[c]
        o["c6"] = 0
        v = o[axis] * sens
        if v < 0:
            v = 0
        else:
            if o["maj"]:
                v = 9
            if v < 9:
                v += 1
            elif o["precedente"] < 0:
                v += 1
            else:
                v -= 1
        o[axis] = v * sens
    o["rendu"] = rendu
    return o


def stick_mouse(t, x, y, rect, roulis=False):
    """Branche souris de 0x5aed : position (x, y) du curseur -> crans du manche. Ecart au
    centre de la vue (rect = x0, y0, x1, y1 : DGROUP:A816..A81C ; x : + 1), crans par les seuils
    DGROUP:00D1 (x) et 00DD (y) (premier seuil plus grand que l'ecart), +-8 a 4 pixels des
    bords, bornes a +-8. Sans bouton : lacet = cran x, tangage = cran y, roulis 0 ; bouton
    (roulis) : roulis = cran x (et la consigne varie de -cran y / 2, par 0x2fe2e). Rend (cran x,
    cran y)."""
    x0, y0, x1, y1 = rect
    seuil = lambda a, k: struct.unpack_from("<h", t.d, a + 2 * k)[0]
    dx = m16(x - div16(m16(x1 - x0), 2) + 1)
    dy = m16(y - div16(m16(y1 - y0), 2))
    i = 0
    while seuil(0xD1, i) <= abs(dx):
        i += 1
    sx = -i if dx < 0 else i
    j = 0
    while seuil(0xDD, j) <= abs(dy):
        j += 1
    sy = -j if dy < 0 else j
    if m16(x - 4) <= x0:
        sx = -8
    if m16(x + 4) >= x1:
        sx = 8
    if m16(y - 4) <= y0:
        sy = -8
    if m16(y + 4) >= y1:
        sy = 8
    sx = max(-8, min(8, sx))
    sy = max(-8, min(8, sy))
    return sx, sy


def changer_consigne(consigne, delta, vmax):
    """0x2d09b : consigne += delta, bornee par la vitesse maximale (mot DGROUP:AE60 + 2 i,
    << 8) puis par 0. Touches + / - (a chaque pas tant qu'elles sont enfoncees) : delta = +-256
    (0x2fe2e : -2 si la commande de vitesse est en panne) ; Retour arriere : consigne = 0."""
    c = s32(consigne + delta)
    m = s32(vmax << 8)
    if c > m:
        c = m
    if c < 0:
        c = 0
    return c


def postcombustion(t, o, n=8):
    """0x2f80d (Tab : 0x2fe88, s'il reste du carburant et que la commande n'est pas en panne) :
    si |vitesse| < 5 x vitesse de la classe (0x26ad0, << 8), l'etat passe a 1 (0x4588f : si
    l'etat est sous 7 ou sous 1) et le minuteur (C68A) a n (8 ; 2 pour prolonger quand il reste
    2 pas ou moins), ou 0 si l'etat n'est pas devenu 1. o : dict(i, etat, minuteur, vitesse,
    classe, d1a2, drapeaux_c38c) -> dict."""
    o = dict(o)
    lg = t.longueur(o["vitesse"])
    rec = 0x49DC + 0x6F * o["classe"]
    v = struct.unpack_from("<h", t.d, rec + 0x14)[0]
    if o["i"] < 10 and o["d1a2"] > 8:
        v = m16(v + div16(v, 3))
    seuil_ = (5 * (s32(v << 8) & M)) & M
    if lg < seuil_:
        if o["etat"] < 7 or o["etat"] < 1:
            o["etat"] = 1
        if o["etat"] == 8 and (o["drapeaux_c38c"] & 1):
            o["etat"] = -1
        o["minuteur"] = n if o["etat"] == 1 else 0
    return o


# --- IA des vaisseaux : actionneur ---------------------------------------------------------
def asservir(vitesse, vise, effort, vmax):
    """0x2cdd0 : rapproche la vitesse de rotation de l'angle restant vise (degres, ramene dans
    -180..180) d'au plus pas = max(1, |vitesse - vise| x vmax / effort) (produit tronque a 16
    bits, division vers 0), puis l'angle restant diminue de la vitesse without changer de signe.
    Effort nul : seul l'angle restant change. Rend (vitesse, vise)."""
    if effort != 0:
        if vise > 180:
            vise = m16(vise - 360)
        if vise < -180:
            vise = m16(vise + 360)
        pas_ = max(div16(m16(m16(abs(m16(vitesse - vise))) * vmax), effort), 1)
        if not (vise == vitesse and abs(vitesse) <= pas_):
            if vise > 0:
                d = max(min(m16(min(vise, pas_) - vitesse), pas_), -pas_)
            else:
                d = min(max(m16(max(vise, -pas_) - vitesse), -pas_), pas_)
            vitesse = m16(vitesse + d)
    if vise != 0:
        vise = max(m16(vise - vitesse), 0) if vise > 0 else min(m16(vise - vitesse), 0)
    return vitesse, vise


def actionneur(t, o):
    """0x2ceb6 (vaisseaux 1 a 9, type >= 11, apres la decision) : effort = somme des |vitesse
    - angle restant| des trois axes, puis asservissement de chaque axis (tangage : angle restant
    DGROUP:C6BE + 2 i, maximum +0x22 de la classe ; lacet : C378, +0x20 ; roulis : B8E2, +0x24).
    Etat 8 non modelise. o : dict(classe, tangage, lacet, roulis, vise_tangage, vise_lacet,
    vise_roulis) -> dict."""
    o = dict(o)
    rec = 0x49DC + 0x6F * o["classe"]
    mx = lambda k: struct.unpack_from("<h", t.d, rec + k)[0]
    effort = m16(abs(m16(o["tangage"] - o["vise_tangage"])) + abs(m16(o["lacet"] - o["vise_lacet"]))
                 + abs(m16(o["roulis"] - o["vise_roulis"])))
    for axis, k in (("tangage", 0x22), ("lacet", 0x20), ("roulis", 0x24)):
        o[axis], o["vise_" + axis] = asservir(o[axis], o["vise_" + axis], effort, mx(k))
    return o


# --- hasard ------------------------------------------------------------------------------------
def hasard(etat, n):
    """0x86b6 : nombre de 0 a n (n non signe sur 16 bits) ; etat : 32 bits (DGROUP:3BD0 mot
    haut, 3BD2 mot bas), registre a decalage : autant de decalages a gauche que n a de bits,
    0xB400 sur le mot bas a chaque bit sorti ; valeur = mot haut & masque, tirage refait tant
    qu'elle depasse n. Rend (valeur, nouvel etat). n = 0 : 0, etat inchange."""
    if n == 0:
        return 0, etat
    bits = n.bit_length()
    masque = (1 << bits) - 1
    while True:
        for _ in range(bits):
            c = etat >> 31
            etat = (etat << 1) & M
            if c:
                etat ^= 0xB400
        v = (etat >> 16) & masque
        if v <= n:
            return v, etat
