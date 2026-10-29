#!/usr/bin/env python3
# Verifie les animations du briefing (briefing.play) contre l'original, image par image : le bench
# played le briefing de la campagne (scripts/campaign.txt) et releve chaque recopie du buffer de la
# scene (9ED6) a l'scrn (TM.DRV [7A5A]) avec la reply en cours (pointeur [bp-4] du repartiteur
# 0x34b2e) ; pour chaque reply, le model la played sur une copy de la memoire de l'original prise
# a la last recopie before elle, outside plan (meme state : images, random 3BD0), et ses images
# sont comparees a celles de l'original, inside l'order. Le bench fait un retour de balayage a chaque
# read du port 3DA : ses step sont plus rapides que les 70 Hz du VGA, les minuteries (60 Hz)
# coupent donc les gros plans after un number d'images different : seules les images communes sont
# comparees, nombres affiches. Plan de navigation (scene 4) : check_map.py.
# -b K : a bar conversation instead (K : 0 Shotglass, 1 and 2 the pilots ; the bench goes to the bar
# and clicks on the character ; 0x34b2e mode 2).
# Usage : check_anim.py [-d] [-i DIR] [-b K]
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import bench  # noqa: E402
import briefing  # noqa: E402
import ia  # noqa: E402
import world  # noqa: E402
import check_ia  # noqa: E402
from writers import fname  # noqa: E402
from check_scenes import MemOrig, buffer  # noqa: E402

DISPATCHER = (0x34B2E, 0x34F83)


class MemAnim(MemOrig):
    """Bloc loaded pendant la reply (absent de la memoire de departure) : taken inside la memoire de
    l'original a la over de la reply, a la meme address."""

    def __init__(self, ram, ds, over):
        super().__init__(ram, ds)
        self.over = over

    def display(self, off, *args):
        if off == 0x3EEDA:               # (the stars' images : already in the original's memory)
            return 0
        return super().display(off, *args)

    def boundary(self, off, *args):
        if off == 0x72DB:
            import mission
            d = mission.block(mission.fname(self, args[0]), args[1])
            if bytes(self.ram).find(d[:64]) < 0:
                a = self.over.find(d[:64])
                assert a > 0, "block %d.%d absent" % (args[0], args[1])
                self.ram[a:a + len(d)] = self.over[a:a + len(d)]
        return super().boundary(off, *args)


