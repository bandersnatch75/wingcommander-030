#!/usr/bin/env python3
# Etats de combat reels pour les tests du portage 68030 (test_ia68.py) : parties du TrainSim inside
# le bench contre les four adversaires, le player visant et tirant, plus longues que celles de
# test_objet68.py (victoires, nouvelles vagues, explosions) ; une part sur deux avec un impact de
# ships force every les 60 step (comme check_ia.py -c).
#   capture_combat.py [PAR_PARTIE [PAS_MAX]] -> build/data/states_combat.npz (DGROUP ; jamais diffuse)
# (step captures au random between 20 et PAS_MAX, 240 avec les chocs : le player y meurt vite ; deux
# parties par opponent et par mode, de seeds differentes)
import random
import struct
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import bench
import ia
import check_ia

ROOT = Path(__file__).resolve().parents[2]
LEAVE = ROOT / "build/data/states_combat.npz"


def part(name, x, y, per_part, step_max, impact, seed):
    b = bench.Bench()
    b.play((bench.ROOT / "tools-py/wc/scripts/simulator.txt").read_text()
            .replace("click 72 45", "click %d %d" % (x, y)))
    ds = (b.base + bench.DGROUP) * 16
    rnd = random.Random(seed)
    p0, t0 = b.step, b.ticks
    step_capture = sorted(rnd.sample(range(20, step_max), per_part))
    states, latest, last_impact = [], None, None
    while step_capture and b.ticks < t0 + 8 * step_max and b.done is None:
        d = b.dgroup()
        if b.step - p0 >= step_capture[0] and latest != b.step:
            states.append(np.frombuffer(bytes(d), np.uint8))
            step_capture.pop(0)
            latest = b.step
        if impact and b.step % 60 == 30 and last_impact != b.step:
            last_impact = b.step
            t1 = struct.unpack_from("<h", d, ia.TYPE + 2)[0]
            if t1 >= 12:
                r = (struct.unpack_from("<h", d, ia.RADIUS)[0]
                     + struct.unpack_from("<h", d, ia.RADIUS + 2)[0]) >> 2
                p = list(struct.unpack_from("<3i", d, ia.POS))
                p[0] += r << 8
                b.mu.mem_write(ds + ia.POS + 12, struct.pack("<3i", *p))
        ex, ey, cx, cy = (struct.unpack_from("<h", d, a)[0]
                          for a in (ia.SCREEN_X + 2, 0xAD44 + 2, 0x3BE4, 0x3BE6))
        if ex != -0x7FFF and 0 <= ex + cx < 320 and 0 <= ey + cy < 200:
            b.souris[0], b.souris[1], b.souris[2] = ex + cx, ey + cy, 1
        else:
            b.souris[2] = 0
            if b.ticks % 20 == 0:
                b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        if b.ticks % 41 == 0:
            b.press(rnd.choice(["up", "down", "left", "right", "+", "-", "tab"]),
                      rnd.randint(4, 30))
        b.tick()
    print(f"{name}{' (chocs)' if impact else ''} : {len(states)} states, {b.step - p0} step", flush=True)
    return states


def main():
    per_part = int(sys.argv[1]) if len(sys.argv) > 1 else 10
    step_max = int(sys.argv[2]) if len(sys.argv) > 2 else 2500
    states = []
    for k, (name, (x, y)) in enumerate(check_ia.ENEMIES.items()):
        for impact in (False, True):
            for g in range(2):
                states += part(name, x, y, per_part, 240 if impact else step_max, impact,
                                17 + 4 * k + 2 * impact + g)
    LEAVE.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(LEAVE, dgroup=np.array(states))
    print(f"{len(states)} states -> {LEAVE.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
