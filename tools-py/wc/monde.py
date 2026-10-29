#!/usr/bin/env python3
# Le vol du TrainSim tel que le Falcon le fera (VOL.PRG), en Python : etat de depart construit
# depuis le WC.EXE du joueur (etat_depart.etat_falcon), logique (ia.py, mission.py) et affichage
# (vue.py, cockpit.py, instruments.py, texte.py, pilotes.py) sur une memoire du PC (pc.MemPC) ou
# les frontieres sont faites a la maniere du Falcon :
# - images et polices : poignees (fichier | 0x100, bloc + 1) ; le bloc est lu dans la copie du
#   joueur (mission.bloc) et range hors du premier Mo ;
# - tampon de la vue : segment fixe VIEW_SEG, table des lignes dans le DGROUP (comme 0xdc35) ;
#   ecran VGA en A000 (descripteurs 9EA2, A83C : 320 x 200, table des lignes TABLE_VGA) ;
# - tas : allocations fixes (table des vues du cockpit, tampons de sauvegarde) ;
# - sons, musique, textes des communications : without effet.
# Reference du port 68030 (meme etat, memes entrees -> meme DGROUP, meme ecran en index).
# Usage : monde.py [ADVERSAIRE] [TOURS] [-i DOSSIER] : images PNG de l'ecran (ADVERSAIRE : 0 a 3,
# ou c : premiere mission de la campagne).
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import cockpit  # noqa: E402
import etat_depart  # noqa: E402
import frontieres  # noqa: E402
import ia  # noqa: E402
import instruments  # noqa: E402
import mission  # noqa: E402
import pc  # noqa: E402
import pilotes as P  # noqa: E402
import radio  # noqa: E402
import texte as T  # noqa: E402
import vol  # noqa: E402
import vue  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
DS = 0x1231                  # segment du DGROUP : celui de WC.EXE without relogement (pointeurs lointains du DGROUP)
VIEW_SEG = 0x9000             # tampon de la vue (232 x 81, lignes de PAS_VUE octets)
PAS_VUE = 320                # (comme l'ecran : memes pilotes 68030 pour les deux tampons)
TABLE_VIEW = 0xFE70           # table des lignes de la vue (DGROUP, hors du tas proche : la table
                             # des vues du Hornet occupe E464-F2DC ; jusqu'a 200 lignes : vue 9
                             # de la mort, plein ecran)
TM_SEG = 0x3DD4              # pilote TM.DRV (table de recoloriage des caracteres)
TABLE_VGA = 0x830C           # table des lignes de l'ecran (DGROUP, 200 mots)
HEAP_NEAR = 0xE464          # allocations dans le DGROUP (table des vues, sauvegardes)
HEAP_FAR = 0x8000            # segments des tampons lointains (sauvegardes du cockpit)
HORS = 0x100000              # blocs des poignees, au-dela du premier Mo
TAILLE_BLOCS = 0x800000


