#!/usr/bin/env python3
# Verification de bout en bout du prototype : la scene d'un pas, vaisseaux dessines par le code
# original (SUPERTM.DRV dans Unicorn, tools-py/wc/supertm.py) a partir des fichiers de la copie GOG,
# comparee au rendu de reference (proto_ref.py), lui-meme compare aux captures du 68030.
# Usage : proto_orig.py PAS...
import struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent)); sys.path.insert(0, str(Path(__file__).parent / "wc"))
import proto_ref as R
from conteneur import blocs
from supertm import Pilote
import make_proto as M

G = Path(__file__).resolve().parents[1] / "orig/gog/GAMEDAT"
pil = Pilote(G / "SUPERTM.DRV")
vues = [blocs((G / f).read_bytes()) for f in M.VAISSEAUX]
c, b, w = R.c, R.b, R.w
for pas in map(int, sys.argv[1:]):
    ref = R.rendu(pas)
    im = np.frombuffer(b[c["P_COCKPIT"]:c["P_COCKPIT"] + 64000], np.uint8).reshape(200, 320).copy()
    Y0, Y1 = c["BANDE_Y0"], c["BANDE_Y1"]
    im[Y0:Y1 + 1] = 0
    o = c["P_ETOILES"]
    for k in range(c["NETOILES"]):
        im[w(o + 6 * k + 2), w(o + 6 * k)] = w(o + 6 * k + 4)
    for k in reversed(range(c["NV"])):
        e = c["P_SCENARIO"] + (pas * c["NV"] + k) * 8
        x, y, s, n = w(e), w(e + 2), w(e + 4), w(e + 6)
        bloc = vues[n // M.VUES][n % M.VUES][3]
        im = pil.dessiner(bloc, 0, x, y, echelle=s, clip=(0, Y0, 319, Y1), ecran=im)
    o = c["P_COCK_BANDE"]; ns = w(o); o += 2
    for _ in range(ns):
        y, x, n_ = w(o), w(o + 2), w(o + 4)
        im[y, x:x + n_] = np.frombuffer(b[o + 6:o + 6 + n_], np.uint8); o += 6 + n_ + (n_ & 1)
    print(f"pas {pas} : {(im != ref).sum()} pixels differents entre l'original (SUPERTM.DRV) et la reference")
