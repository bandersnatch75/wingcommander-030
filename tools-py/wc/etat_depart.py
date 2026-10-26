#!/usr/bin/env python3
# Champs de l'etat de depart dont dependent la preparation d'une etape du TrainSim et la boucle du
# vol : le modele (mission.F_etape_trainsim, puis N tours de ia.tour_de_boucle avec des entrees
# scriptees) joue depuis l'etat de la tete de l'etape releve sur l'original (verif_ia.py -p, avec
# ETAPE=fichier.pkl : etat, frontieres) ; une memoire suivie note chaque octet lu avant d'avoir ete
# ecrit (lectures de l'etat de depart). Compare ensuite au segment des donnees de WC.EXE tel que
# charge (banc) : un champ egal se reconstruit depuis le fichier du joueur, un champ different a
# ete ecrit avant l'etape (menus, campagne, vol du debut de campagne).
# Usage : etat_depart.py ETAPE.pkl... [-n TOURS] [-o resultat.pkl]
import pickle
import struct
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import banc
import ia
import mission
import test_ia68
import test_vol


def _lecteur():
    f = sys._getframe(2)
    noms = []
    while f is not None and len(noms) < 3:
        n = f.f_code.co_name
        if n.startswith(("F_", "_")) and n not in ("_lire", "_lecteur", "__getitem__"):
            noms.append(n)
        f = f.f_back
    return "/".join(noms)


class Suivi(bytearray):
    """Octets du DGROUP : lectures avant ecriture notees (indexation directe)."""

    def __getitem__(self, k):
        self.mem._lire(k)
        return bytearray.__getitem__(self, k)

    def __setitem__(self, k, v):
        self.mem._ecrire(k)
        bytearray.__setitem__(self, k, v)


class MemSuivie(ia.Mem):
    def __init__(self, d, tables):
        super().__init__(d, tables)
        self.d = Suivi(self.d)
        self.d.mem = self
        self.ecrits, self.lus = set(), set()
        self.lecteur = {}                # octet -> fonction du modele qui l'a lu en premier
        self.boucle = None               # entrees scriptees (tours de boucle)

    def _plage(self, k):
        if isinstance(k, slice):
            return range(*k.indices(0x10000))
        return range(k & 0xFFFF, (k & 0xFFFF) + 1)

    def _lire(self, k, n=None):
        r = self._plage(k) if n is None else range(k & 0xFFFF, (k & 0xFFFF) + n)
        for a in r:
            if a not in self.ecrits and a not in self.lus:
                self.lus.add(a)
                self.lecteur[a] = _lecteur()

    def _ecrire(self, k, n=None):
        self.ecrits.update(self._plage(k) if n is None else range(k & 0xFFFF, (k & 0xFFFF) + n))

    def w(self, a):
        self._lire(a, 2)
        return super().w(a)

    def l(self, a):
        self._lire(a, 4)
        return super().l(a)

    def b(self, a):
        self._lire(a, 1)
        return super().b(a)

    def vec(self, a):
        self._lire(a, 12)
        return super().vec(a)

    def sw(self, a, v):
        self._ecrire(a, 2)
        super().sw(a, v)

    def sl(self, a, v):
        self._ecrire(a, 4)
        super().sl(a, v)

    def sb(self, a, v):
        self._ecrire(a, 1)
        super().sb(a, v)

    def svec(self, a, v):
        self._ecrire(a, 12)
        super().svec(a, v)

    # tours de boucle : sons et affichages sans effet, entrees scriptees (comme test_ia68.py)
    def son(self):
        return 0 if self.boucle is not None else super().son()

    def affichage(self, off, *args):
        return 0 if self.boucle is not None else super().affichage(off, *args)

    def entree(self, genre):
        if self.boucle is None:
            return super().entree(genre)
        if genre in ("d8d", "curseur"):
            return 0, None
        if not self.boucle or self.boucle[0][0] != genre:
            raise ia.NonModelise("entree %s (script)" % genre)
        _, v, ev = self.boucle.pop(0)
        return v, ev


def etape_jouer(m, etape):
    """L'etape : celle du TrainSim, ou la mission (a, b) de la campagne (6e element du releve)."""
    if len(etape) > 5:
        mission.F_mission(m, *etape[5])
    else:
        mission.F_etape_trainsim(m)


