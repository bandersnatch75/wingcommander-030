#!/usr/bin/env python3
# Test de l'IA et des combats en 68030 (src/ia.i, src/combat.i) contre le modele (ia.py), sur des
# etats de parties reelles (capture_combat.py, test_objet68.py) :
#   test_ia68.py cas [GRAINE [OPS]] : cas -> build/data/iat.bin (etats en ordre 68000 : jamais
#     diffuse) ; OPS : numeros d'operations separes par des virgules (defaut : toutes)
#   test_ia68.py comparer : emu/hd/IAT.BIN (IAT.PRG dans Hatari) contre le modele : segment des
#     donnees entier apres l'appel, valeur rendue, sons (poignees 1, 2, 3...), appels d'affichage
#     (rendent 0, 1, 0, 1... ; 1, 0, 1... dans les cas impairs), branche non modelisee.
# Chaque cas part d'un etat, eventuellement force (manoeuvre, cible, etat, degats... : ecrits
# avec le modele puis convertis : correctifs en ordre 68000). Verifie aussi que la carte de l'etat
# (etat68.py) couvre chaque mot et mot long lu ou ecrit par le modele.
import os
import random
import struct
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import ia
import etat68
import etat_depart
import frontieres
import mission
import test_vol

RACINE = Path(__file__).resolve().parents[2]
ETATS = [RACINE / "build/data/etats_combat.npz", RACINE / "build/data/etats_reels.npz"]
CAS = RACINE / "build/data/iat.bin"
SORTIE = RACINE / "emu/hd/IAT.BIN"
TABLES = test_vol.TABLES


class MemT(ia.Mem):
    falcon = True                        # (8CF4 : recherche bornee, comme mission.i)
    """Memoire du modele : acces releves (carte), sons et affichages simules comme dans IAT.PRG.
    Pas releves : les lectures de _lire_objet et les ecritures qui ne changent rien (le modele,
    comme l'original, relit puis reecrit etat, minuteur, energie... de tous les objets jusqu'a
    60 : au-dela de 10, ces tableaux recouvrent leurs voisins ; sans effet, quel que soit l'ordre
    des octets, tant que la valeur ne change pas)."""

    def __init__(self, d, num=0):
        super().__init__(d, TABLES)
        self.acces = {}
        self.journal = []
        self.nsons = 0
        self.muet = 0
        self.num = num                   # numero du cas : parite des valeurs des affichages

    def affichage(self, off, *args):
        f = frontieres.FRONTIERES.get(off)
        if f:                            # (frontieres faites par le Falcon : mission.i)
            return f(self, *args) or 0
        self.journal.append(off)
        return (len(self.journal) - 1 + self.num) & 1

    def affichage_l(self, off, *args):
        f = frontieres.FRONTIERES.get(off)
        return (f(self, *args) or 0) if f else self.affichage(off)

    def tour(self, entrees):
        """Entrees scriptees d'un tour de boucle (clavier, peek, etats, evenements)."""
        clavier, peek, etats, evs = entrees
        self.file = [("clavier", clavier, None), ("peek", peek[0], peek)] + [
            ("etat", e, None) for e in etats] + [("poll", e[0], e) for e in evs]

    def entree(self, genre):
        if genre in ("d8d", "curseur"):      # (journalises, comme dans IAT.PRG)
            self.journal.append(0xEAD0 if genre == "d8d" else 0xCA76)
            return 0, None
        if not self.file or self.file[0][0] != genre:
            raise ia.NonModelise("entree %s (script)" % genre)
        _, v, ev = self.file.pop(0)
        return v, ev

    def son(self):
        self.nsons += 1
        return self.nsons

    def _a(self, a, t):
        if not self.muet:
            self.acces.setdefault(a & 0xFFFF, set()).add(t)

    def _ecrit(self, a, t, avant):
        if bytes(self.d[a & 0xFFFF:(a & 0xFFFF) + abs(t)]) != avant:
            self._a(a, t)

    def w(self, a):
        self._a(a, 2)
        return super().w(a)

    def sw(self, a, v):
        avant = bytes(self.d[a & 0xFFFF:(a & 0xFFFF) + 2])
        super().sw(a, v)
        self._ecrit(a, 2, avant)

    def l(self, a):
        self._a(a, 4)
        return super().l(a)

    def sl(self, a, v):
        avant = bytes(self.d[a & 0xFFFF:(a & 0xFFFF) + 4])
        super().sl(a, v)
        self._ecrit(a, 4, avant)

    def b(self, a):
        self._a(a, 1)
        return super().b(a)

    def sb(self, a, v):
        self._a(a, 1)
        super().sb(a, v)

    def vec(self, a):
        for k in range(3):
            self._a(a + 4 * k, 4)
        return super().vec(a)

    def svec(self, a, v):
        for k in range(3):
            self.sl(a + 4 * k, v[k])


def vecteur(args):
    return [ia.s32(x) for x in args[3:6]]


_lire_objet = ia._lire_objet


def lire_objet_muet(m, i):
    if isinstance(m, MemT):
        m.muet += 1
        try:
            return _lire_objet(m, i)
        finally:
            m.muet -= 1
    return _lire_objet(m, i)


ia._lire_objet = lire_objet_muet

# numero -> (nom, appel du modele (m, args) -> valeur rendue)
OPS = {
    1: ("objets 0x2b06b", lambda m, a: ia.F_2b06b(m)),
    2: ("duree de vie 0x2acf9", lambda m, a: ia.F_2acf9(m)),
    3: ("decision 0x2c0d0", lambda m, a: ia.F_2c0d0(m, a[0])),
    4: ("collisions 0x2b89d", lambda m, a: ia.F_2b89d(m, a[0])),
    5: ("animation 0x2b67b", lambda m, a: ia.F_2b67b(m, a[0])),
    6: ("manoeuvre 0x477e8", lambda m, a: ia.F_477e8(m, a[0])),
    7: ("tirs 0x2ea1d", lambda m, a: ia.F_2ea1d(m, a[0], a[1])),
    8: ("tir 0x2f228", lambda m, a: ia.F_2f228(m, a[0], a[1])),
    9: ("degats 0x2d349", lambda m, a: ia._degats(m, a[0], a[1], a[2], vecteur(a))),
    10: ("destruction 0x2e7c5", lambda m, a: ia.F_2e7c5(m, a[0], a[1])),
    11: ("vague 0x312dd", lambda m, a: ia.F_312dd(m)),
    12: ("pilote 0x4310f", lambda m, a: ia.F_4310f(m, a[0])),
    13: ("situation 0x449d4", lambda m, a: ia.F_449d4(m, a[0])),
    14: ("menace 0x43e01", lambda m, a: ia.F_43e01(m, a[0])),
    15: ("missile 0x2f782", lambda m, a: ia.F_2f782(m, a[0], a[1], a[2], a[3])),
    16: ("explosion 0x2e449", lambda m, a: ia.F_2e449(m, a[0])),
    17: ("debris 0x2e03b", lambda m, a: ia.F_2e03b(m, a[0])),
    18: ("pas complet 0x5515", lambda m, a: ia.F_5515(m)),
    19: ("fiche 0x2cacc", lambda m, a: ia.F_2cacc(m, a[0], a[1], a[2])),
    20: ("radio 0x2d2b8", lambda m, a: ia.F_2d2b8(m, a[0], a[1])),
    21: ("pas en continu 0x5515", None),     # (a[0] pas d'affilee, compares a chaque pas)
    22: ("boucle en continu 0x6ec3", None),  # (a[0] tours de boucle, entrees scriptees)
    23: ("etape du TrainSim 0x41adb", None),  # (etat construit depuis WC.EXE : etape, puis
                                             #  a[0] - 1 tours)
    24: ("mission de la campagne 0x40514", None),   # (idem : mission (a[2], a[3]), puis tours)
}
CONTINU, BOUCLE, ETAPE, MISSION = 21, 22, 23, 24
PARTIES = (CONTINU, BOUCLE, ETAPE, MISSION)     # (parties entieres, comparees pas a pas)
SCRIPTEES = (BOUCLE, ETAPE, MISSION)            # (entrees scriptees)
TOURS = int(__import__("os").environ.get("TOURS", "300"))
TOUCHES_VOL = [0x48, 0x50, 0x4B, 0x4D, 0x34, 0x33, 0x52, 0x53, 0x4C, 0x47, 0x49, 0x4F, 0x51, 0x39,
               0x0F, 0x37, 0x0C, 0x0D, 0x4A, 0x4E, 0x0E, 0x11, 0x14, 0x22, 0x1C]


