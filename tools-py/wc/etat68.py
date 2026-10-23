#!/usr/bin/env python3
# Etat du vol en ordre 68000 (src/vol.i) : meme disposition que le segment des donnees de
# l'original (DGROUP), mots et mots longs grand-boutistes. Copie brute du segment, puis les mots et
# mots longs de la carte sont retournes ; a completer au fil du portage (un champ absent de la
# carte reste petit-boutiste : faux pour le 68030).
import struct

NOBJ = 62                   # objets 0-60 et la camera (61)

# (adresse, nombre, taille en octets)
TABLES = (
    (0x3C92, 91, 2),          # cosinus
    (0x3D48, 257, 2),         # arc cosinus
    (0x4008, 0x5A, 2),        # cles de l'arbre des hypotenuses (90 noeuds ; 4060 : noeud 0x2C)
    (0x40BC, 0x5A, 2),        # facteurs (416E : le dernier)
)
NVAIS = 10                  # tableaux des vaisseaux seulement (objets 0-9)
OBJETS = tuple((a, NOBJ * 3, 4) for a in (0xA9C2, 0xCAE2, 0xAEB6, 0xB1B6, 0xB4B6)) + tuple(
    (a, NOBJ, 2) for a in (0xBD1A, 0xBFF8, 0xB8E2, 0xBF42, 0xBD9A, 0xD1AC, 0xBB8E, 0xC3B0)) + tuple(
    (a, NVAIS, 2) for a in (0xCA56, 0xC364, 0xC68A, 0xC6BE, 0xC378, 0xC38C, 0xAE60, 0xC94C)) + (
    (0xB9F6, NOBJ, 4), (0xBE6C, NVAIS, 4))
GLOBALES = (
    (0x3BD0, 2, 2),           # hasard (mot haut, mot bas)
    (0x3F4A, 5, 2),           # racine : somme laissee, compteur
    (0x9152, 1, 4),           # poignee du son de la postcombustion
    (0xBB82, 3, 4),           # pas d'acceleration du joueur
)
CLASSES, NCLASSES, TCLASSE = 0x49DC, 0x3D, 0x6F
CLASSE_MOTS = (2, 4, 6, 8, 0xA, 0x10, 0x12, 0x14, 0x16, 0x18, 0x20, 0x22, 0x24, 0x26)
CLASSE_LONGS = (0xC, 0x1C)
CARTE = TABLES + OBJETS + GLOBALES + tuple(
    (CLASSES + TCLASSE * k + c, 1, 2) for k in range(NCLASSES) for c in CLASSE_MOTS) + tuple(
    (CLASSES + TCLASSE * k + c, 1, 4) for k in range(NCLASSES) for c in CLASSE_LONGS)


def convertir(d, carte=CARTE):
    """Image 68000 (64 Ko) depuis un DGROUP petit-boutiste."""
    sortie = bytearray(d[:0x10000])
    for a, n, t in carte:
        f = {2: "H", 4: "I"}[t]
        for k in range(n):
            v = struct.unpack_from("<" + f, d, a + t * k)[0]
            struct.pack_into(">" + f, sortie, a + t * k, v)
    return bytes(sortie)


def tables(d):
    return convertir(d, TABLES)
