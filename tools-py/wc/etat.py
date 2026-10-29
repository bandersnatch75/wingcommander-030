#!/usr/bin/env python3
# Etat du vol de l'original, lu dans le segment des donnees (DGROUP, 64 Ko) sauve par le banc
# (banc.py -p etats.npz : une copie a l'entree de chaque pas). Champs connus : docs/analysis.md
# ("Dessin des objets du vol", "Banc de l'original") ; a enrichir au fil de l'analyse.
# Usage : etat.py etats.npz [PAS...]   (defaut : le dernier pas) ; --suivi CHAMP OBJET : valeur
# d'un champ a chaque pas.
import struct
import sys
import numpy as np

NOBJ = 61
# tableaux de mots par objet (bx = 2 i) : DGROUP + adresse + 2 i
MOTS = {
    "type": 0xBD1A,         # [bx-0x42E6] : aiguillage de la mise a jour (12 : vaisseau, ...)
    "tangage": 0xBF42,      # vitesses de rotation, degres par pas (amorties de 1 par pas)
    "lacet": 0xBD9A,
    "roulis": 0xD1AC,
    "etat": 0xCA56,         # [bx-0x35AA] : etat du vol (-1 normal ; 1, 3, 5, 6, 9 : a etudier)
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
# vecteurs de 3 mots longs (24.8) par objet, 12 octets : monde
VECTEURS = {"position": 0xA9C2, "vitesse": 0xCAE2, "axe_droite": 0xAEB6, "axe_haut": 0xB1B6,
            "axe_avant": 0xB4B6}   # axes : longueur 256
CONSIGNE = 0xB9F6           # vitesse de consigne, mot long 24.8 par objet (4 octets)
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
        for nom, a in VECTEURS.items():
            o[nom] = struct.unpack_from("<3i", d, a + 12 * i)
        o["consigne"] = struct.unpack_from("<i", d, CONSIGNE + 4 * i)[0]
        res.append(o)
    return res


def actifs(d):
    """Objets presents (type non nul)."""
    return [o for o in objets(d) if o["type"] != 0]


def afficher(d, pas=None):
    print(f"pas {pas} : Time {mot(d, SIMU_TIME)}")
    v = lambda t: "(" + ", ".join(f"{x / 256:8.1f}" for x in t) + ")"
    for o in actifs(d):
        if o["type"] <= 4:
            continue                    # (etoiles, poussieres : types 2 et 4)
        print(f"  {o['i']:2d} type {o['type']:2d} classe {o['classe']:3d} pos {v(o['position'])} "
              f"vit {v(o['vitesse'])} consigne {o['consigne'] / 256:5.1f}")
        print(f"     avant {o['axe_avant']} haut {o['axe_haut']} rotation ({o['tangage']}, "
              f"{o['lacet']}, {o['roulis']}) ecran ({o['ecran_x']}, {o['ecran_y']}) "
              f"ech {o['echelle']} vue {o['vue']} angle {o['angle']}")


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