def script_entrees(rnd, tours):
    """Entrees de tours de boucle, comme les rendrait le module d'entrees de l'original : par
    tour, Ctrl / Alt / Maj, etat courant (peek), 5 etats, evenements (souris, boutons, touches,
    manette) termines par la classe 0. Rend [(clavier, peek, etats, [evenements])]."""
    x, y, boutons, t = 160, 80, 0, 1000
    tenue = None                         # touche tenue
    res = []
    for _ in range(tours):
        t += rnd.randint(2, 4)
        evs = []
        if rnd.random() < 0.5:                         # souris
            dx, dy = rnd.randint(-40, 40), rnd.randint(-30, 30)
            x, y = max(0, min(319, x + dx)), max(0, min(199, y + dy))
            evs.append((13, dx, dy, t & 0xFFFF, t >> 16, boutons, x, y))
        if rnd.random() < 0.15:                        # boutons (1 gauche, 2 droit)
            b = rnd.choice([1, 2, 2, 3])
            boutons = rnd.choice([0, 1, 4, 5])
            evs.append((2, b, 0, t & 0xFFFF, t >> 16, boutons, x, y))
        elif rnd.random() < 0.1:
            boutons = 0
        if rnd.random() < 0.3:                         # touches : appui, repetition, relachement
            if tenue is not None and rnd.random() < 0.4:
                evs.append((3, tenue | 0x80, 0, t & 0xFFFF, t >> 16, boutons, x, y))
                tenue = None
            else:
                tenue = rnd.choice(TOUCHES_VOL)
                evs.append((3, tenue, 0, t & 0xFFFF, t >> 16, boutons, x, y))
        if rnd.random() < 0.03:                        # manette
            evs.append((6, 0, 0, t & 0xFFFF, t >> 16, 0, x, y))
        rnd.shuffle(evs)
        evs.append((0, 0, 0, t & 0xFFFF, t >> 16, boutons, x, y))
        clavier = (0, 0, 1 if rnd.random() < 0.15 else 0)
        peek = (0, 0, 0, t & 0xFFFF, t >> 16, boutons, x, y)
        etats = (6 if rnd.random() < 0.05 else 0, 13 if evs[0][0] == 13 or rnd.random() < 0.2 else 0,
                 3 if tenue is not None else 0, 0, 2 if boutons else 0)
        res.append((clavier, peek, etats, evs))
    return res


def coder_script(sc):
    out = bytearray()
    for clavier, peek, etats, evs in sc:
        out += bytes(clavier) + b"\0"
        out += struct.pack(">8h", *[ia.m16(v) for v in peek])
        out += struct.pack(">5h", *etats)
        for e in evs:
            out += struct.pack(">8h", *[ia.m16(v) for v in e])
    return bytes(out)
PAS_CONTINU = int(__import__("os").environ.get("PAS", "300"))


def mot(d, a):
    return struct.unpack_from("<h", d, a)[0]


def charger_etats():
    """Etats des parties de combat, plus un sur quatre des parties de test_objet68.py (memoire
    du Falcon : 64 Ko par etat), puis ceux de la tete d'une etape du TrainSim construits depuis
    WC.EXE (ETAPES : adversaire, graines)."""
    etats = []
    for k, f in enumerate(ETATS):
        if f.exists():
            etats += [bytes(d) for d in np.load(f)["dgroup"]][::4 if k else 1]
    exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
    etats += etats_campagne(exe)
    for adv, g in ETAPES + CAMPAGNE:
        r = random.Random(g)
        graines = [bytes(r.getrandbits(8) for _ in range(n)) for _, n in etat_depart.GRAINES]
        etats.append(etat_depart.etat_falcon(exe, adv if adv in range(4) else None, graines))
    return etats


def etats_campagne(exe):
    """Etats du vol des missions de la campagne : le modele joue la mission depuis l'etat du Falcon
    (frontieres du Falcon, entrees scriptees), instantanes a quelques tours (memoire du Falcon)."""
    import controle_falcon
    out = []
    for (a, b), g in CAMPAGNE:
        r = random.Random(g + 100)
        graines = [bytes(r.getrandbits(8) for _ in range(n)) for _, n in etat_depart.GRAINES]
        m = controle_falcon.MemF(etat_depart.etat_falcon(exe, None, graines), TABLES)
        mission.F_mission(m, a, b)
        for t, (clavier, peek, ets, evs) in enumerate(script_entrees(random.Random(g), TOURS_CAMPAGNE[-1] + 1)):
            if t in TOURS_CAMPAGNE:
                out.append(bytes(m.d))
            m.boucle = [("clavier", clavier, None), ("peek", peek[0], peek)] + [
                ("etat", e, None) for e in ets] + [("poll", e[0], e) for e in evs]
            if ia.tour_de_boucle(m):
                break
    return out


TOURS_CAMPAGNE = (60, 250, 400, 700, 1000)
ETAPES = [(adv, g) for g in (1, 2) for adv in range(4)]
CAMPAGNE = [((1, 0), g) for g in (1, 2)]        # (missions de la campagne : serie, numero)


# --- forcages (sur l'etat petit-boutiste, avec les fonctions du modele) -------------------------
OCTETS_VAIS = (0xC284, 0xBE4E, 0xBEA8, 0xC854, 0xC9B0, 0xC236, 0xCA4C, 0xC942, 0xC30E, 0xAE75,
               0xC078, 0xD236, 0xD22C, 0xC3A0, 0xC8B8, 0xBD0E, 0xBFD6, 0xCA3C, 0xB84A, 0xC8AE,
               0xC16E, 0xD1A2, 0xC458)
CHAMPS_VAIS = ([(a, 12) for a in etat68.VECTEURS + (0xADC4, 0xCA6A)]
               + [(a, 2) for a in etat68.MOTS_OBJ + etat68.MOTS_VAIS]
               + [(a, 4) for a in etat68.LONGS_OBJ + (0xBE6C,)]
               + [(0xC430, 4), (0xC988, 4), (0xC85E, 8), (0xC1FA, 6), (0xC472, 0x33)]
               + [(a, 1) for a in OCTETS_VAIS])


class MemF(ia.Mem):
    """Memoire des forcages : sons et affichages sans effet."""

    def son(self):
        return 0

    def affichage(self, off):
        return 0


def f_cloner(m, src, dst, dx):
    """Vaisseau dst = copie du vaisseau src, decale de dx (entier) en x."""
    for base, t in CHAMPS_VAIS:
        m.d[base + t * dst:base + t * dst + t] = m.d[base + t * src:base + t * src + t]
    p = m.vec(ia.pv(dst))
    m.svec(ia.pv(dst), [ia.s32(p[0] + (dx << 8)), p[1], p[2]])