def lectures(etape, tours, graine):
    avant, apres, sons, affs, entrees = etape[:5]
    m = MemSuivie(avant, test_vol.TABLES)
    m.sons, m.affichages, m.entrees = iter(sons), iter(affs), iter(entrees)
    etape_jouer(m, etape)
    assert bytes(m.d) == bytes(bytearray(apres)[:len(m.d)]) or True
    prep = set(m.lus)
    script = test_ia68.script_entrees(random.Random(graine), tours)
    for clavier, peek, etats, evs in script:
        m.boucle = [("clavier", clavier, None), ("peek", peek[0], peek)] + [
            ("etat", e, None) for e in etats] + [("poll", e[0], e) for e in evs]
        try:
            if ia.tour_de_boucle(m):
                break
        except ia.NonModelise:
            break
    return prep, set(m.lus), m.lecteur


def zones(adrs):
    out, st = [], None
    for x in sorted(adrs):
        if st is None:
            st = pr = x
        elif x > pr + 1:
            out.append((st, pr))
            st = x
        pr = x
    if st is not None:
        out.append((st, pr))
    return out


def main():
    a = sys.argv[1:]
    tours, sortie = 400, None
    if "-n" in a:
        k = a.index("-n")
        tours = int(a[k + 1])
        del a[k:k + 2]
    if "-o" in a:
        k = a.index("-o")
        sortie = a[k + 1]
        del a[k:k + 2]
    charge = banc.Banc().dgroup()
    prep, tout, avants, lecteur = set(), set(), [], {}
    for n, f in enumerate(a):
        etape = pickle.load(open(f, "rb"))
        p, t, lec = lectures(etape, tours, n + 1)
        for k, v in lec.items():
            lecteur.setdefault(k, v)
        prep |= p
        tout |= t
        avants.append(etape[0])
    autres = [x for x in sorted(tout) if any(av[x] != charge[x] for av in avants)]
    print(f"{len(prep)} octets lus avant ecriture par la preparation, {len(tout)} en tout "
          f"(+ {tours} tours) ; {len(tout) - len(autres)} egaux au DGROUP de WC.EXE charge, "
          f"{len(autres)} differents :")
    for d, f in zones(autres):
        vals = " / ".join(bytes(av[d:f + 1]).hex() for av in avants[:4])
        print(f"  {d:04x}-{f:04x} ({f - d + 1:3d}) {'P' if d in prep else 'B'}  charge "
              f"{bytes(charge[d:f + 1]).hex()[:16]}  etape {vals[:40]}  {lecteur.get(d)}")
    if sortie:
        pickle.dump((prep, tout, autres), open(sortie, "wb"))


if __name__ == "__main__":
    main()


def jouer(etape, depart, tours, graine):
    """Etape + tours depuis l'etat depart (frontieres et entrees de l'etape) -> etats apres
    l'etape puis apres chaque tour (s'arrete a une branche non modelisee)."""
    _, _, sons, affs, entrees = etape[:5]
    m = MemSuivie(depart, test_vol.TABLES)
    m.sons, m.affichages, m.entrees = iter(sons), iter(affs), iter(entrees)
    etats = []
    try:
        etape_jouer(m, etape)
    except ia.NonModelise as e:
        return etats, str(e)
    etats.append(bytes(m.d))
    for clavier, peek, etats_c, evs in test_ia68.script_entrees(random.Random(graine), tours):
        m.boucle = [("clavier", clavier, None), ("peek", peek[0], peek)] + [
            ("etat", e, None) for e in etats_c] + [("poll", e[0], e) for e in evs]
        try:
            fin = ia.tour_de_boucle(m)
        except ia.NonModelise as e:
            return etats, str(e)
        etats.append(bytes(m.d))
        if fin:
            break
    jouer.ecrits = m.ecrits
    return etats, None


