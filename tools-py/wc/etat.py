#!/usr/bin/env python3
# Etat du vol de l'original, lu dans le segment des donnees (DGROUP, 64 Ko) sauve par le banc
# (banc.py -p etats.npz : une copie a l'entree de chaque pas). Champs connus : docs/analyse.md
# ("Dessin des objets du vol", "Banc de l'original") ; a enrichir au fil de l'analyse.
# Usage : etat.py etats.npz [PAS...]   (defaut : le dernier pas) ; --suivi CHAMP OBJET : valeur
# d'un champ a chaque pas.
import struct
import sys
import numpy as np

NOBJ = 61
# tableaux de mots par objet (bx = 2 i) : DGROUP + adresse + 2 i
MOTS = {
    "ecran_x": 0xACC4,      # [bx-0x533C] (+ demi-largeur de la vue ; 0x8001 : non dessine)
    "ecran_y": 0xAD44,      # [bx-0x52BC]
    "profondeur": 0xB862,   # [bx-0x479E]
    "echelle": 0xB8F6,      # [bx-0x470A] (8.8)
    "drapeaux": 0xB7CA,     # [bx-0x4836]
    "vue": 0xBB02,          # [bx-0x44FE]
    "angle": 0xBEB2,        # [bx-0x414E] (roulis, degres)
    "classe": 0xBFF8,       # [bx-0x4008]
    "rayon": 0xC3B0,        # [bx-0x3C50]
    "taille": 0xC6D2,       # [bx-0x392E]
}
CAMERA = 0xCE9A             # 3 mots longs par objet (vx, vy, vz) dans le repere de la camera
SIMU_TIME = 0x9D96          # compteur Time du TrainSim (perd 1 par pas)


def mot(d, a):
    return struct.unpack_from("<h", d, a)[0]


def objets(d):
    """Liste de dicts (un par objet) des champs connus."""
    res = []
    for i in range(NOBJ):
        o = {"i": i}
        for nom, a in MOTS.items():
            o[nom] = mot(d, a + 2 * i)
        o["camera"] = struct.unpack_from("<3i", d, CAMERA + 12 * i)
        res.append(o)
    return res


def actifs(d):
    """Objets dessines a ce pas (ecran_x different de 0x8001 et classe non nulle)."""
    return [o for o in objets(d) if o["ecran_x"] != -0x7FFF and o["classe"] != 0]


def afficher(d, pas=None):
    print(f"pas {pas} : Time {mot(d, SIMU_TIME)}")
    for o in actifs(d):
        cam = ", ".join(f"{v / 256:9.1f}" for v in o["camera"])
        print(f"  {o['i']:2d} classe {o['classe']:3d} ecran ({o['ecran_x']:5d}, {o['ecran_y']:5d}) "
              f"prof {o['profondeur']:5d} ech {o['echelle']:5d} vue {o['vue']:3d} "
              f"angle {o['angle']:4d} cam ({cam})")


def main():
    z = np.load(sys.argv[1])
    d, pas = z["dgroup"], z["pas"]
    args = sys.argv[2:]
    if args and args[0] == "--suivi":
        champ, i = args[1], int(args[2])
        a = MOTS[champ] + 2 * i
        print(" ".join(str(mot(bytes(x), a)) for x in d))
        return
    for p in [int(a) for a in args] or [int(pas[-1])]:
        k = int(np.nonzero(pas == p)[0][0])
        afficher(bytes(d[k]), p)


if __name__ == "__main__":
    main()