def f_creer(m, k, classe, tireur, pres, dx, cible=-1):
    """Objet k de la classe, a dx (entier) de l'objet pres, a sa vitesse."""
    ia.F_2cacc(m, k, classe, tireur)
    p = m.vec(ia.pv(pres))
    m.svec(ia.pv(k), [ia.s32(p[0] + (dx << 8)), p[1], p[2]])
    m.svec(ia.VIT + 12 * k, m.vec(ia.VIT + 12 * pres))
    m.sb(ia.CIBLE + k, cible)


def f_pilote(m, i, p):
    """Pilote p (niveau, ou pilote nomme au-dela de 4 : octet D1A2 = p - 5, comme 0x31763)."""
    m.so(ia.PILOTE, i, p)
    m.sb(0xD1A2 + i, p - 5 if p > 4 else -1)


def f_hasard(m, a, b, c, d):
    """Etats des trois generateurs."""
    m.sw(0x3BD0, a)
    m.sw(0x3BD2, b)
    m.sw(0x87F2, c)
    m.sw(0x87F4, d)
    m.sw(0x7728, a ^ d)
    m.sw(0x772A, b ^ c)


def f_plein(m):
    """Plus de place libre parmi les objets 10-60 (objets de type 2, inertes)."""
    for k in range(10, 61):
        if m.o(ia.TYPE, k) == 0:
            m.so(ia.TYPE, k, 2)


def libre(types, de=10, a=61):
    return next((k for k in range(de, a) if types[k] == 0), None)


def campagne_cas(d, s, types, vaisseaux, rnd, ajouter):
    """Etats de la campagne : l'ailier (equipe 0, ordre 4) force dans ses modes 8 (compte 6647,
    rupture 6645, pilote) et 9 (etapes), l'ordre 3 (vaisseau designe, modes, compteur C236), la
    situation (agressivite au seuil : messages radio)."""
    so, sb, sw = ia.Mem.so, ia.Mem.sb, ia.Mem.sw
    ennemis = [j for j in vaisseaux if mot(d, ia.EQUIPE + 2 * j) != 0]
    for i in vaisseaux:
        if i == 0 or mot(d, ia.EQUIPE + 2 * i) != 0:
            continue
        for e in (0, 1, 2):
            ajouter(12, s, [i], [(so, (0xAE4C, i, 4)), (so, (0xCDE2, i, 9)), (sb, (0xBEA8 + i, e))])
        for v in (-3, -1, 0, 1, 2):
            for f in (0, 1):
                ajouter(12, s, [i], [(so, (0xAE4C, i, 4)), (so, (0xCDE2, i, 8)), (sw, (0x6647, v)),
                                     (sw, (0x6645, f)), (so, (ia.PILOTE, i, rnd.choice((3, 5, 6, 7, 8, 11))))])
        for mode in (-1, 1, 5, 6, 2):
            for c in (0, 4, 13):
                f = [(so, (0xAE4C, i, 3)), (so, (0xCDE2, i, mode)), (sb, (0xC236 + i, c))]
                if ennemis:
                    f.append((so, (0xD3E6, i, mot(d, 0xC974 + 2 * rnd.choice(ennemis)))))
                ajouter(12, s, [i], f)
        for agr in (14, 15):
            ajouter(13, s, [i], [(sb, (ia.AGRESSIVITE + i, agr)), (sw, (0x662C, i)),
                                 (sb, (0xD236 + i, -1))])


def lister_cas(etats, rnd, ops):
    """(op, etat, forcages, arguments) ; forcages : liste de (fonction, arguments) du modele."""
    liste = []

    def ajouter(op, s, args, forcages=()):
        if op in ops:
            liste.append((op, s, list(forcages), list(args) + [0] * (6 - len(args))))

    def hasard():
        return (f_hasard, tuple(rnd.getrandbits(16) for _ in range(4)))
    n0 = len(etats) - len(ETAPES) - len(CAMPAGNE)
    for s, d in enumerate(etats):
        if s >= n0 + len(ETAPES):                # (tete d'une mission : la mission seulement)
            a, b = CAMPAGNE[s - n0 - len(ETAPES)][0]
            if MISSION in ops:
                liste.append((MISSION, s, [], [TOURS + 1, rnd.getrandbits(16), a, b, 0, 0]))
            continue
        if s >= n0:                              # (tete d'une etape : l'etape seulement)
            if ETAPE in ops:
                liste.append((ETAPE, s, [], [TOURS + 1, rnd.getrandbits(16), 0, 0, 0, 0]))
            continue
        types = [mot(d, ia.TYPE + 2 * i) for i in range(61)]
        vaisseaux = [i for i in range(10) if types[i] >= 12]
        ajouter(1, s, [])
        ajouter(2, s, [])
        ajouter(11, s, [])
        ajouter(11, s, [], [(ia.Mem.sw, (0x660B, rnd.choice([0, 1, 2]))),
                            (ia.Mem.sw, (0xAC, 0))])
        ajouter(18, s, [])
        ajouter(CONTINU, s, [PAS_CONTINU])
        ajouter(CONTINU, s, [PAS_CONTINU], [hasard()])
        if BOUCLE in ops:
            liste.append((BOUCLE, s, [hasard()], [TOURS, rnd.getrandbits(16), 0, 0, 0, 0]))
        for i in range(61):
            t = types[i]
            if t >= 8:
                ajouter(4, s, [i])
            if t > 3:
                ajouter(5, s, [i])
            if 1 <= i and t in (10, 11, 12, 13):
                ajouter(3, s, [i])
            if 1 <= i < 10 and t == 13:          # grand vaisseau : ordres
                for o in (-1, 5, 2):
                    ajouter(3, s, [i], [(ia.Mem.so, (0xAE4C, i, o))])
        if mot(d, 0x3077) == 0:
            campagne_cas(d, s, types, vaisseaux, rnd, ajouter)
        for i in vaisseaux:
            if i == 0:
                continue
            ajouter(12, s, [i])
            ajouter(12, s, [i], [(ia.Mem.sb, (0xC9B0 + i, 1))])
            ajouter(13, s, [i])
            ajouter(14, s, [i])
            for man in rnd.sample(range(47), 8) + [-1]:
                f = [(ia.Mem.so, (ia.MANOEUVRE, i, man)), (ia.Mem.sb, (0xBEA8 + i, rnd.choice([0, 0, 1, 2, 3, 5, 8])))]
                if rnd.random() < 0.3:
                    f.append((ia.Mem.so, (0xC34E, i, rnd.randint(0, 12))))
                ajouter(6, s, [i], f)
            for c in (0, rnd.choice(vaisseaux)):
                ajouter(7, s, [i, c], [(ia.Mem.so, (0xBB8E, i, rnd.choice([0, -1, 3])))])
            n = d[0xC472 + 0x33 * i]
            for k in range(min(n, 8)):
                ajouter(8, s, [i, k])
            ajouter(15, s, [i, 0, 0x22, -1])
        for tgt in vaisseaux:
            for src in [rnd.choice(vaisseaux), -1] + [k for k in range(10, 61) if types[k] == 8][:1]:
                v = [rnd.randint(-256, 256) for _ in range(3)]
                ajouter(9, s, [src, tgt, rnd.choice([1, 5, 20, 60, 150, 400])] + v)
            ajouter(10, s, [rnd.choice(vaisseaux), tgt])
            if tgt:
                ajouter(16, s, [tgt])
                ajouter(17, s, [tgt])
        for k in range(10, 61):
            if types[k] in (8, 10, 11):
                ajouter(16, s, [k])
                break
        if 1 in vaisseaux and 0 in vaisseaux:
            variantes(s, types, rnd, ajouter, hasard)
    return liste


