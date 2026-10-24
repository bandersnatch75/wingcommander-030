#!/usr/bin/env python3
# Memoire du PC pour les modeles de l'affichage (cockpit, textes, instruments) : le premier Mo
# entier (le DGROUP, les tampons d'ecran, les images et les polices chargees dans le tas), avec les
# acces de ia.Mem sur le DGROUP. Les pilotes graphiques (pilotes.py) ecrivent dans les tampons
# decrits par un descripteur du DGROUP : segment, table des lignes (decalages, dans le DGROUP),
# decoupe x0, y0, x1, y1.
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

    def frontiere(self, off, *args):
        """Fonction de l'original hors modele (chargement d'un bloc 0x72db, memoire 0x10612, tampon de
        la vue 0xdc35 / 0xe101) : ses ecritures en memoire, relevees sur l'original (verif_pc.py), sont
        rejouees ; rend dx:ax. Sur le Falcon : chargement par poignee, tampons fixes."""
        e = next(self.frontieres, None) if getattr(self, "frontieres", None) is not None else None
        if e is None or e[0] != off:
            raise ia.NonModelise("frontiere 0x%x" % off)
        for a, v in e[1]:
            self.ram[a] = v
        return e[2]

    # --- memoire lointaine (pointeur seg:off en mot long : seg << 16 | off) ---
    def lin(self, p):
        return (((p >> 16) & 0xFFFF) * 16 + (p & 0xFFFF)) & 0xFFFFF

    def fb(self, p, k=0):
        return self.ram[(self.lin(p) + k) & 0xFFFFF]

    def fw(self, p, k=0):
        a = (self.lin(p) + k) & 0xFFFFF
        return self.ram[a] | (self.ram[a + 1] << 8)

    def octets(self, p, n):
        a = self.lin(p)
        return bytes(self.ram[a:a + n])

    def collection(self, p):
        """Bloc d'images (taille en tete, 32 bits) pointe par p."""
        a = self.lin(p)
        n = struct.unpack_from("<I", self.ram, a)[0]
        return bytes(self.ram[a:a + n])


class Surface:
    """Tampon decrit par le descripteur desc (adresse dans le DGROUP)."""

    def __init__(self, m, desc, clip=None):
        """clip : decoupe d'une copie du descripteur faite par l'appelant (sur sa pile)."""
        self.m = m
        self.seg = m.w(desc) & 0xFFFF
        self.table = m.w(desc + 2) & 0xFFFF
        self.clip = tuple(clip) if clip else tuple(m.w(desc + 4 + 2 * k) for k in range(4))

    def ligne(self, y):
        return self.m.w(self.table + 2 * y) & 0xFFFF

    def adr(self, x, y):
        return (self.seg * 16 + ((self.ligne(y) + x) & 0xFFFF)) & 0xFFFFF

    def regulier(self):
        """(debut, pas) si les lignes 0..y1 sont regulieres."""
        n = self.clip[3] + 1
        l0 = self.ligne(0)
        pas = self.ligne(1) - l0 if n > 1 else L
        if any(self.ligne(y) != l0 + pas * y for y in range(n)):
            return None
        return l0, pas

    def toile(self):
        """Toile 320 x 200 dont le coin haut-gauche est celui du tampon (pour echelle.py), et la
        fonction qui y recopie le resultat."""
        l0, pas = self.regulier()
        n = self.clip[3] + 1
        base = self.seg * 16 + l0
        vue = np.frombuffer(self.m.ram, np.uint8, count=pas * n, offset=base).reshape(n, pas)
        t = np.zeros((H, L), np.uint8)
        k = min(pas, L)
        t[:n, :k] = vue[:, :k]

        def rendre():
            vue[:, :k] = t[:n, :k]
        return t, rendre
