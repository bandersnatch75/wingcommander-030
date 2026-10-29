#!/usr/bin/env python3
# Etat de departure de VOL.PRG (src/flight_game.s) : segment des payload (64 Ko, order 68000) de la head
# d'une stage du TrainSim, construit depuis le WC.EXE du player (start_state.state_falcon : le
# fname, l'opponent, les constantes de la machine de reference ; la preparation et le
# lancement sont faits par le programme, src/mission.i) : build/data/flight_state.bin (jamais
# diffuse). Ou, pour compare, un state de combat capture inside l'original (capture N).
# Usage : make_vol.py [ADVERSAIRE]   |   make_vol.py capture [N]
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import state68  # noqa: E402
import start_state  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def main():
    a = sys.argv[1:]
    output = ROOT / "build/data/flight_state.bin"
    if a[:1] == ["capture"]:
        n = int(a[1]) if len(a) > 1 else 0
        states = np.load(ROOT / "build/data/states_combat.npz")["dgroup"]
        output.write_bytes(state68.convert(bytes(states[n])))
        print(f"state capture {n} sur {len(states)} -> {output.relative_to(ROOT)}")
        return
    opp = int(a[0]) if a else 0
    exe = (ROOT / "orig/gog/WC.EXE").read_bytes()
    output.write_bytes(state68.convert(start_state.state_falcon(exe, opp)))
    print(f"head d'stage du TrainSim (opponent {opp}) -> {output.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