def variantes(s, types, rnd, ajouter, hasard):
    """Cas forces pour les branches que les parties du TrainSim ne parcourent pas."""
    so, sb, sw, sl = ia.Mem.so, ia.Mem.sb, ia.Mem.sw, ia.Mem.sl
    i = 1
    k = libre(types)                     # place libre (10-60)
    v = libre(types, 2, 10)              # place libre parmi les vaisseaux
    # pilote : visee en mode 0, pilote nomme, equipe, tenue, agressivite, cible absente
    for man in rnd.sample(range(47), 6):
        f = [hasard(), (so, (ia.MANOEUVRE, i, man)), (sb, (0xBEA8 + i, rnd.randint(0, 12))),
             (so, (0xC34E, i, rnd.randint(0, 12))), (sb, (0xB84A + i, rnd.choice([0, 1]))),
             (f_pilote, (i, rnd.randint(0, 17)))]
        if rnd.random() < 0.3:
            f.append((sb, (ia.CIBLE + i, -1)))
        if rnd.random() < 0.3:
            f.append((sb, (ia.AGRESSIVITE + i, rnd.randint(-5, 40))))
        ajouter(6, s, [i], f)
    for _ in range(3):
        f = [hasard(), (so, (ia.EQUIPE, i, rnd.randint(0, 2))),
             (f_pilote, (i, rnd.randint(0, 17))), (sb, (ia.AGRESSIVITE + i, rnd.randint(-5, 40))),
             (sb, (0xC942 + i, rnd.choice([0, 0, 3]))), (so, (ia.SITUATION, i, rnd.randint(-1, 8))),
             (so, (ia.MANOEUVRE, i, rnd.choice([-1, 2, 14, 29]))), (sb, (0xC9B0 + i, 1)),
             (sb, (0xB84A + i, rnd.choice([0, 1])))]
        if rnd.random() < 0.3:
            f += [(sw, (ia.CONSIGNE + 4 * 0, 0)), (sw, (ia.CONSIGNE + 2, 0))]
        if rnd.random() < 0.3:
            f += [(sw, (0x662C, i)), (sb, (0xD236 + i, -1))]
        if rnd.random() < 0.3:
            f.append((so, (ia.ETAT, 0, 9)))
        ajouter(13, s, [i], f)
        ajouter(12, s, [i], f)
    # escorte et formation : deuxieme et troisieme vaisseaux, chef, ordres, modes
    if v is not None:
        for _ in range(3):
            mode = rnd.choice([-1, 8, 8, 4, 6, 1])
            f = [hasard(), (f_cloner, (i, v, rnd.choice([-3000, -600, 150, 2500, 9000]))),
                 (so, (0xC960, v, rnd.choice([i, i, -1]))), (so, (0xAE4C, v, rnd.choice([4, 4, 2, 5]))),
                 (so, (0xCDE2, v, mode)), (so, (0xCDE2, i, rnd.choice([4, 6, 1, -1]))),
                 (sb, (0xC9B0 + v, 1)), (sb, (0xB84A + v, rnd.choice([0, 1]))),
                 (so, (0xC1FA, 3 * v, rnd.randint(-300, 300))), (so, (0xC1FA, 3 * v + 1, rnd.randint(-300, 300))),
                 (so, (0xC1FA, 3 * v + 2, rnd.randint(-300, 300))), (so, (ia.EQUIPE, v, rnd.choice([0, 1, 2]))),
                 (so, (0xD3E6, v, rnd.randint(-1, 3))), (f_pilote, (v, rnd.choice([2, 4, 15, 16])))]
            ajouter(12, s, [v], f)
            ajouter(1, s, [], f)
        # leurre (type 11) qui vise i : situation 6, manoeuvre 32
        f = [hasard(), (f_creer, (v, rnd.choice([0x1C, 0x1D, 0x1F]), 0, 0, 800, i)),
             (sb, (0xC9B0 + i, 1)), (so, (ia.MANOEUVRE, i, rnd.choice([32, 32, -1]))),
             (sb, (ia.AGRESSIVITE + i, rnd.randint(0, 40))), (so, (ia.EQUIPE, i, rnd.choice([0, 2, 2]))),
             (f_pilote, (i, rnd.choice([1, 3, 7])))]
        ajouter(12, s, [i], f)
        ajouter(6, s, [i], f)
        ajouter(13, s, [i], f)
        # leurres : decision (0x1C a 0x1F), collision
        for cl in (0x1C, 0x1D, 0x1E, 0x1F):
            f = [hasard(), (f_creer, (v, cl, 0, 0, rnd.choice([200, 1500]), rnd.choice([-1, i]))),
                 (so, (0xC364, v, rnd.choice([4, 4, 1]))), (sw, (0xC0B8, 4 * rnd.randint(0, 9)))]
            ajouter(3, s, [v], f)
            ajouter(2, s, [], f + [(so, (0xBB8E, v, rnd.choice([0, 1])))])
            g = [hasard(), (f_creer, (v, cl, 0, i, 10, -1)), (sb, (0xAE75 + v, 0))]
            ajouter(4, s, [v], g)
        # chocs de vaisseaux (y compris un vaisseau amiral, type 13)
        for cl in (None, 4):
            f = [hasard(), (f_cloner, (i, v, 0))]
            if cl is not None:
                f.append((ia.F_2cacc, (v, cl, -1)))
            f.append((f_creer_pres, (v, 0, rnd.choice([30, 120]))))
            ajouter(4, s, [0], f)
            ajouter(4, s, [v], f)
    # tirs, missiles, objets qui touchent
    if k is not None:
        for cl, tireur, cible in ((0x18, 1, 0), (0x19, 0, 1), (0x1B, 1, 0), (0x21, 0, 1), (0x21, -1, 1),
                                  (0x22, -1, 0), (0x22, -1, 1)):
            f = [hasard(), (f_creer, (k, cl, tireur, cible, 5)), (sb, (0xAE75 + k, 0)),
                 (sw, (0xBC, 1)), (sw, (0xBA, 1)), (sw, (0x6624, rnd.choice([0, 0, 4])))]
            ajouter(4, s, [k], f)
            ajouter(1, s, [], f)
        # duree de vie des objets de chaque type
        for cl, mn in ((0x3C, 0), (0x3C, -1), (0x29, 0), (0x37, 5), (0x1B, 1), (0x18, 1), (0x21, 1),
                       (0x1C, 0), (0x1E, 1), (0x30, 3)):
            o = v if 0x1C <= cl <= 0x20 else k
            if o is None:
                continue
            f = [hasard(), (f_creer, (o, cl, 1, 0, 3000)), (so, (0xBB8E, o, mn)),
                 (sb, (0xAE75 + o, rnd.choice([0, 2]))), (so, (ia.ECRAN_X, o, rnd.choice([-0x7FFF, 10])))]
            if cl == 0x3C:
                f.append((so, (ia.TYPE, o, 4)))
            ajouter(2, s, [], f)
            ajouter(5, s, [o], f)
        # missile pres d'un vaisseau (0x43536)
        f = [hasard(), (f_creer, (k, 0x21, 0, 1, rnd.choice([20, 60, 300]))), (so, (0xBB8E, k, -1))]
        ajouter(3, s, [k], f)
    # agonie d'un vaisseau, manoeuvres 0 et 1, vaisseau de classe 8 pres du joueur
    for e, man, bb in ((9, 0, 1), (5, 0, 1), (5, 1, 1), (5, 1, 2), (9, 2, 0)):
        f = [hasard(), (so, (ia.ETAT, i, e)), (so, (ia.MANOEUVRE, i, man)), (so, (0xBB8E, i, bb)),
             (so, (0xC364, i, rnd.choice([0, 7]))), (sb, (0xC30E + i, rnd.choice([i, -1]))),
             (so, (ia.EQUIPE, i, rnd.choice([0, 1, 2]))), (sw, (0x662C, rnd.choice([-1, 0]))),
             (sb, (0xCA3C + i, 0))]
        ajouter(2, s, [], f)
    f = [hasard(), (so, (ia.CLASSE, i, 8)), (sw, (0xB8, 1)), (sb, (0xC9C, 1)), (so, (0xBB8E, i, 5))]
    ajouter(2, s, [], f)
    # degats : boucliers et blindage vides, pilote nomme, energie, joueur (systemes du cockpit)
    for tgt in (i, 0, i, 0, 0, 0):
        f = [hasard(), (sw, (0xBA, 1)), (sw, (0xC430 + 4 * tgt, 0)), (sw, (0xC432 + 4 * tgt, 0)),
             (f_pilote, (tgt, rnd.choice([0, 2, 4, 8, 15, 17]))),
             (sw, (0x662C, rnd.choice([-1, i]))), (sb, (0xC270 + 1, rnd.choice([0, 0x21]))),
             (sb, (0xD22C + tgt, rnd.randint(0, 6))), (sb, (0xC8B8 + tgt, rnd.randint(1, 4)))]
        for c in range(4):
            f.append((sw, (0xC85E + 8 * tgt + 2 * c, rnd.choice([0, 0, 5]))))
        if rnd.random() < 0.3:
            f.append((sl, (0xBE6C + 4 * tgt, rnd.choice([0, 300]))))
        if rnd.random() < 0.2:
            f.append((f_plein, ()))
        for src in (1 - (tgt != 0), -1, k if k is not None else -1):
            g = list(f)
            if src == k and k is not None:
                g.append((f_creer, (k, rnd.choice([0x18, 0x22, 0x21]), 1, tgt, 50)))
            vv = [rnd.randint(-256, 256) for _ in range(3)]
            ajouter(9, s, [src, tgt, rnd.choice([30, 90, 200, 600, 2000])] + vv, g)
    # destruction, victoire, explosion sans place libre
    f = [hasard(), (sw, (0x65A, 1)), (sw, (0x3077, 0)), (so, (ia.EQUIPE, i, 1)),
         (f_loin, (i, 20000))]
    ajouter(10, s, [0, i], f)
    for _ in range(2):
        f = [hasard(), (sw, (0xBA, rnd.choice([0, 1]))), (sw, (0x65A, 1)), (sw, (0x3077, 0)),
             (f_pilote, (i, rnd.choice([2, 13, 8, 14, 15]))), (sb, (0xC270 + rnd.randint(0, 2), 0x21)),
             (so, (ia.EQUIPE, i, rnd.choice([0, 1, 2]))), (sw, (0x662C, rnd.choice([-1, i]))),
             (sw, (0x6626, rnd.choice([-1, i]))), (so, (ia.CLASSE, i, rnd.randint(9, 21)))]
        ajouter(10, s, [0, i], f)
        ajouter(10, s, [i, 0], f)
        ajouter(16, s, [i], f + [(f_plein, ())])
        ajouter(17, s, [i], f + [(f_plein, ())])
    # le joueur : pannes (D24D), boucliers ; fumee d'un vaisseau endommage
    f = [hasard(), (sb, (0xD24D, rnd.randint(1, 3))), (sw, (0xC0B8, rnd.randint(0, 50))),
         (sw, (0xC430, rnd.randint(0, 200))), (so, (0xBE3A, 0, 50)), (so, (0xBE3A, i, 50)),
         (so, (0xC17A, i, 20)), (sw, (0xC752, 0)), (so, (ia.ECRAN_X, i, 5))]
    ajouter(1, s, [], f)
    ajouter(5, s, [i], f)
    ajouter(5, s, [i], f + [(sw, (0xC752, 1))])
    # menace connue (y compris celle du joueur), reaction en cours
    f = [hasard(), (so, (ia.MENACE, i, 0)), (so, (ia.DELAI_MENACE, i, rnd.choice([3, 40]))),
         (sb, (0xC854 + i, 0)), (so, (ia.DRAPEAUX, i, 1)), (so, (0xBE26, i, rnd.choice([1, 3])))]
    ajouter(14, s, [i], f)
    ajouter(14, s, [i], [hasard(), (so, (ia.MENACE, i, -1)), (so, (ia.MENACE, 0, i)),
                         (so, (ia.DELAI_MENACE, 0, rnd.choice([3, 40])))])
    # toutes les manoeuvres, a des etapes au hasard
    for man in range(47):
        f = [hasard(), (so, (ia.MANOEUVRE, i, man)), (sb, (0xBEA8 + i, rnd.randint(0, 13))),
             (so, (0xC34E, i, rnd.randint(0, 25))), (sb, (0xB84A + i, rnd.choice([0, 1]))),
             (so, (ia.ETAT, i, rnd.choice([-1, -1, 1, 5])))]
        if man in (39, 40, 2, 25, 42) and rnd.random() < 0.5:
            f.append((sb, (ia.CIBLE + i, -1)))
        ajouter(6, s, [i], f)
    # situations d'un pilote sans table (equipe 0 ou 2, pas de pilote nomme)
    for _ in range(4):
        f = [hasard(), (f_pilote, (i, rnd.randint(0, 4))), (so, (ia.EQUIPE, i, rnd.choice([0, 2]))),
             (sb, (ia.AGRESSIVITE + i, rnd.randint(-5, 40))),
             (so, (ia.SITUATION, i, rnd.randint(-1, 8))), (sb, (0xC942 + i, rnd.choice([0, 2]))),
             (so, (ia.MANOEUVRE, i, rnd.choice([-1, 5])))]
        for c in range(4):
            f.append((sw, (0xC85E + 8 * i + 2 * c, rnd.choice([0, 3, 50]))))
        ajouter(13, s, [i], f)
    # un ennemi derriere i, qui le vise (poursuite : 0x45500)
    if v is not None:
        f = [hasard(), (f_cloner, (i, v, 0)), (f_derriere, (v, i, rnd.choice([800, 3000]))),
             (sb, (ia.CIBLE + v, i)), (so, (ia.EQUIPE, v, 1)), (so, (ia.EQUIPE, i, 2)),
             (sb, (0xC9B0 + i, 1)), (so, (0xAE4C, i, 4)), (so, (0xC960, i, v)),
             (so, (0xCDE2, v, 1)), (so, (0xCDE2, i, rnd.choice([4, 6])))]
        ajouter(12, s, [i], f)
        # chef perdu : deux escortes du meme chef
        w = libre(types, v + 1, 10)
        if w is not None:
            f = [hasard(), (f_cloner, (i, v, 1500)), (f_cloner, (i, w, -1500)),
                 (so, (ia.MANOEUVRE, i, 9)), (so, (0xC960, v, i)), (so, (0xC960, w, i)),
                 (so, (0xAE4C, v, 4)), (so, (0xC960, i, rnd.choice([-1, w]))), (sb, (0xC9B0 + v, 1))]
            ajouter(12, s, [v], f)
        # vaisseau amiral (type 13) : agonie, explosion
        f = [hasard(), (f_cloner, (i, v, 4000)), (ia.F_2cacc, (v, 4, -1)), (so, (ia.ETAT, v, 9)),
             (so, (0xBB8E, v, 5))]
        ajouter(2, s, [], f)
        ajouter(16, s, [v], f)
        # cible amirale (type 13) sur le cote : situation 0
        f = [hasard(), (f_cloner, (i, v, 0)), (ia.F_2cacc, (v, 4, -1)), (f_cote, (v, i, 3000)),
             (sb, (ia.CIBLE + i, v)), (so, (ia.EQUIPE, i, 2)), (so, (ia.EQUIPE, v, 0)),
             (f_pilote, (i, rnd.randint(0, 4))), (sl, (ia.CONSIGNE + 4 * v, 0x5000)),
             (sb, (0xC942 + i, 0))]
        ajouter(13, s, [i], f)
        # ami du joueur (equipe 1) sans cible, un ennemi en vol (0x43e60, 0x45cb9)
        for _ in range(2):
            f = [hasard(), (f_cloner, (i, v, rnd.choice([3000, 12000]))), (so, (ia.EQUIPE, v, 2)),
                 (so, (ia.EQUIPE, i, 1)), (so, (ia.EQUIPE, 0, 1)), (sb, (ia.CIBLE + i, -1)),
                 (sb, (ia.CIBLE + v, rnd.choice([0, -1]))), (f_loin, (i, rnd.choice([2000, 9000])))]
            ajouter(13, s, [i], f)
        # messages radio d'une victoire de l'ailier (0x2d2b8)
        for a in (i, v):
            f = [hasard(), (f_cloner, (i, v, 2000)), (sw, (0x662C, a)), (sb, (0xC30E + i, v)),
                 (sb, (0xC30E + v, rnd.choice([i, v, -1]))), (so, (ia.EQUIPE, 0, 1)),
                 (so, (ia.EQUIPE, v, rnd.choice([1, 2]))), (so, (ia.ETAT, i, rnd.choice([-1, 9]))),
                 (sw, (0x3077, 0)), (sw, (0xAC, 0)), (f_pilote, (a, rnd.choice([2, 15])))]
            ajouter(20, s, [i, 0], f)
            ajouter(20, s, [v, a], f)
        # ami (equipe 1) en vol : musique de la victoire (0x7fff)
        f = [hasard(), (f_cloner, (i, v, 3000)), (so, (ia.EQUIPE, v, 1)), (sw, (0x65A, 1)),
             (sw, (0x3077, 0)), (so, (ia.EQUIPE, i, 1)), (f_pilote, (i, rnd.choice([3, 7])))]
        ajouter(10, s, [rnd.choice([0, v]), i], f)
        # tir de l'ailier (662C) sur un vaisseau de l'equipe 1
        if k is not None:
            f = [hasard(), (sw, (0x662C, i)), (f_creer, (k, 0x18, i, 0, 20)), (so, (ia.EQUIPE, 0, 1)),
                 (sw, (0xBA, 1)), (sw, (0xC430, 0)), (sw, (0xC432, 0))]
            for c in range(4):
                f.append((sw, (0xC85E + 2 * c, 0)))
            ajouter(9, s, [k, 0, 2000, 0, 0, 256], f)
    # leurre tire par i (0x471a4), missile qui touche (deja arme ou non)
    if v is not None:
        f = [hasard(), (f_creer, (v, 0x1C, i, i, 3000)), (so, (ia.MANOEUVRE, i, 28)),
             (sb, (0xBEA8 + i, 0))]
        ajouter(6, s, [i], f)
    if k is not None:
        f = [hasard(), (f_creer, (k, 0x21, 0, 1, 5)), (sb, (0xAE75 + k, rnd.choice([0, 2]))),
             (sw, (0x6624, rnd.choice([0, 4]))), (sb, (0xC30E + k, rnd.choice([0, 1])))]
        ajouter(4, s, [k], f)
        f = [hasard(), (f_creer, (k, 0x21, 0, 1, 20)), (so, (0xBB8E, k, 5))]
        ajouter(3, s, [k], f)
    # arme 0x1B (tir pousse, 0x2e9a6), tir du joueur sans place libre
    f = [hasard(), (sw, (0xC473 + 0x33 * i, 0x1B)), (so, (0xBB8E, i, 0)), (sb, (0xC477 + 0x33 * i, 0))]
    ajouter(7, s, [i, 0], f)
    ajouter(8, s, [i, 0], f)
    ajouter(8, s, [0, 0], [hasard(), (f_plein, ()), (f_eclats, ())])
    # sante faible (agressivite), situation 6 et agressivite >= 30
    f = [hasard(), (sb, (ia.AGRESSIVITE + i, rnd.randint(25, 40))), (sb, (0xD22C + i, 5))]
    for c in range(4):
        f.append((sw, (0xC85E + 8 * i + 2 * c, 0)))
    ajouter(13, s, [i], f)
    # fiches d'objets, agressivite des objets 12 et plus
    for _ in range(2):
        if k is not None:
            ajouter(19, s, [k, rnd.choice([0x18, 0x19, 0x1A, 0x1B, 0x21]) if rnd.random() < 0.3
                            else rnd.randint(0x22, 0x39), rnd.randint(-1, 9)], [hasard()])
            ajouter(19, s, [k, 0x3B, -1], [hasard()])
        if v is not None:
            ajouter(19, s, [v, rnd.choice(list(range(0x16)) + list(range(0x1C, 0x21))),
                            rnd.randint(-1, 9)], [hasard()])
    # vague : fiches de pilote
    f = [hasard(), (sw, (0x660B, rnd.choice([0, 1]))), (sw, (0xAC, 0)), (sw, (0x3077, rnd.choice([0, 1])))]
    if rnd.random() < 0.5:
        f.append((sw, (0x9560, rnd.randint(0, 7))))
    for x in range(5, 13):
        f.append((sw, (0xC256 + 2 * x, rnd.choice([0, 0, 1]))))
    formation = rnd.choice([-1, -1, 0, 1])         # (meme formation pour toute la vague)
    for p in range(8):
        fp = 0x6E80 + 0x2A * p
        if rnd.random() < 0.1:
            f.append((sw, (fp, 0x16)))
        f += [(sw, (fp + 6, rnd.choice([2, 4, 8, 5, 7]))), (sw, (fp + 0x20, rnd.randint(0, 17))),
              (sb, (fp + 0x26, 0)), (sb, (fp + 0x28, formation)),
              (sb, (fp + 0x27, rnd.choice([-1, -1, 0]))), (sb, (fp + 0x1B, rnd.randint(0, 5)))]
    ajouter(11, s, [], f)


