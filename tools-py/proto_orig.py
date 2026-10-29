#!/usr/bin/env python3
# End-to-end check of the prototype : the scene of a step, ships drawn by the original
# code (SUPERTM.DRV in Unicorn, tools-py/wc/supertm.py) from the files of the GOG copy,
# compared with the reference rendering (proto_ref.py), itself compared with the captures of the 68030.
# Usage : proto_orig.py STEP...
import struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent)); sys.path.insert(0, str(Path(__file__).parent / "wc"))
import proto_ref as R
from container import blocks
from supertm import Pilot
import make_proto as M

G = Path(__file__).resolve().parents[1] / "orig/gog/GAMEDAT"
pil = Pilot(G / "SUPERTM.DRV")
views = [blocks((G / f).read_bytes()) for f in M.SHIPS]
c, b, w = R.c, R.b, R.w
for step in map(int, sys.argv[1:]):
    ref = R.render(step)
    im = np.frombuffer(b[c["P_COCKPIT"]:c["P_COCKPIT"] + 64000], np.uint8).reshape(200, 320).copy()
    Y0, Y1 = c["STRIP_Y0"], c["STRIP_Y1"]
    im[Y0:Y1 + 1] = 0
    o = c["P_ETOILES"]
    for k in range(c["NSTARS"]):
        im[w(o + 6 * k + 2), w(o + 6 * k)] = w(o + 6 * k + 4)
    for k in reversed(range(c["NV"])):
        e = c["P_SCENARIO"] + (step * c["NV"] + k) * 8
        x, y, s, n = w(e), w(e + 2), w(e + 4), w(e + 6)
        block = views[n // M.VIEWS][n % M.VIEWS][3]
        im = pil.draw(block, 0, x, y, scale=s, clip=(0, Y0, 319, Y1), scrn=im)
    o = c["P_COCK_STRIP"]; ns = w(o); o += 2
    for _ in range(ns):
        y, x, n_ = w(o), w(o + 2), w(o + 4)
        im[y, x:x + n_] = np.frombuffer(b[o + 6:o + 6 + n_], np.uint8); o += 6 + n_ + (n_ & 1)
    print(f"step {step} : {(im != ref).sum()} pixels different between the original (SUPERTM.DRV) and the reference")