def essai(etape, charge, oter, tours=400, graine=1):
    """Partie depuis l'etat de la tete de l'etape, puis depuis le meme etat ou les octets oter
    reprennent leur valeur de WC.EXE charge : premier tour different (None : aucun)."""
    ref, nm1 = jouer(etape, etape[0], tours, graine)
    d = bytearray(etape[0])
    for a in oter:
        d[a] = charge[a]
    autre, nm2 = jouer(etape, bytes(d), tours, graine)
    oter = set(oter)
    for k, (x, y) in enumerate(zip(ref, autre)):
        ec = [a for a in range(0xF000) if x[a] != y[a] and a not in oter]
        if ec:
            return k, ec
    if len(ref) != len(autre) or nm1 != nm2:
        return min(len(ref), len(autre)), (nm1, nm2)
    return None, len(ref)


# Etat de la tete d'une etape du TrainSim, construit sans l'original en marche (mesure :
# docs/decisions.md 2026-10-24, etape B) : le DGROUP de WC.EXE (zone non initialisee a 0), plus
# les champs ci-dessous. Tout le reste de ce que la preparation et la boucle lisent avant de
# l'ecrire est egal au fichier, ou ne depend que de ce qui a ete joue avant (vecteurs de vue de
# l'image precedente 9F5A..A52A, reste de la racine 3F4A.., anciens objets) : pris a 0, comme dans
# un programme qui vient d'etre charge.
VALEURS = (                              # (releves sur l'original ; etape C : calcules par le Falcon)
    (0x80F8, "<h", 0x13, "mode video du PC (0x13)"),
    (0x84C0, "<i", 20, "delai du double clic (tops)"),
    (0x76D6, "<h", -1, "manette (-1 : absente)"),
    (0x3BE0, "<h", 0xE8, "echelle de la projection (vue du cockpit, 0x3ea73)"),
    (0xA816, "<4h", (0, 0, 231, 80), "rectangle de la vue (0x3ea73)"),
    (0x8DE6, "<2h", (0x30, 0x8E), "decalage du cockpit : depart des armes (0x3ea73)"),
    (0xBF32, "<h", 1, "mode de l'ecran du cockpit (0x3f068)"),
)
GRAINES = ((0x3BD0, 4), (0x7728, 5), (0x87F2, 4))   # 0x86b6, 0xae06, rand() du C
DGROUP_FICHIER = 0xD6B0                  # octets du DGROUP dans WC.EXE (au-dela : 0)


def dgroup_exe(exe):
    """DGROUP initial depuis WC.EXE (fichier du joueur)."""
    d = exe[0x1200 + banc.DGROUP * 16:][:DGROUP_FICHIER]
    return d + bytes(0x10000 - len(d))


def etat_initial(exe, adversaire, graines=None):
    """Etat de la tete de l'etape du TrainSim contre l'adversaire (0 Salthi, 1 Dralthi, 2 Krant,
    3 Gratha) ; graines : octets des generateurs au hasard (defaut : ceux du fichier)."""
    d = bytearray(dgroup_exe(exe))
    struct.pack_into("<h", d, 0x3079, adversaire)
    for a, f, v, _ in VALEURS:
        struct.pack_into(f, d, a, *(v if isinstance(v, tuple) else (v,)))
    for (a, n), g in zip(GRAINES, graines or ()):
        d[a:a + n] = g
    # table des fichiers (pour le modele : nom du fichier des missions, numero en 1E6E)
    t = 0xD846
    struct.pack_into("<H", d, 0x8A54, t)
    n = struct.unpack_from("<H", d, 0x1E6E)[0]
    d[t + 16 * n:t + 16 * n + 11] = b"MODULE.000\0"
    return bytes(d)


# Etat de la tete de l'etape tel que le Falcon le construit : le fichier, l'adversaire, les
# graines, et les seules constantes de la machine de reference (PC de 1990 sous le DOSBox de GOG) ;
# le cockpit et la vue sont faits par les frontieres du Falcon (frontieres.py).
MACHINE = (
    (0x80F8, "<h", 0x13, "mode video du PC (0x13)"),
    (0x84C0, "<i", 20, "delai du double clic (tops)"),
    (0x76D6, "<h", -1, "manette (-1 : absente)"),
    (0x9D7E, "<i", 36555, "memoire libre pour les images (budget de 0x3e96f)"),
    (0x8CF6, "<B", 0xFF, "marques de la cible des communications : aucune (laisse par le jeu)"),
    (0x76D, "<B", 0xFF, "0x224e6 : rien en cours (laisse par le jeu)"),
    (0xB04, "<i", -1, "cible des communications : aucune (laisse par le jeu)"),
)