def f_derriere(m, v, i, d):
    """v derriere i, a d, son nez sur lui (memes axes)."""
    for a in (ia.DROITE, ia.HAUT, ia.AVANT):
        m.svec(a + 12 * v, m.vec(a + 12 * i))
    p, av = m.vec(ia.pv(i)), m.vec(ia.AVANT + 12 * i)
    m.svec(ia.pv(v), [ia.s32(x - ia.fmul(c, d << 8)) for x, c in zip(p, av)])


def f_cote(m, v, i, d):
    """v a d de i, sur sa droite."""
    p, dr = m.vec(ia.pv(i)), m.vec(ia.DROITE + 12 * i)
    m.svec(ia.pv(v), [ia.s32(x + ia.fmul(c, d << 8)) for x, c in zip(p, dr)])


def f_loin(m, i, d):
    """i a d du joueur, en x."""
    p = m.vec(ia.pv(0))
    m.svec(ia.pv(i), [ia.s32(p[0] + (d << 8)), p[1], p[2]])


def f_eclats(m):
    """Eclats (type 4) parmi les objets 0x22-0x29 : remplaces par les tirs du joueur."""
    for k in range(0x22, 0x2A):
        if m.o(ia.TYPE, k) == 2:
            m.so(ia.TYPE, k, 4)


