#!/usr/bin/env python3
# Rendu de reference du prototype (src/proto.s), meme arithmetique entiere que le 68030, a partir de
# build/data/proto.bin : image d'index du pas n ; compare a une capture de Hatari (ecran double en
# 640x400 : un pixel sur deux), couleurs a la precision du mode (8 bits : 6 bits par composante ;
# 16 bits : RGB565). Usage : proto_ref.py PAS capture.png [8|16]
import struct, sys
from pathlib import Path
import numpy as np
from PIL import Image

D = Path("build/data")
c = {l.split()[0]: int(l.split()[-1]) for l in (D / "proto.i").read_text().splitlines()[1:]}
b = (D / "proto.bin").read_bytes()
w = lambda o: struct.unpack(">h", b[o:o + 2])[0]
l32 = lambda o: struct.unpack(">i", b[o:o + 4])[0]

def rendu(pas):
    im = np.frombuffer(b[c["P_COCKPIT"]:c["P_COCKPIT"] + 64000], np.uint8).reshape(200, 320).copy()
    Y0, Y1 = c["BANDE_Y0"], c["BANDE_Y1"]
    im[Y0:Y1 + 1] = 0
    o = c["P_ETOILES"]
    for k in range(c["NETOILES"]):
        x, y, col = w(o + 6 * k), w(o + 6 * k + 2), w(o + 6 * k + 4)
        im[y, x] = col
    for k in reversed(range(c["NV"])):
        e = c["P_SCENARIO"] + (pas * c["NV"] + k) * 16
        x, y, ech, inv, n = w(e), w(e + 2), l32(e + 4), l32(e + 8), w(e + 12)
        a = l32(c["P_IMAGES"] + 4 * n)
        h, gx, gy = w(a + 2), w(a + 4), w(a + 6)
        haut = y - ((gy * ech) >> 16)
        nl = (h * ech) >> 16
        if nl <= 0: continue
        racc = 0
        if haut < Y0:
            saut = Y0 - haut; nl -= saut
            if nl <= 0: continue
            racc = saut * inv; haut = Y0
        if haut + nl - 1 > Y1:
            nl = Y1 - haut + 1
            if nl <= 0: continue
        for j in range(haut, haut + nl):
            r = min(racc >> 16, h - 1)
            p = a + w(a + 8 + 2 * r)
            ns = w(p); p += 2
            for _ in range(ns):
                sx, n_ = w(p), w(p + 2); px = b[p + 4:p + 4 + n_]; p += 4 + n_ + (n_ & 1)
                X0 = x + (((sx - gx) * ech) >> 16)
                X1 = x + (((sx + n_ - gx) * ech) >> 16)
                acc = 0
                if X0 < 0:
                    acc = (-X0) * inv; X0 = 0
                X1 = min(X1, 320)
                for X in range(X0, X1):
                    i = acc >> 16
                    im[j, X] = px[i] if i < n_ else b[p - n_ - (n_ & 1) + i]  # (lecture au-dela, comme le 68030)
                    acc += inv
            racc += inv
    o = c["P_COCK_BANDE"]; ns = w(o); o += 2
    for _ in range(ns):
        y, x, n_ = w(o), w(o + 2), w(o + 4)
        im[y, x:x + n_] = np.frombuffer(b[o + 6:o + 6 + n_], np.uint8); o += 6 + n_ + (n_ & 1)
    return im

if __name__ == "__main__":
    pas, cap = int(sys.argv[1]), sys.argv[2]
    mode = sys.argv[3] if len(sys.argv) > 3 else "8"
    im = rendu(pas)
    pal = np.array([struct.unpack(">I", b[4 * i:4 * i + 4])[0] for i in range(256)])
    rgb8 = np.stack([(pal >> 24) & 0xFC, (pal >> 16) & 0xFC, pal & 0xFC], 1)
    attendu = rgb8[im].astype(int)
    vu = np.asarray(Image.open(cap).convert("RGB"))[::2, ::2].astype(int)
    tol = 7 if mode == "8" else 12
    ecart = np.abs(vu - attendu).max(2)
    faux = ecart > tol
    print(f"{cap} : {faux.sum()} pixels differents (tolerance {tol} par composante), ecart max {ecart.max()}")
    if faux.any():
        ys, xs = np.where(faux); print("  premiers :", list(zip(xs[:8], ys[:8])))