class Monde(frontieres.Falcon, pc.MemPC):
    def __init__(self, dgroup, tables):
        pc.MemPC.__init__(self, bytearray(HORS + TAILLE_BLOCS), DS, tables)
        self.fin_blocs = HORS
        self.ram[DS * 16:DS * 16 + 0x10000] = dgroup
        self.blocs = {}                       # poignee -> adresse dans self.ram
        self.etat_rot = 0
        self.dac = palette()
        self.proche = HEAP_NEAR
        self.loin = HEAP_FAR
        self.musiques = []

    # --- poignees ------------------------------------------------------------------------------
    def bloc(self, p):
        p &= 0xFFFF0000 | 0xFFFF
        if p not in self.blocs:
            f, b = ((p >> 16) & 0xFF), (p & 0xFFFF) - 1
            d = mission.bloc(mission.fichier(self, f), b)
            a = self.fin_blocs
            assert a + len(d) + 16 <= len(self.ram), "zone des blocs pleine"
            self.ram[a:a + len(d)] = d
            self.blocs[p] = a
            self.fin_blocs = (a + len(d) + 16 + 15) & ~15
        return self.blocs[p]

    def lin(self, p):
        if 0x100 <= (p >> 16) & 0xFFFF < 0x200:
            return self.bloc(p)
        return super().lin(p)

    def fb(self, p, k=0):
        return self.ram[self.lin(p) + k]

    def fw(self, p, k=0):
        a = self.lin(p) + k
        return self.ram[a] | (self.ram[a + 1] << 8)

    def octets(self, p, n):
        a = self.lin(p)
        return bytes(self.ram[a:a + n])

    def collection(self, p):
        a = self.lin(p)
        n = struct.unpack_from("<I", self.ram, a)[0]
        return bytes(self.ram[a:a + n])

    # --- frontieres ------------------------------------------------------------------------------
    def frontiere(self, off, *args):
        if off == 0x72DB:                     # chargement du bloc (fichier, bloc)
            return frontieres.poignee(args[0], args[1])
        if off == 0x10612:                    # memoire rendue
            return 0
        if off == 0x3118D:
            texts_radio(self)
            return 0
        if off == 0x70C4:                     # pointeur rendu et mis a zero
            self.sl(args[0], 0)
            return 0
        if off == 0x724C:                     # table des vues du cockpit dans le DGROUP
            d = mission.bloc(mission.fichier(self, args[0]), args[1])
            return self.allouer_proche(len(d), d)
        if off == 0x4ADF:
            return self.allouer_proche(args[0])
        if off == 0x1058D:
            n = args[0] & 0xFFFF
            seg = self.loin
            self.loin += (n + 15) >> 4
            return seg << 16
        if off == 0xDC35:                     # tampon de la vue
            desc, coul = args[0], args[1]
            x0, y0, x1, y1 = (self.w(desc + 4 + 2 * k) for k in range(4))
            larg = x1 - x0 + 1
            self.sw(desc, VIEW_SEG)
            self.sw(desc + 2, TABLE_VIEW)
            self.sw(desc + 0xC, 0)
            self.sw(desc + 0xE, VIEW_SEG)
            for y in range(y1 + 1):
                self.sw(TABLE_VIEW + 2 * y, PAS_VUE * y)
                a = VIEW_SEG * 16 + PAS_VUE * y
                self.ram[a:a + larg] = bytes([coul & 0xFF]) * larg
            return 1
        if off == 0xE101:                     # tampon de la vue rendu
            self.sw(args[0], 0)
            return 0
        raise ia.NonModelise("frontiere 0x%x (monde)" % off)

    def allouer_proche(self, n, d=None):
        a = self.proche
        if d is not None:
            self.d[a:a + len(d)] = d
        self.proche = (a + n + 3) & ~1
        assert self.proche < TABLE_VIEW, "tas proche plein"
        return a

    def son(self):
        return 0

    def tour(self, entrees):
        """Entrees d'un tour de boucle (test_ia68.script_entrees : clavier, peek, etats, evenements)."""
        clavier, peek, etats, evs = entrees
        self.file = [("clavier", clavier, None), ("peek", peek[0], peek)] + [
            ("etat", e, None) for e in etats] + [("poll", e[0], e) for e in evs]

    def entree(self, genre):
        if genre in ("d8d", "curseur"):
            return 0, None
        if not getattr(self, "file", None) or self.file[0][0] != genre:
            raise ia.NonModelise("entree %s (script)" % genre)
        _, v, ev = self.file.pop(0)
        return v, ev

    def affichage(self, off, *args):
        if getattr(self, "sauter", False):        # tour without image (VOL.PRG : rattrapage)
            if off == 0x24BBA:                   # instruments : ce qui change l'etat du jeu
                instruments.F_24bba_logique(self, self.si_6e29)
                return 0
            if off == 0x23C9E:                   # verrouillage (minuterie 6638) seulement
                cockpit.F_234a7(self, self.b(0xC284) & 0xFF)
                return 0
            if off in SAUTES:
                return 0
        f = AFFICHAGES.get(off)
        if f is not None:
            return f(self, *args) or 0
        return super().affichage(off, *args)