def f_creer_pres(m, v, j, d):
    """Le vaisseau v contre j (a d du contact)."""
    p = m.vec(ia.pv(j))
    r = m.o(ia.RAYON, j) + m.o(ia.RAYON, v) - d
    m.svec(ia.pv(v), [ia.s32(p[0] + (r << 8)), p[1], p[2]])
    m.sb(0xC078 + v, -1)
    m.sb(0xC078 + j, -1)


def appliquer(d, forcages):
    m = MemF(d, TABLES)
    for f, a in forcages:
        f(m, *a)
    return bytes(m.d)


class TropLong(Exception):
    pass


def jouable(etats, c):
    """Le modele joue-t-il le cas jusqu'au bout (2 s au plus, pas d'erreur autre qu'une branche
    non modelisee) ? Sinon le cas est ecarte (etat force impossible : boucle sans fin du
    placement d'une vague, vecteur de la camera nul...)."""
    import signal

    def alarme(*_):
        raise TropLong()
    op, s, forcages, args = c
    if op in PARTIES:                    # (partie entiere : comparee pas a pas)
        return True
    signal.signal(signal.SIGALRM, alarme)
    signal.setitimer(signal.ITIMER_REAL, 2)
    try:
        d = appliquer(etats[s], forcages) if forcages else etats[s]
        OPS[op][1](MemT(d), args)
    except ia.NonModelise:
        pass
    except Exception:
        return False
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
    return True


