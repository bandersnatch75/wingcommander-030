#!/usr/bin/env python3
# Etat du vol en ordre 68000 (src/vol.i) : meme disposition que le segment des donnees de
# l'original (DGROUP), mots et mots longs grand-boutistes. La carte des champs dit la taille de
# chaque zone (octets, mots, mots longs) ; a completer au fil du portage.
import struct

# (adresse, nombre, taille en octets) ; le reste est copie octet par octet
TABLES = (
    (0x3C92, 91, 2),          # cosinus
    (0x3D48, 257, 2),         # arc cosinus
    (0x4008, 0x5A, 2),        # cles de l'arbre des hypotenuses (90 noeuds ; 4060 : noeud 0x2C)
    (0x40BC, 0x5A, 2),        # facteurs (416E : le dernier)
)
OCTETS = ((0x3F54, 0xB4),)    # liens de l'arbre (fils gauche, droit)


def convertir(d, carte, octets=()):
    """Image 68000 (64 Ko) des zones de la carte, depuis un DGROUP petit-boutiste."""
    sortie = bytearray(0x10000)
    for a, n in octets:
        sortie[a:a + n] = d[a:a + n]
    for a, n, t in carte:
        f = {1: "B", 2: "H", 4: "I"}[t]
        for k in range(n):
            v = struct.unpack_from("<" + f, d, a + t * k)[0]
            struct.pack_into(">" + f, sortie, a + t * k, v)
    return bytes(sortie)


def tables(d):
    return convertir(d, TABLES, OCTETS)
