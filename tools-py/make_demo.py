#!/usr/bin/env python3
"""Donnees du programme de demonstration (src/demo.s) : model d'un convertisseur de payload.

Ecrit build/data/demo.bin (palette 256 couleurs du Videl + bg 320x200 en 8 plans entrelaces),
le compresse (build/lzb) inside emu/hd/DEMO.DAT et written build/data/demo.i : les constantes
partagees Python / assembleur (decalages, size du buffer), jamais recopiees a la main.

Usage : make_demo.py   (appele par le Makefile)
"""
import os
import struct
import subprocess

import numpy as np

ROOT = os.path.join(os.path.dirname(__file__), "..")
DATA = os.path.join(ROOT, "build", "data")
HD = os.path.join(ROOT, "emu", "hd")


def palette_videl(rgb):
    """[(r, g, b) 8 bits] x 256 -> 1024 raw : RRRRRRxx GGGGGGxx 00000000 BBBBBBxx."""
    out = bytearray()
    for r, g, b in rgb:
        out += bytes((r & 0xFC, g & 0xFC, 0, b & 0xFC))
    return bytes(out)


def plans8(idx):
    """Indices (h, 320) -> 8 plans entrelaces (8 words par group de 16 px), gros-boutiste."""
    h, w = idx.shape
    g = idx.reshape(h, w // 16, 16).astype(np.uint16)
    weight = (1 << np.arange(15, -1, -1)).astype(np.uint16)
    words = np.stack([(((g >> p) & 1) * weight).sum(-1) for p in range(8)], -1)
    return words.astype(">u2").tobytes()  # (toujours .astype(">u2") : see CLAUDE.md)


def main():
    os.makedirs(DATA, exist_ok=True)
    os.makedirs(HD, exist_ok=True)
    # couleurs 1-199 : degrade ; 255 : white (le carre) ; 0 : noir (bords)
    rgb = [(0, 0, 0)] * 256
    for i in range(1, 200):
        t = i / 199
        rgb[i] = (int(255 * t), int(80 + 100 * (1 - t)), int(255 * (1 - t)))
    rgb[255] = (255, 255, 255)
    y, x = np.mgrid[0:200, 0:320]
    idx = 1 + (y + (x >> 3) + ((x >> 5) & 1) * 20) % 199
    idx[:, :16] = 0          # fenetre de 288 px (x 16 a 303), comme FEN_X0 / FEN_LARG
    idx[:, 304:] = 0
    pal = palette_videl(rgb)
    bg = plans8(idx)
    raw = os.path.join(DATA, "demo.bin")
    open(raw, "wb").write(pal + bg)
    dat = os.path.join(HD, "DEMO.DAT")
    subprocess.run([os.path.join(ROOT, "build", "lzb"), raw, dat], check=True)
    d = open(dat, "rb").read()
    magic, u, gap = struct.unpack(">4sLL", d[:12])
    assert magic == b"LZB1" and u == len(pal) + len(bg)
    size = max(u, gap + len(d) - 12)
    size = (size + 15) & ~15
    with open(os.path.join(DATA, "demo.i"), "w") as f:
        f.write("; genere par tools-py/make_demo.py : ne step modifier\n")
        f.write(f"DEMO_SIZE\tequ\t{size}\t\t; buffer (decompression sur place)\n")
        f.write(f"DEMO_PAL\tequ\t0\t\t; palette (256 words longs du Videl)\n")
        f.write(f"DEMO_BG\tequ\t{len(pal)}\t\t; bg 320x200, 8 plans\n")
        f.write("DEMO_WHITE\tequ\t255\n")


if __name__ == "__main__":
    main()