LOTS = RACINE / "build/data/iat_lots"     # lots : etats et cas (memoire du Falcon)
TAILLE_LOT = 6 << 20


def cas(graine, ops):
    """Cas -> lots build/data/iat_lots/LOTn.BIN (au plus 6 Mo : etats en ordre 68000, puis cas ;
    format de src/iat.s) ; le nombre de lots est ecrit dans LOTS.TXT."""
    etats = charger_etats()
    rnd = random.Random(graine)
    liste = lister_cas(etats, rnd, ops)
    n0 = len(liste)
    liste = [c for c in liste if jouable(etats, c)]
    if len(liste) != n0:
        print(f"{n0 - len(liste)} cas ecartes (le modele ne les joue pas)")
    images = {}
    lots, lot, taille = [], None, 0
    for op, s, forcages, args in liste:
        if s not in images:
            images[s] = etat68.convertir(etats[s])
        corr = b""
        if forcages:
            im = etat68.convertir(appliquer(etats[s], forcages))
            diff = [a for a in range(0x10000) if im[a] != images[s][a]]
            corr = b"".join(struct.pack(">HBB", a, im[a], 0) for a in diff)
        if lot is None or (s not in lot[0] and taille + 0x10000 + len(corr) > TAILLE_LOT):
            lot, taille = ([], []), 6
            lots.append(lot)
        if s not in lot[0]:
            lot[0].append(s)
            taille += 0x10000
        script = coder_script(script_entrees(random.Random(args[1]), args[0])) if op in SCRIPTEES \
            else b""
        lot[1].append(struct.pack(">HH6iH", op, lot[0].index(s), *[ia.s32(x) for x in args],
                                  len(corr) // 4) + corr + struct.pack(">I", len(script)) + script)
        taille += 34 + len(corr) + len(script)
    LOTS.mkdir(parents=True, exist_ok=True)
    for f in LOTS.glob("*"):
        f.unlink()
    for n, (ets, cs) in enumerate(lots):
        data = bytearray(struct.pack(">H", len(ets)))
        for s in ets:
            data += images[s]
        data += struct.pack(">I", len(cs)) + b"".join(cs)
        (LOTS / f"LOT{n}.BIN").write_bytes(data)
        (LOTS / f"ETATS{n}.TXT").write_text(" ".join(map(str, ets)))
    (LOTS / "LOTS.TXT").write_text(str(len(lots)))
    print(f"{len(etats)} etats, {len(liste)} cas, {len(lots)} lots -> {LOTS.relative_to(RACINE)}")
    return liste


def lire_sortie(fichier):
    """Enregistrements de IAT.BIN : (code, valeur, affichages, sons, mots longs changes) ; un
    par cas, plus un par pas pour le pas en continu (op 21)."""
    s = fichier.read_bytes() if fichier.exists() else b""
    p, res = 0, []
    while True:
        if p + 8 > len(s):
            break
        code, val, naff = struct.unpack_from(">hiH", s, p)
        p += 8
        affs = list(struct.unpack_from(">%dI" % naff, s, p))
        p += 4 * naff
        nson, ndiff = struct.unpack_from(">HI", s, p)
        p += 6
        diffs = [struct.unpack_from(">HI", s, p + 6 * k) for k in range(ndiff)]
        p += 6 * ndiff
        res.append((code, val, affs, nson, diffs))
    return res


def carte_tailles():
    t = {}
    for a, n, taille in etat68.carte():
        for k in range(n):
            t[(a + taille * k) & 0xFFFF] = taille
    return t


# Mots lus a l'interieur d'un mot long de la carte, traites a part par le 68030 : mot bas du mot
# long +0xC des classes (minuteur des projectiles : lu en +0xE) ; equipe de l'objet -1 (BE92 : mot
# haut de l'energie du vaisseau 9, lu en BE90).
ALIAS = {(etat68.CLASSES + etat68.TCLASSE * k + 0xC, 2) for k in range(etat68.NCLASSES)} | {
    (0xBE92, 2)} | {
    # (0x2c9c0, liste de 10 armes pleine : octet b + 0x37, dans le mot de depart de la premiere
    # arme du vaisseau suivant, ecrit en b + 0x36 par le 68030)
    (0xC472 + 0x33 * i + 0x37, 1) for i in range(9)} | {
    # equipe des objets 10-14 (octets des etapes BEA8-BEB1, lus a part : combat.i, equipe)
    (0xBE94 + 2 * i, 2) for i in range(10, 15)} | {
    # etat des objets 10-60 (dans les places en formation, CA6A) : lu avant le type, sans effet
    # sur le resultat (0x2d349 : objets de type < 11 ; 0x2e7c5 : type < 12)
    (0xCA56 + 2 * i, 2) for i in range(10, 61)} | {
    # pointeur d'images 769 (mot long ecrit par 0x3f068, lu en deux mots par 0x2244c)
    (0x769, 4)} | {
    # pointeur +0x18 des classes (script : un mot ; images des capitaux : mot long, deux mots)
    (etat68.CLASSES + etat68.TCLASSE * k + 0x18, 4) for k in range(etat68.NCLASSES)}


NOMS_CHAMPS = None


def nom_adresse(a):
    """Nom lisible d'une adresse (tableau de l'objet le plus proche en dessous)."""
    global NOMS_CHAMPS
    if NOMS_CHAMPS is None:
        NOMS_CHAMPS = sorted((v, k) for k, v in vars(ia).items()
                             if k.isupper() and isinstance(v, int) and 0x100 <= v < 0x10000)
    best = None
    for v, k in NOMS_CHAMPS:
        if v <= a:
            best = (v, k)
    return f"{a:04x}" + (f" ({best[1]}+{a - best[0]:x})" if best and a - best[0] < 0x300 else "")


def releve_carte(m, tailles, manquants, conflits, op):
    """Mots et mots longs lus ou ecrits par le modele absents de la carte ; octets dans un mot."""
    for a, ts in m.acces.items():
        for t in ts:
            if t in (2, 4) and tailles.get(a) != t and (a, t) not in ALIAS:
                manquants.setdefault((a, t), op)
            if t == 1 and (a, 1) not in ALIAS:
                for b in (a - 1, a - 2, a - 3):
                    if tailles.get(b, 0) > a - b:
                        conflits.setdefault(a, op)


ARRETS = {}                              # pas en continu : branches non modelisees rencontrees


def sauter(sortie, r, n):
    """Saute les enregistrements restants d'une partie (au plus n : jusqu'a celui d'une branche
    non modelisee, qui la termine)."""
    while n > 0 and r < len(sortie):
        r += 1
        n -= 1
        if sortie[r - 1][0]:
            break
    return r


def continu(m, image, sortie, r, npas, stats, exemples, ident, op=CONTINU):
    """Pas en continu : le modele joue npas pas complets a la suite ; chaque pas est compare a
    l'enregistrement du 68030 (etat : celui du pas precedent + ses changements). Une branche non
    modelisee arrete la partie (des deux cotes). Rend l'indice de l'enregistrement suivant."""
    st = stats.setdefault(op, [0, 0, 0, 0])
    script = script_entrees(random.Random(ident[1][1]), npas) if op in SCRIPTEES else None
    st[0] += 1
    final = bytearray(image)
    faux = []
    for k in range(npas + 1):
        if r >= len(sortie):
            faux.append(("sortie incomplete", k))
            break
        code, val, affs, nson, diffs = sortie[r]
        r += 1
        for a, v in diffs:
            struct.pack_into(">I", final, a, v)
        if k == npas:                     # (enregistrement de fin du cas)
            if code or diffs:
                faux.append(("fin", code, len(diffs)))
            break
        m.journal, m.nsons = [], 0
        nm = None
        try:
            if op == ETAPE and k == 0:
                mission.F_etape_trainsim(m)
            elif op == MISSION and k == 0:
                mission.F_mission(m, ident[1][2], ident[1][3])
            elif op in SCRIPTEES:
                m.tour(script[k - (op in (ETAPE, MISSION))])
                if ia.tour_de_boucle(m) != val and not faux:
                    faux.append(("valeur", k, val))
            else:
                ia.F_5515(m)
        except ia.NonModelise as e:
            nm = str(e)
        except Exception as e:
            faux.append(("modele", k, repr(e)))
            r = sauter(sortie, r, npas - k)
            break
        if nm is not None or code:
            if (nm is None) != (code == 0):
                faux.append(("non modelise", k, code, nm))
            st[3] += 1
            ARRETS[f"{nm} (pas {k})"] = ARRETS.get(f"{nm} (pas {k})", 0) + 1
            if not code:
                r = sauter(sortie, r, npas - k)
            break
        st[2] += 1
        att = etat68.convertir(bytes(m.d))
        if bytes(final) != att:
            ecarts = [a for a in range(0x10000) if final[a] != att[a]]
            faux.append(("etat", k, len(ecarts), [(nom_adresse(a), final[a], att[a])
                                                  for a in ecarts[:6]]))
        if affs != m.journal:
            faux.append(("affichages", k, [hex(x) for x in affs], [hex(x) for x in m.journal]))
        if nson != m.nsons:
            faux.append(("sons", k, nson, m.nsons))
        if faux:
            r = sauter(sortie, r, npas - k)
            break
    if faux:
        st[1] += 1
        if len(exemples) < 12:
            exemples.append((OPS[op][0],) + ident + (faux[:3],))
    return r


def comparer():
    etats = charger_etats()
    tailles = carte_tailles()
    manquants, conflits = {}, {}
    stats, exemples = {}, []
    incomplet = False
    for lot in range(int((LOTS / "LOTS.TXT").read_text())):
        data = (LOTS / f"LOT{lot}.BIN").read_bytes()
        ets = [int(x) for x in (LOTS / f"ETATS{lot}.TXT").read_text().split()]
        k = 2 + 0x10000 * len(ets)
        n = struct.unpack_from(">I", data, k)[0]
        k += 4
        sortie = lire_sortie(LOTS / f"SORTIE{lot}.BIN")
        r = 0                            # enregistrement suivant
        for c in range(n):
            if r >= len(sortie):
                print(f"lot {lot} : sortie incomplete (cas {c} sur {n})")
                incomplet = True
                break
            op, sl, *args, npat = struct.unpack_from(">HH6iH", data, k)
            k += 30
            corr = [struct.unpack_from(">HB", data, k + 4 * j) for j in range(npat)]
            k += 4 * npat
            k += 4 + struct.unpack_from(">I", data, k)[0]       # (script des entrees)
            s = ets[sl]
            origine = bytearray(data[2 + 0x10000 * sl:2 + 0x10000 * (sl + 1)])
            for a, v in corr:
                origine[a] = v
            # modele : etat force (les forcages sont rejoues depuis l'image, reconvertie en
            # petit-boutiste)
            m = MemT(etat68.inverser(bytes(origine)) if corr else etats[s], c)
            if op in PARTIES:
                r = continu(m, origine, sortie, r, args[0], stats, exemples, (s, args, corr[:4]), op)
                releve_carte(m, tailles, manquants, conflits, op)
                continue
            code, val, affs, nson, diffs = sortie[r]
            r += 1
            nm = None
            try:
                rv = OPS[op][1](m, args)
            except ia.NonModelise as e:
                nm = str(e)
                rv = None
            releve_carte(m, tailles, manquants, conflits, op)
            st = stats.setdefault(op, [0, 0, 0])
            st[0] += 1
            faux = []
            if nm is not None or code:
                st[2] += 1
                if (nm is None) != (code == 0):
                    faux.append(("non modelise", code, nm))
            else:
                final = bytearray(origine)
                for a, v in diffs:
                    struct.pack_into(">I", final, a, v)
                att = etat68.convertir(bytes(m.d))
                if bytes(final) != att:
                    ecarts = [a for a in range(0x10000) if final[a] != att[a]]
                    faux.append(("etat", len(ecarts), [(nom_adresse(a), final[a], att[a]) for a in ecarts[:6]]))
                if rv is not None and ia.m16(rv) != ia.m16(val):
                    faux.append(("valeur", val, rv))
                if affs != m.journal:
                    faux.append(("affichages", [hex(x) for x in affs], [hex(x) for x in m.journal]))
                if nson != m.nsons:
                    faux.append(("sons", nson, m.nsons))
            if faux:
                st[1] += 1
                if len(exemples) < 12:
                    exemples.append((OPS[op][0], s, args, corr[:4], faux))
    for op, (nb, f, nm, *fin) in sorted(stats.items()):
        if op in PARTIES:
            print(f"  {op:2d} {OPS[op][0]:24s} {nb:6d} parties, {nm} pas compares, {f} ecart(s)"
                  + f" ({fin[0]} arretees par une branche non modelisee"
                  + "".join(f" ; {n} : {x}" for x, n in sorted(ARRETS.items())) + ")")
            continue
        print(f"  {op:2d} {OPS[op][0]:24s} {nb:6d} cas, {f} ecart(s)"
              + (f" ({nm} non modelises)" if nm else ""))
    for x in exemples:
        print("  ex.", x)
    if manquants:
        print(f"  carte : {len(manquants)} champs absents ou de taille differente :")
        for (a, t), op in sorted(manquants.items())[:None if os.environ.get("TOUT") else 40]:
            print(f"    {nom_adresse(a)} taille {t} (carte : {tailles.get(a)}) op {op}")
    if conflits:
        print(f"  carte : {len(conflits)} octets lus dans un mot de la carte :")
        for a, op in sorted(conflits.items())[:20]:
            print(f"    {nom_adresse(a)} op {op}")
    return 1 if exemples or incomplet else 0


if __name__ == "__main__":
    c = sys.argv[1]
    if c == "cas":
        graine = int(sys.argv[2]) if len(sys.argv) > 2 else 1
        ops = set(int(x) for x in sys.argv[3].split(",")) if len(sys.argv) > 3 else set(OPS)
        cas(graine, ops)
    else:
        sys.exit(comparer())