def _542b(m):
    """0x542b : ecran efface (2E16), decoupe de l'ecran lignes 24 a 151 ; scene (9ED6) : l'ecran a
    partir de la ligne 24, 320 x 128."""
    import briefing
    P.tm_fill(m, 0xA83C, m.b(0x2E16) & 0xFF)
    m.sw(0x9EA8, 0x18)
    m.sw(0x9EAC, 0x97)
    for k, v in enumerate((0xA000, briefing.TABLE_SCENE, 0, 0, 319, 127, 0, 0xA000)):
        m.sw(0x9ED6 + 2 * k, v)


def _5490(m):                                # 0x5490 : scene rendue, decoupe de l'ecran entier
    m.frontiere(0xE101, 0x9ED6)
    m.sw(0x9EA8, 0)
    m.sw(0x9EAC, 0xC7)


def _71f0(m, f, b, p):
    """Bloc b du fichier f lu en DGROUP:p (la table des vues de la capsule : des mots, dans l'ordre
    du 68030 sur le Falcon : m.vues_capsule, pour la comparaison)."""
    d = mission.bloc(mission.fichier(m, f), b)
    m.d[p:p + len(d)] = d
    m.vues_capsule = (p, len(d))
    return 0


def charger_textes(m, p):
    """0x3107a : les 11 textes radio du parleur p (COMMUNIC.DAT : 80 octets par texte, 11 par
    parleur), chacun dans le tas lointain (sa longueur + 1), pointeurs en 8ED6 + 0x2C p + 4 k ;
    un parleur deja charge : textes recopies a la meme place (l'original les rend et les realloue)."""
    d = (mission.GAMEDAT / "COMMUNIC.DAT").read_bytes()
    for k in range(11):
        t = d[p * 0x370 + k * 0x50:][:0x50].split(b"\0")[0] + b"\0"
        a = 0x8ED6 + 0x2C * p + 4 * k
        if m.l(a) == 0:
            seg = m.loin
            m.loin += (len(t) + 15) >> 4
            m.sl(a, seg << 16)
        x = m.lin(m.l(a))
        m.ram[x:x + len(t)] = t


def texts_radio(m):
    """0x3118d (preparation de la mission) : textes radio des pilotes nommes des 32 fiches (classe
    6EA0 - 5 : 0-7, et au-dela de 8 : parleur - 1 et drapeaux du pilote 0x44dc4), puis des parleurs
    13 et 12 (Kilrathi, Confederation). Visages (0x258f4) : non charges (comme l'original without
    memoire paginee : AE0 = 0)."""
    for di in range(32):
        si = s16(m.w(0x6EA0 + 0x2A * di) - 5)
        if 0 <= si < 8:
            charger_textes(m, cockpit.F_258c0(si, 0))
        if si > 8:
            charger_textes(m, cockpit.F_258c0(si, 1))
            ia.F_44d2b(m, si - 9, 0x1A)                 # 0x44dc4
            ia.F_44d44(m, si - 9, 0x20)
    charger_textes(m, cockpit.F_258c0(-1, 1))
    charger_textes(m, cockpit.F_258c0(-1, 0))


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def palette():
    """DAC de depart : GAME.PAL (IFF ILBM : CMAP, 8 bits -> 6 bits du VGA)."""
    d = (mission.GAMEDAT / "GAME.PAL").read_bytes()
    k = d.index(b"CMAP") + 8
    return [v >> 2 for v in d[k:k + 768]]


