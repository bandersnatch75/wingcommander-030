#!/usr/bin/env python3
# Etat du flight de l'original, lu inside le segment des payload (DGROUP, 64 Ko) saved par le bench
# (bench.py -p states.npz : une copy a l'entree de chaque step). Champs connus : docs/analysis.md
# ("Dessin des objects du flight", "Bench de l'original") ; a enrichir au fil de l'analyse.
# Usage : state.py states.npz [STEP...]   (default : le last step) ; --suivi CHAMP OBJET : value
# d'un field a chaque step.
import struct
import sys
import numpy as np

NOBJ = 61
# tableaux de words par objet (bx = 2 i) : DGROUP + address + 2 i
WORDS = {
    "type": 0xBD1A,         # [bx-0x42E6] : aiguillage de la mise a jour (12 : ship, ...)
    "pitch": 0xBF42,      # vitesses de rotation, degres par step (amorties de 1 par step)
    "yaw": 0xBD9A,
    "roll": 0xD1AC,
    "state": 0xCA56,         # [bx-0x35AA] : state du flight (-1 normal ; 1, 3, 5, 6, 9 : a etudier)
    "ecran_x": 0xACC4,      # [bx-0x533C] (+ demi-width de la view ; 0x8001 : non dessine)
    "ecran_y": 0xAD44,      # [bx-0x52BC]
    "profondeur": 0xB862,   # [bx-0x479E]
    "scale": 0xB8F6,      # [bx-0x470A] (8.8)
    "flags": 0xB7CA,     # [bx-0x4836]
    "view": 0xBB02,          # [bx-0x44FE]
    "angle": 0xBEB2,        # [bx-0x414E] (roll, degres)
    "ship_class": 0xBFF8,       # [bx-0x4008]
    "rayon": 0xC3B0,        # [bx-0x3C50]
    "size": 0xC6D2,       # [bx-0x392E]
}
CAMERA = 0xCE9A             # 3 words longs par objet (vx, vy, vz) inside le repere de la camera
# vecteurs de 3 words longs (24.8) par objet, 12 raw : world
VECTORS = {"position": 0xA9C2, "speed": 0xCAE2, "axe_droite": 0xAEB6, "axe_haut": 0xB1B6,
            "axe_avant": 0xB4B6}   # axes : length 256
SETPOINT = 0xB9F6           # speed de setpoint, word long 24.8 par objet (4 raw)
SIMU_TIME = 0x9D96          # compteur Time du TrainSim (perd 1 par step)


def word(d, a):
    return struct.unpack_from("<h", d, a)[0]


def objects(d):
    """Liste de dicts (un par objet) des champs connus."""
    res = []
    for i in range(NOBJ):
        o = {"i": i}
        for name, a in WORDS.items():
            o[name] = word(d, a + 2 * i)
        o["camera"] = struct.unpack_from("<3i", d, CAMERA + 12 * i)
        for name, a in VECTORS.items():
            o[name] = struct.unpack_from("<3i", d, a + 12 * i)
        o["setpoint"] = struct.unpack_from("<i", d, SETPOINT + 4 * i)[0]
        res.append(o)
    return res


def active(d):
    """Objets present (type non nul)."""
    return [o for o in objects(d) if o["type"] != 0]


def show(d, step=None):
    print(f"step {step} : Time {word(d, SIMU_TIME)}")
    v = lambda t: "(" + ", ".join(f"{x / 256:8.1f}" for x in t) + ")"
    for o in active(d):
        if o["type"] <= 4:
            continue                    # (stars, poussieres : types 2 et 4)
        print(f"  {o['i']:2d} type {o['type']:2d} ship_class {o['ship_class']:3d} pos {v(o['position'])} "
              f"speed {v(o['speed'])} setpoint {o['setpoint'] / 256:5.1f}")
        print(f"     before {o['axe_avant']} haut {o['axe_haut']} rotation ({o['pitch']}, "
              f"{o['yaw']}, {o['roll']}) scrn ({o['ecran_x']}, {o['ecran_y']}) "
              f"scl {o['scale']} view {o['view']} angle {o['angle']}")


def main():
    z = np.load(sys.argv[1])
    d, step = z["dgroup"], z["step"]
    args = sys.argv[2:]
    if args and args[0] == "--suivi":
        field, i = args[1], int(args[2])
        a = WORDS[field] + 2 * i
        print(" ".join(str(word(bytes(x), a)) for x in d))
        return
    for p in [int(a) for a in args] or [int(step[-1])]:
        k = int(np.nonzero(step == p)[0][0])
        show(bytes(d[k]), p)


if __name__ == "__main__":
    main()
