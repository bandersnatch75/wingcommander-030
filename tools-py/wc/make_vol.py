#!/usr/bin/env python3
# Etat de depart de VOL.PRG (src/voljeu.s) : segment des donnees (64 Ko, ordre 68000) d'une partie
# du TrainSim capturee dans l'original (build/data/etats_combat.npz, capture_combat.py), tire de la
# copie du joueur : build/data/vol_etat.bin (jamais diffuse).
# Usage : make_vol.py [ETAT] (numero de l'etat, 0 par defaut)
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import etat68  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    etats = np.load(RACINE / "build/data/etats_combat.npz")["dgroup"]
    sortie = RACINE / "build/data/vol_etat.bin"
    sortie.write_bytes(etat68.convertir(bytes(etats[n])))
    print(f"etat {n} sur {len(etats)} -> {sortie.relative_to(RACINE)}")


if __name__ == "__main__":
    main()