def init_screen(m):
    """Ecran VGA (pose par le jeu au demarrage) : descripteur 9EA2 (A000, table des lignes, 0, 0,
    319, 199) ; pilote TM.DRV en TM_SEG (sa table de recoloriage des caracteres, [7A4C]) ; contextes
    de texte (0x3fd1b)."""
    import conteneur
    for y in range(200):
        m.sw(TABLE_VGA + 2 * y, 320 * y)
    for k, v in enumerate((0xA000, TABLE_VGA, 0, 0, 319, 199, 0, 0)):
        m.sw(0x9EA2 + 2 * k, v)
    tm = conteneur.blocs((mission.GAMEDAT / "TM.DRV").read_bytes())[0][3]
    m.ram[TM_SEG * 16:TM_SEG * 16 + len(tm)] = tm
    m.sw(0x7A4C, TM_SEG)
    cockpit.F_3fd1b(m)
    cockpit.F_e3cb(m, frontieres.poignee(14, 0))         # (fichier 14 : ARROW.VGA)


def _d820(m, *a):
    T.F_d820(m, 0x9EE6)


def _6bae(m, *a):
    cockpit.F_6bae(m, 10, 10)


def _pause(m, *a):                           # 0x109b2 de la pause (0x6c3e) : position et texte
    buf = T.sprintf(m, None, cockpit.chaine_ds(m, 0x2E8), m.w(0x9D9C), m.w(0x9D9E))
    T.F_d83e(m, int((m.w(0xA81C) + m.w(0xA818)) / 2) - 5, m.w(0xA816))
    if m.w(0x660B) != -1:
        T.F_109b2(m, cockpit.chaine_ds(m, 0x2ED), m.w(0x307B) + 1, buf)
    else:
        T.F_109b2(m, cockpit.chaine_ds(m, 0x314), m.w(0x3079) + 1, buf)


def _83f6(m, *a):
    for x in (0x9152, 0x9154, 0x8D98, 0x8D9A):
        m.sw(x, 0)


def _get_ready(m, e):                        # (0x3b4ee : echelle 0xc800 / size)
    cockpit.F_3e516(m, 0x2514, m.w(0x3BE4), m.w(0x3BE6), e)


# Tour without image (rattrapage de VOL.PRG quand le dessin ne tient pas dans le temps d'un tour) :
# affichages qui ne font que dessiner, sautes ; 0x24bba et 0x23c9e reduits a ce qu'ils changent
# de l'etat du jeu (Monde.affichage). Verifie : 1 000 tours, 4 adversaires, une image sur 2, 3 ou
# 4 : etat du jeu identique a celui des tours tous dessines.
SAUTES = {0x8818, 0x8939, 0x6BAE, 0x23DCC, 0x53BB, 0x23DE7, 0x7A76, 0x8897}