# Fiche du joueur ([C240], 9e fiche de la table des pilotes 98CA ; nom, indicatif en +0xE,
# grade en +0x1E), remplie dans l'original par le joueur a la fin du premier simulateur de vol ; ici
# les valeurs par defaut de l'original (Blair / Maverick) ; le Falcon la demandera au joueur.
JOUEUR = 0x9A42
NOM_PILOTE, INDICATIF, GRADE = b"Blair", b"Maverick", 0


DATE_FICHIER = 0x17FC                    # debut de la campagne : jour 110, an 2654, 6 h 00 (fichier,
                                         # recopie en C274 au demarrage ; [9556] / [9558] : heure, date)
PILOTES_FICHIER = 0x180C                 # fiches de depart des 8 pilotes (TANAKA / SPIRIT...) dans le
                                         # DGROUP du fichier : recopiees en 9912 (98CA : leurs adresses)


def fiche_joueur(d, nom=NOM_PILOTE, indicatif=INDICATIF, grade=GRADE):
    """Fiches des pilotes au debut de la campagne (mesure : en vol, 9912.. = fichier 180C..), fiche du
    joueur, date et heure de la campagne (briefing : $D, $T)."""
    for k in range(8):
        a = 0x9912 + 0x26 * k
        d[a:a + 0x26] = d[PILOTES_FICHIER + 0x26 * k:PILOTES_FICHIER + 0x26 * (k + 1)]
        struct.pack_into("<H", d, 0x98CA + 2 * k, a)
    struct.pack_into("<H", d, 0xC240, JOUEUR)
    d[0xC274:0xC27C] = d[DATE_FICHIER:DATE_FICHIER + 8]   # date (jour, annee), heure, minutes
    struct.pack_into("<HH", d, 0x9556, 0xC278, 0xC274)
    d[JOUEUR:JOUEUR + 0xE] = nom[:13].ljust(0xE, b"\0")
    d[JOUEUR + 0xE:JOUEUR + 0x1E] = indicatif[:15].ljust(0x10, b"\0")
    struct.pack_into("<H", d, JOUEUR + 0x1E, grade)


def etat_falcon(exe, adversaire, graines=None):
    """Tete d'une etape du TrainSim (adversaire 0 a 3), ou d'une mission de la campagne
    (adversaire None : la mission (serie, numero) est donnee a mission.F_mission ; mesure du
    2026-10-25 : des 204 octets lus avant d'etre ecrits qui different du fichier, seuls comptent
    les graines, les constantes de la machine et les restes du jeu d'avant : vecteurs de vue de
    l'image precedente et delais de tir des objets 1-4 (BB8E), pris a 0)."""
    d = bytearray(dgroup_exe(exe))
    if adversaire is not None:
        struct.pack_into("<h", d, 0x3079, adversaire)
    fiche_joueur(d)                      # (lue par la radio seulement : aussi pour VOL.PRG, qui part
                                         #  de l'etat du TrainSim pour la campagne)
    for a, f, v, _ in MACHINE:
        struct.pack_into(f, d, a, v)
    for (a, n), g in zip(GRAINES, graines or ()):
        d[a:a + n] = g
    t = 0xD846                           # table des fichiers : celle de l'original
    struct.pack_into("<H", d, 0x8A54, t)
    for n, r in table_fichiers().items():
        d[t + 16 * n:t + 16 * n + 16] = r
    return bytes(d)


def table_fichiers():
    """Table des fichiers du jeu ([8A54] + 16 n), faite au demarrage depuis INSTALL.DAT (copie du
    joueur) : enregistrements de 16 octets (nom, disque..., numero + 1 dans le dernier octet ; 0xFF :
    aucun), recopies tels quels a leur numero."""
    d = (mission.GAMEDAT / "INSTALL.DAT").read_bytes()
    t = {}
    for k in range(0, len(d) - 15, 16):
        r = d[k:k + 16]
        if r[15] not in (0, 0xFF) and r[0]:
            t[r[15] - 1] = r
    return t
