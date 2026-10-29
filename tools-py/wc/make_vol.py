#!/usr/bin/env python3
# Etat de depart de VOL.PRG (src/voljeu.s) : segment des donnees (64 Ko, ordre 68000) de la tete
# d'une etape du TrainSim, construit depuis le WC.EXE du joueur (etat_depart.etat_falcon : le
# fichier, l'adversaire, les constantes de la machine de reference ; la preparation et le
# lancement sont faits par le programme, src/mission.i) : build/data/flight_state.bin (jamais
# diffuse). Ou, pour comparer, un etat de combat capture dans l'original (capture N).
# Usage : make_vol.py [ADVERSAIRE]   |   make_vol.py capture [N]
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import etat68  # noqa: E402
import etat_depart  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]


def main():
    a = sys.argv[1:]
    sortie = RACINE / "build/data/flight_state.bin"
    if a[:1] == ["capture"]:
        n = int(a[1]) if len(a) > 1 else 0
        etats = np.load(RACINE / "build/data/etats_combat.npz")["dgroup"]
        sortie.write_bytes(etat68.convertir(bytes(etats[n])))
        print(f"etat capture {n} sur {len(etats)} -> {sortie.relative_to(RACINE)}")
        return
    adv = int(a[0]) if a else 0
    exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
    sortie.write_bytes(etat68.convertir(etat_depart.etat_falcon(exe, adv)))
    print(f"tete d'etape du TrainSim (adversaire {adv}) -> {sortie.relative_to(RACINE)}")


if __name__ == "__main__":
    main()