def main():
    lines = (bench.ROOT / "tools-py/wc/scripts/campaign.txt").read_text().splitlines()
    talk = int(sys.argv[sys.argv.index("-b") + 1]) if "-b" in sys.argv else None
    if talk is None:
        k = [i for i, l in enumerate(lines) if "click 300 50" in l][0]
        script = lines[:k + 1]
    else:
        k = [i for i, l in enumerate(lines) if "click 295 70" in l][0]
        script = lines[:k] + ["+155 click %d %d" % ((112, 77), (170, 87), (225, 87))[talk]]
    b = bench.Bench()
    before = [None]             # (the bar : memory when the stars' init, 0x3af36, starts)
    b.play("\n".join(script[:-1] if talk is not None else script))
    if talk is not None:                 # (0xae23's first call from 0x3af36 : its return address)
        def init(mu, addr, size, _):
            dg = (b.base + bench.DGROUP) * 16
            if before[0] is not None or struct.unpack("<H", mu.mem_read(dg + 0x9770, 2))[0] != 2:
                return                   # (the bar's own stars : not this one)
            ss, sp = b.r('ss'), b.r('sp')
            ip, cs = struct.unpack("<HH", mu.mem_read(ss * 16 + sp, 4))
            f = cs * 16 + ip - (0x3AF8D - 0x3AF36)
            if bytes(mu.mem_read(f, 12)) == check_ia.EXE[0x3AF36:0x3AF42]:
                before[0] = (bytes(mu.mem_read(0, 0x100000)),
                            struct.unpack("<H", mu.mem_read((b.base + bench.DGROUP) * 16 + 0x7A8C, 2))[0])
        a_ = b.base * 16 + 0xAE23 - 0x1200
        b.mu.hook_add(UC_HOOK_CODE, init, None, a_, a_)
    ds = b.base + bench.DGROUP
    placed = set()
    t0 = b.ticks
    images = {}                # reply -> [images du buffer]
    states = {}                 # reply -> memoire a la last recopie before elle
    fins = {}                  # reply -> memoire a sa last recopie
    der = [None]               # memoire de la last recopie
    premiere = []              # pointeur de la reply 0 (13 raw par reply)

    def copy(mu, addr, size, _):
        ss, bp = b.r('ss'), b.r('bp')
        sp = b.r('ss') * 16 + b.r('sp')
        args = struct.unpack("<4H", mu.mem_read(sp + 4, 8))
        if 0x9ED6 not in args:
            return
        rep = None
        for _ in range(8):
            if not bp:
                break
            obp, ip, cs = struct.unpack("<HHH", mu.mem_read(ss * 16 + bp, 6))
            if DISPATCHER[0] <= (fname(b, cs * 16 + ip) or 0) < DISPATCHER[1]:
                rep = struct.unpack("<HH", mu.mem_read(ss * 16 + obp - 4, 4))
                break
            bp = obp
        if rep is None:
            return
        if not premiere:
            if talk is not None:         # (the list's start : [9A6A + 4 k], k : 0, 1 -> 9A6E, 2 -> 9A72)
                premiere.append(struct.unpack("<H", mu.mem_read(ds * 16 + 0x9A6A + 4 * talk, 2))[0])
            else:
                premiere.append(rep[0])
        n = (rep[0] - premiere[0]) // 13
        ram = bytes(mu.mem_read(0, 0x100000))
        e = (ram, struct.unpack("<H", mu.mem_read(ds * 16 + 0x7A8C, 2))[0])
        if n not in images:
            images[n] = []
            states[n] = der[0] or before[0] or e   # (first reply seen : the bar, the state at the
                                                  #  stars' init ; else its first image, skipped)
        images[n].append(buffer(ram, ds))
        fins[n] = e
        if reps[n][0] != 4:            # (pendant le plan, 9ED6 decrit le buffer du plan)
            der[0] = e

    if talk is None:
        reps = [r for r in briefing.replies(*world.CAMPAIGN) if r[0] != briefing.END]
    else:
        import mission
        o = (0x10, 0x20, 0x18)[talk]
        reps = [r for r in briefing.replies_block(mission.block(briefing.FILE, 4 * world.CAMPAIGN[0]
                + world.CAMPAIGN[1]), o, o + 4) if r[0] != briefing.END]
        print("replies", [(r[0], r[1], r[4][:40]) for r in reps])
    if talk is not None:                 # (the copy hooked before the click)
        off, seg = struct.unpack_from("<HH", b.dgroup(), 0x7A5A)
        placed.add(seg * 16 + off)
        b.mu.hook_add(UC_HOOK_CODE, copy, None, seg * 16 + off, seg * 16 + off)
        b.play(script[-1])
    while b.ticks < t0 + 5900:
        b.tick()
        if b.ticks % 30 == 0:
            off, seg = struct.unpack_from("<HH", b.dgroup(), 0x7A5A)
            if seg * 16 + off and seg * 16 + off not in placed:
                placed.add(seg * 16 + off)
                b.mu.hook_add(UC_HOOK_CODE, copy, None, seg * 16 + off, seg * 16 + off)
                b.mu.ctl_flush_tb()

    print(f"replies views : {sorted(images)}")
    ok = tot = 0
    for kr in sorted(images):
        r = reps[kr]
        if r[0] == 4:
            continue
        n = kr
        prev = briefing.scene_played(reps[kr - 1], None) if kr - 1 in images else None
        ram, seg_rot = states[n]
        m = MemAnim(bytearray(ram), ds, fins[n][0])
        m.t = check_ia.test_flight.TABLES
        m.state_rot = struct.unpack_from("<H", ram, seg_rot * 16 + 0x4AA)[0]
        mod = []
        try:
            for e in briefing.play(m, r, prev):
                if e == briefing.IMAGE:
                    mod.append(buffer(bytes(m.ram), ds))
        except ia.NonModelise as ex:
            print(f"  reply {kr} (scene {r[0]}) : model : {ex}")
            continue
        o = images[n]
        if n == min(images) and talk is None:    # (the first reply seen : its first image, skipped)
            o, mod = o[1:], mod[1:]
        c = min(len(o), len(mod))
        gaps = [i for i in range(c) if (o[i] != mod[i]).any()]
        tot += 1
        ok += not gaps
        print(f"  reply {kr:2d} scene {r[0]:2d} : images original {len(o)}, model {len(mod)} ;"
              f" {c - len(gaps)}/{c} identiques" + (f" (premiere differente : {gaps[0]},"
              f" {int((o[gaps[0]] != mod[gaps[0]]).sum())} pixels)" if gaps else ""))
        if gaps and "-d" in sys.argv:
            i = gaps[0]
            ys, xs = np.nonzero(o[i] != mod[i])
            print(f"     zone x {xs.min()}-{xs.max()}, y {ys.min()}-{ys.max()}")
            if "-i" in sys.argv:
                from PIL import Image
                d = Path(sys.argv[sys.argv.index("-i") + 1])
                d.mkdir(parents=True, exist_ok=True)
                pal = bytes(min(255, v * 4 + v // 16) for v in b.dac)
                for name, t in (("original", o[i]), ("model", mod[i])):
                    im = Image.frombytes("P", (320, 128), t.tobytes())
                    im.putpalette(pal)
                    im.resize((640, 256)).save(d / f"anim_{kr:02d}_{name}.png")
    print(f"{ok} replies sur {tot} identiques a l'original (images communes)")
    return 0 if ok == tot else 1


if __name__ == "__main__":
    sys.exit(main())
