#!/usr/bin/env python3
# Qui written what pendant un step du flight : bench (bench.py) mene jusqu'au combat par un script, puis
# point d'stop sur les ecritures inside des zones de DGROUP pendant N step ; chaque instruction
# fautive est retrouvee inside WC.EXE (residente : address ; overlay : recherche de ses raw) et
# rattachee a sa function (first 55 8B EC qui precede).
# Usage : writers.py SCRIPT [N] [ZONE...]   (ZONE = name:begin:size en hexa, DGROUP)
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import bench
import numpy as np
from unicorn import UC_HOOK_MEM_WRITE

ZONES = {"position": (0xA9C2, 0x300), "speed": (0xCAE2, 0x300), "axe_droite": (0xAEB6, 0x300),
         "axe_haut": (0xB1B6, 0x300), "axe_avant": (0xB4B6, 0x300)}
EXE = (bench.ROOT / "orig/gog/WC.EXE").read_bytes()


OVL = np.frombuffer(EXE, np.uint8)[0x20BC0:]


def fname(b, lin):
    """Offset inside WC.EXE de l'instruction en lin (memoire du bench). Overlays : comparaison
    approchee de 48 raw (les calls lointains y sont reloges au chargement) ; meilleure
    position si au moins 44 raw equal et unique."""
    img = lin - b.base * 16
    if 0 <= img < 0x20BC0 - 0x1200:
        return img + 0x1200
    w = np.frombuffer(bytes(b.mu.mem_read(lin - 16, 48)), np.uint8)
    win = np.lib.stride_tricks.sliding_window_view(OVL, 48)
    equal = (win == w).sum(axis=1)
    k = int(equal.argmax())
    if equal[k] < 44 or (equal == equal[k]).sum() > 1:
        return None
    return 0x20BC0 + k + 16


def function(off):
    if off is None:
        return None
    k = EXE.rfind(b"\x55\x8b\xec", 0, off + 1)
    return k


def main():
    script = Path(sys.argv[1]).read_text()
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 3
    zones = dict(ZONES)
    for z in sys.argv[3:]:
        name, d, t = z.split(":")
        zones[name] = (int(d, 16), int(t, 16))
    b = bench.Bench()
    b.play(script)
    ds = (b.base + bench.DGROUP) * 16
    seen = defaultdict(Counter)

    def written(mu, access, address, size, value, _):
        a = address - ds
        for name, (d, t) in zones.items():
            if d <= a < d + t:
                lin = b.r('cs') * 16 + b.r('ip')
                seen[name][(lin, (a - d) // 12)] += 1
    b.mu.hook_add(UC_HOOK_MEM_WRITE, written, None, ds, ds + 0xFFFF)
    p0 = b.step
    while b.step < p0 + n:
        b.tick()
    cache = {}
    for name, c in seen.items():
        par_f = defaultdict(set)
        for (lin, obj), k in c.items():
            if lin not in cache:
                off = fname(b, lin)
                cache[lin] = (off, function(off))
            off, f = cache[lin]
            par_f[(f, off)].add(obj)
        print(name)
        for (f, off), objs in sorted(par_f.items(), key=lambda x: (x[0][0] or 0, x[0][1] or 0)):
            f_ = f"{f:06x}" if f is not None else "?"
            o_ = f"{off:06x}" if off is not None else "?"
            print(f"  function {f_}  instruction {o_}  objects {sorted(objs)[:12]}")


if __name__ == "__main__":
    main()
