#!/usr/bin/env python3
# Memoire du PC pour les modeles de l'display (cockpit, textes, instruments) : le first Mo
# entier (le DGROUP, les tampons d'scrn, les images et les polices chargees inside le tas), avec les
# access de ia.Mem sur le DGROUP. Les pilots graphiques (pilots.py) ecrivent inside les tampons
# decrits par un descripteur du DGROUP : segment, table des lines (decalages, inside le DGROUP),
# cut x0, y0, x1, y1.
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402

L, H = 320, 200


class MemPC(ia.Mem):
    def __init__(self, ram, ds, tables=None):
        super().__init__(b"", tables)
        self.ram = ram if isinstance(ram, bytearray) else bytearray(ram)
        self.ds = ds
        self.d = memoryview(self.ram)[ds * 16:ds * 16 + 0x10000]

    def boundary(self, off, *args):
        """Fonction de l'original outside model (chargement d'un block 0x72db, memoire 0x10612, buffer de
        la view 0xdc35 / 0xe101) : ses ecritures en memoire, relevees sur l'original (check_pc.py), sont
        rejouees ; rend dx:ax. Sur le Falcon : chargement par handle, tampons fixes."""
        e = next(self.boundaries, None) if getattr(self, "boundaries", None) is not None else None
        if e is None or e[0] != off:
            raise ia.NonModelise("boundary 0x%x" % off)
        for a, v in e[1]:
            self.ram[a] = v
        return e[2]

    # --- memoire lointaine (pointeur seg:off en word long : seg << 16 | off) ---
    def lin(self, p):
        return (((p >> 16) & 0xFFFF) * 16 + (p & 0xFFFF)) & 0xFFFFF

    def fb(self, p, k=0):
        return self.ram[(self.lin(p) + k) & 0xFFFFF]

    def fw(self, p, k=0):
        a = (self.lin(p) + k) & 0xFFFFF
        return self.ram[a] | (self.ram[a + 1] << 8)

    def byte_data(self, p, n):
        a = self.lin(p)
        return bytes(self.ram[a:a + n])

    def collection(self, p):
        """Bloc d'images (size en head, 32 bits) pointe par p."""
        a = self.lin(p)
        n = struct.unpack_from("<I", self.ram, a)[0]
        return bytes(self.ram[a:a + n])


class Surface:
    """Tampon decrit par le descripteur desc (address inside le DGROUP)."""

    def __init__(self, m, desc, clip=None):
        """clip : cut d'une copy du descripteur faite par l'appelant (sur sa stack)."""
        self.m = m
        self.seg = m.w(desc) & 0xFFFF
        self.table = m.w(desc + 2) & 0xFFFF
        self.clip = tuple(clip) if clip else tuple(m.w(desc + 4 + 2 * k) for k in range(4))

    def line(self, y):
        return self.m.w(self.table + 2 * y) & 0xFFFF

    def addr(self, x, y):
        return (self.seg * 16 + ((self.line(y) + x) & 0xFFFF)) & 0xFFFFF

    def regular(self):
        """(begin, step) si les lines 0..y1 sont regulieres."""
        n = self.clip[3] + 1
        l0 = self.line(0)
        step = self.line(1) - l0 if n > 1 else L
        if any(self.line(y) != l0 + step * y for y in range(n)):
            return None
        return l0, step

    def canvas(self):
        """Toile 320 x 200 dont le coin haut-gauche est celui du buffer (pour scale.py), et la
        function qui y recopie le resultat."""
        l0, step = self.regular()
        n = self.clip[3] + 1
        base = self.seg * 16 + l0
        view = np.frombuffer(self.m.ram, np.uint8, count=step * n, offset=base).reshape(n, step)
        t = np.zeros((H, L), np.uint8)
        k = min(step, L)
        t[:n, :k] = view[:, :k]

        def restore():
            view[:, :k] = t[:n, :k]
        return t, restore
