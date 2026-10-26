#!/usr/bin/env python3
# Briefing minimal d'une mission de la campagne : les repliques de BRIEFING.000 en sous-titres, sans
# les scenes (salle, plan, visages animes). Sous-titre comme l'original (verifie au pixel pres sur
# les 24 repliques de la mission 1 : verif_briefing.py) : police 0 de FONTS.FNT, paragraphe centre
# en y = 160 sur toute la largeur, couleur du parleur (table 2E34), codes remplaces (0x355e4).
# BRIEFING.000 : bloc 4 x serie + numero ; en tete, 10 decalages (mots longs) : repliques et textes
# du briefing, du debriefing, puis des conversations du bar. Replique (13 octets) : scene (0 titre,
# 1-5 salle, plan..., 20 commandant, 21 ailier, 29 joueur ; 254 : fin), parleur (couleur), ?, duree,
# decalages du nom, du texte, de la phonetique (mouvement des levres), de l'animation.
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import mission  # noqa: E402
import pilotes as P  # noqa: E402
import texte as T  # noqa: E402

FICHIER = "BRIEFING.000"
COULEURS = 0x2E34                # couleur du parleur (mots)
CHIFFRES = 0x9772                # texte apres les codes
LOCAUX = 0xFC00                  # contexte (0x11) et descripteur (0x10) du sous-titre (cockpit.LOCAUX)
Y_SOUS_TITRE = 160
FIN = 254


def repliques(serie, numero):
    """Repliques du briefing de la mission : (scene, parleur, c, duree, texte, phonetique)."""
    b = mission.bloc(FICHIER, 4 * serie + numero)
    offs = struct.unpack_from("<10I", b, 0)
    rec, txt = b[offs[0]:offs[1]], b[offs[1]:offs[2]]

    def s(o):
        return txt[o:txt.index(b"\0", o)]
    out = []
    for k in range(0, len(rec) - 12, 13):
        a, p, c, d, o1, o2, o3, o4 = struct.unpack_from("<BBBH4H", rec, k)
        out.append((a, p, c, d, s(o2), s(o3)))
        if a == FIN:
            break
    return out


def duree(r):
    """Duree d'une replique en ticks de 60 Hz (approchee : l'original attend la fin de l'animation
    du visage et le chargement des scenes ; mesure : environ la duree du fichier, ou 2 ticks par
    lettre de la phonetique)."""
    return max(r[3], 2 * len(r[5]))


def _strcat(m, t):
    n = len(T.chaine_proche(m, CHIFFRES))
    m.d[CHIFFRES + n:CHIFFRES + n + len(t) + 1] = t + b"\0"


def _dec(v, larg=0):
    return b"%0*d" % (larg, v) if larg else b"%d" % v


def F_355e4(m, src):
    """Texte src (octets) avec ses codes remplaces dans CHIFFRES : $C indicatif du joueur ([C240] +
    0xE), $N / $P son nom, $R son grade (17BE ; '.' double evite), $S nom de la serie (9574), $T heure
    ([9556] : octets heure, minutes : %02d:%02d), $D date ([9558] : jour, annee : %03d.%03d de l'annee
    puis du jour), $E (12E8, 12E6), $K / $L (9E12, 9E16 : %d) ; A, W : hors modele ; autre : rien."""
    m.d[CHIFFRES] = 0
    p = m.w(0xC240) & 0xFFFF
    i = 0
    while True:
        q = src.find(b"$", i)
        if q < 0:
            break
        _strcat(m, src[i:q])
        c = src[q + 1] if q + 1 < len(src) else 0
        i = q + 2
        if c == 0x43:
            _strcat(m, T.chaine_proche(m, p + 0xE))
        elif c in (0x4E, 0x50):
            _strcat(m, T.chaine_proche(m, p))
        elif c == 0x52:
            _strcat(m, T.chaine_proche(m, m.w(0x17BE + 2 * m.w(p + 0x1E))))
            n = len(T.chaine_proche(m, CHIFFRES))
            if m.d[CHIFFRES + n - 1] == 0x2E and i < len(src) and src[i] == 0x2E:
                m.d[CHIFFRES + n - 1] = 0
        elif c == 0x53:
            _strcat(m, T.chaine_proche(m, 0x9574))
        elif c == 0x54:
            a = m.w(0x9556) & 0xFFFF
            _strcat(m, _dec(m.b(a), 2) + b":" + _dec(m.b(a + 1), 2))
        elif c == 0x44:
            a = m.w(0x9558) & 0xFFFF
            _strcat(m, _dec(m.w(a + 2), 3) + b"." + _dec(m.w(a), 3))
        elif c == 0x45:
            _strcat(m, _dec(m.w(0x12E8), 3) + b"." + _dec(m.w(0x12E6), 3))
        elif c == 0x4B:
            _strcat(m, _dec(m.w(0x9E12)))
        elif c == 0x4C:
            _strcat(m, _dec(m.w(0x9E16)))
        elif c in (0x41, 0x57):
            raise ia.NonModelise("code $%c du briefing (0x355e4)" % c)
    _strcat(m, src[i:])
    return CHIFFRES


def debut(m):
    """Ecran efface (noir) avant la premiere replique."""
    P.tm_remplir(m, 0x9EA2, 0)


def sous_titre(m, r):
    """Replique r : zone du sous-titre (y 160 a 199) effacee, texte centre (police 0, couleur du
    parleur [2E34 + 2 p]). Contexte et descripteur dans LOCAUX (copies de 9EE6 et de l'ecran 9EA2) ;
    police 0 chargee une fois, gardee en 9EB4 (comme 0x74e5)."""
    c, desc = LOCAUX, LOCAUX + 0x12
    m.d[desc:desc + 0x10] = bytes(m.d[0x9EA2:0x9EB2])
    for k, v in enumerate((0, Y_SOUS_TITRE, 319, 199)):
        m.sw(desc + 4 + 2 * k, v)
    P.tm_remplir(m, desc, 0)
    m.d[c:c + 0x11] = bytes(m.d[0x9EE6:0x9EE6 + 0x11])
    m.sw(c, desc)
    if m.l(0x9EB4) == 0:
        m.sl(0x9EB4, m.frontiere(0x72DB, 0, 0, 0))
    m.sl(c + 6, m.l(0x9EB4))
    m.sb(c + 0xA, m.w(COULEURS + 2 * r[1]))
    F_355e4(m, r[4])
    T.F_7597(m, c, 0, Y_SOUS_TITRE, CHIFFRES, 2)
