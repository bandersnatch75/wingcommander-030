#!/usr/bin/env python3
# Verifie la premiere image des scenes du briefing (briefing.scene) contre l'original : le bench played
# le briefing de la campagne (scripts/campagne.txt) ; a la premiere recopie du buffer de la scene
# (9ED6) a l'scrn (TM.DRV [7A5A]) faite par une routine de scene (stack : retour inside 0x34b2e), le
# model dessine la meme scene sur une copy de la memoire de l'original, buffer d'abord rempli d'une
# colour temoin ; pixels dessines identiques attendus (320 x 128 ; les pixels qu'aucune image ne
# couvre gardent inside l'original le content d'before : comptes a part). Images : celles que l'original
# a en memoire (blocks retrouves par leur content). Usage : check_scenes.py [-d] (-d : zone des gaps)
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import bench  # noqa: E402
import briefing  # noqa: E402
import mission  # noqa: E402
import pc  # noqa: E402
import pilots as P  # noqa: E402
import check_ia  # noqa: E402
from writers import fname  # noqa: E402

# retour inside le repartiteur des scenes (0x34b2e) after l'call de la routine de la scene
SCENES = {0x34DD0: 0, 0x34C2C: 1, 0x34C4A: 2, 0x34E90: 3, 0x34EC2: 5, 0x34C71: 20}   # (20 : gros plan
# du parleur [165B])
WITNESS = 0xEE


class MemOrig(pc.MemPC):
    """Memoire de l'original : chargement d'un block = le block deja en memoire (cherche par sound
    content), memoire rendue without effet."""

    def boundary(self, off, *args):
        if off == 0x72DB:
            d = mission.block(mission.fname(self, args[0]), args[1])
            a = bytes(self.ram).find(d[:64])
            assert a > 0, "block %d.%d absent" % (args[0], args[1])
            return ((a >> 4) << 16) | (a & 15)
        if off == 0x70C4:
            return 0
        return super().boundary(off, *args)


def buffer(ram, ds):
    """Tampon 9ED6 : 128 lines de 320 raw (table des lines du descripteur)."""
    seg, table = struct.unpack_from("<HH", ram, ds * 16 + 0x9ED6)
    lines = [struct.unpack_from("<H", ram, ds * 16 + table + 2 * y)[0] for y in range(128)]
    return np.array([np.frombuffer(ram[seg * 16 + o:seg * 16 + o + 320], np.uint8) for o in lines])


def main():
    lines = (bench.ROOT / "tools-py/wc/scripts/campagne.txt").read_text().splitlines()
    k = [i for i, l in enumerate(lines) if "click 300 50" in l][0]
    b = bench.Bench()
    b.play("\n".join(lines[:k + 1]))
    ds = b.base + bench.DGROUP
    t0 = b.ticks
    seen, placed, current = [], {}, [None]

    def copy(mu, addr, size, _):
        ss, bp = b.r('ss'), b.r('bp')
        f = None
        for _ in range(6):
            if not bp:
                break
            obp, ip, cs = struct.unpack("<HHH", mu.mem_read(ss * 16 + bp, 6))
            o = fname(b, cs * 16 + ip)
            if o in SCENES:
                f = o
                break
            bp = obp
        if f is None or (f == current[0] and f != 0x34C71):
            return
        if f == 0x34C71 and current[0] == (f, mu.mem_read(ds * 16 + 0x165B, 2)):
            return
        if f == 0x34C71:
            f = (f, bytes(mu.mem_read(ds * 16 + 0x165B, 2)))
        current[0] = f
        seen.append((b.ticks - t0, SCENES[f if isinstance(f, int) else f[0]], bytes(mu.mem_read(0, 0x100000)),
                    struct.unpack("<H", mu.mem_read(ds * 16 + 0x7A8C, 2))[0]))

    def put():
        d = b.dgroup()
        off, seg = struct.unpack_from("<HH", d, 0x7A5A)
        lin = seg * 16 + off
        if lin and lin not in placed:
            placed[lin] = b.mu.hook_add(UC_HOOK_CODE, copy, None, lin, lin)
            b.mu.ctl_flush_tb()
    while b.ticks < t0 + 5900:
        b.tick()
        if b.ticks % 30 == 0:
            put()
    ok = 0
    for t, s, ram, seg_rot in seen:
        m = MemOrig(bytearray(ram), ds)
        m.t = check_ia.test_flight.TABLES
        m.state_rot = struct.unpack_from("<H", ram, seg_rot * 16 + 0x4AA)[0]
        P.tm_fill(m, 0x9ED6, WITNESS)
        if s == 20:
            s += m.w(0x165B)
        briefing.scene(m, 0x9ED6, s)
        o, e = buffer(ram, ds), buffer(bytes(m.ram), ds)
        free = e == WITNESS                 # (pixels transparents de toutes les images : l'original
        n = int(((o != e) & ~free).sum())  #  y kept le content d'before)
        ok += n == 0
        print(f"  tick {t:5d} : scene {s} : {n} pixels d'gap ({int(free.sum())} non dessines)")
        if n and "-d" in sys.argv:
            ys, xs = np.nonzero(o != e)
            print(f"     zone x {xs.min()}-{xs.max()}, y {ys.min()}-{ys.max()} ; original {sorted(set(o[o != e].tolist()))[:8]}"
                  f", model {sorted(set(e[o != e].tolist()))[:8]}")
    print(f"{ok} scenes sur {len(seen)} identiques a l'original")
    return 0 if ok == len(seen) else 1


if __name__ == "__main__":
    sys.exit(main())