AFFICHAGES = {
    0x3F068: lambda m, c: cockpit.F_3f068(m, c),
    0x3EA73: lambda m, v: instruments.F_3ea73(m, v),
    0x5415: lambda m: P.tm_fill(m, 0xA812, m.b(0x2E25) & 0xFF),
    0x7A5E: lambda m: P.tm_fill(m, 0xA812, m.b(0x2E25) & 0xFF),
    0x8818: lambda m: vue.F_8818(m),
    0x8939: lambda m: vue.F_8939_pc(m),
    0x8897: lambda m: vue.F_8897_pc(m),
    0x23C9E: cockpit.F_23c9e,
    0x221E2: cockpit.F_221e2,
    0xD820: _d820,
    0x6BAE: _6bae,
    0x2746: lambda m: 0,
    0xD83E: lambda m: 0,
    0x109B2: _pause,
    0x23DCC: cockpit.F_23dcc,
    0x53BB: cockpit.F_53bb,
    0x23DE7: cockpit.F_23de7,
    0x7A76: cockpit.bande_trainsim,
    0x24BBA: lambda m: instruments.F_24bba(m, m.si_6e29),
    0x3E516: _get_ready,
    0x83F6: _83f6,
    0x10612: lambda m, *a: 0,
    0x2F8EA: lambda m: 0,                     # flammes des reacteurs : R4
    0x2FAB7: lambda m: 0,
    0x221A9: lambda m, *a: (m.sw(0xCA46, 0), m.sw(0xCA48, 0)),   # (0x221a9 (0) puis (1))
    0x3C000: lambda m, n: cockpit.F_3c000(m, n),                 # (campagne : tube de lancement)
    0x5363: lambda m: m.frontiere(0xE101, 0xA812),               # (tampon de la vue rendu)
    0x5386: lambda m: instruments.F_5386(m),
    # ejection : table des vues de la capsule (COCKPIT.VGA, bloc 8) dans le tas proche
    0x76E1: lambda m, *a: 0,
    0x113E1: lambda m, b, f: len(mission.bloc(mission.fichier(m, f), b)),
    0x4ADF: lambda m, n: m.frontiere(0x4ADF, n),
    0x71F0: lambda m, f, b, p: _71f0(m, f, b, p),
    0x3E665: cockpit.F_3e665,                 # (pilote perdu : texte centre)
    # scenes du hangar (debriefing) : tampon de la scene = l'ecran a partir de la ligne 24 (comme le
    # briefing ; l'original : 9ED6 hors ecran, recopie par 0x54f8)
    0x542B: lambda m: _542b(m),
    0x54F8: lambda m: 0,
    0x5490: lambda m: _5490(m),
    0x7ADB: lambda m, *a: 0,                  # (attente : VOL.PRG)
    0x7F4F: lambda m: 0,
    0xEA79: lambda m, *a: 0,
    # radio (radio.py): screen 1 in mode 4 (the other modes : no effect here, as before)
    0x24C6D: lambda m, *a: radio.F_24c6d(m, *a) if a == (1, 4) else 0,
    0x21AA4: lambda m, si: cockpit.F_21aa4(m, si),
    0x21BAC: lambda m, *a: cockpit.F_21bac(m, *a),
}


def ecran(m):
    """Ecran VGA (index) et image PNG (palette du DAC)."""
    from PIL import Image
    im = Image.frombytes("P", (320, 200), bytes(m.ram[0xA0000:0xA0000 + 64000]))
    im.putpalette(bytes(min(255, v * 4 + v // 16) for v in m.dac))
    return im


CAMPAGNE = (1, 0)                        # mission de la campagne jouee (serie, numero : Enyo 1)


def adversaire(x):
    """Argument : 0 a 3 (adversaire du TrainSim), ou c (mission de la campagne) -> None."""
    return None if x in ("c", "campagne") else int(x)


def depart(m, adv):
    """Etape du TrainSim (adversaire 0 a 3) ou mission de la campagne (None), jusqu'au premier tour."""
    if adv is None:
        mission.F_mission(m, *CAMPAGNE)
    else:
        mission.F_stage_trainsim(m)


def main():
    a = sys.argv[1:]
    dossier = None
    if "-i" in a:
        k = a.index("-i")
        dossier = Path(a[k + 1])
        dossier.mkdir(parents=True, exist_ok=True)
        del a[k:k + 2]
    adv = adversaire(a[0]) if a else 0
    tours = int(a[1]) if len(a) > 1 else 100
    exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
    m = Monde(etat_depart.etat_falcon(exe, adv), vol.Tables.depuis_exe(exe))
    init_screen(m)
    m.si_6e29 = m.w(0x8501) & 0xFFFF
    depart(m, adv)
    import random
    import test_ia68
    script = test_ia68.script_entrees(random.Random(1), tours)
    for t in range(tours):
        m.tour(script[t])
        r = ia.loop_turn(m)
        if dossier and t % 10 == 0:
            ecran(m).resize((640, 400)).save(dossier / f"tour_{t:04d}.png")
        if r:
            print("fin du vol, AE =", r)
            break
    print(f"{t + 1} tours")


if __name__ == "__main__":
    main()
