#!/usr/bin/env python3
# Lecture des videos de DOSBox (AVI, codec ZMBV, 8 bits par pixel) et mesure de la cadence d'un
# jeu : DOSBox enregistre chaque trame VGA (70 Hz) ; on compte les trames ou l'image a change.
# ZMBV (dosbox zmbv.cpp) : octet d'indicateurs (bit 0 = image cle, bit 1 = palette changee) ;
# image cle : 6 octets (version, compression 1 = zlib, format 4 = 8 bits, largeur et hauteur des
# blocs), puis flux zlib (un seul flux, remis a zero a chaque image cle) : palette 768 octets +
# pixels. Image delta : [palette XOR 768 octets], table de 2 octets par bloc (dx, dy : vecteur =
# octet signe >> 1 ; bit 0 de dx = donnees XOR presentes), alignee sur 4, puis les XOR des blocs.
# Usage : zmbv.py FICHIER.avi [-p DOSSIER] (une image PNG par seconde, pour reperer les passages)
import struct, sys, zlib
from pathlib import Path
import numpy as np

def chunks_video(d):
    """Donnees des images video ('00dc') de la liste 'movi', dans l'ordre, et duree d'une trame."""
    us = struct.unpack("<I", d[0x20:0x24])[0]
    i = d.index(b"movi") + 4
    out = []
    while i + 8 <= len(d):
        cid, taille = d[i:i + 4], struct.unpack("<I", d[i + 4:i + 8])[0]
        if cid == b"LIST":
            i += 12; continue
        if cid == b"idx1":
            break
        if cid[2:] == b"dc":
            out.append(d[i + 8:i + 8 + taille])
        i += 8 + taille + (taille & 1)
    return out, us

def decoder(trames, l=320, h=200):
    image = np.zeros((h, l), np.uint8)
    pal = np.zeros(768, np.uint8)
    z = None; bl = bh = 16
    for t in trames:
        if not t:
            yield image, pal; continue
        ind = t[0]
        if ind & 1:
            _, _, comp, fmt, bl, bh = t[1:7]
            assert comp == 1 and fmt == 4, (comp, fmt)
            z = zlib.decompressobj()
            brut = z.decompress(t[7:])
            pal = np.frombuffer(brut[:768], np.uint8).copy()
            image = np.frombuffer(brut[768:768 + l * h], np.uint8).reshape(h, l).copy()
            yield image, pal; continue
        brut = z.decompress(t[1:])
        p = 0
        if ind & 2:
            pal ^= np.frombuffer(brut[:768], np.uint8); p = 768
        nx, ny = (l + bl - 1) // bl, (h + bh - 1) // bh
        n = nx * ny
        vec = np.frombuffer(brut[p:p + 2 * n], np.int8).reshape(n, 2)
        p += (2 * n + 3) & ~3
        M = 16  # marge de zeros autour de l'image precedente (les vecteurs peuvent en sortir)
        prec = np.zeros((h + 2 * M, l + 2 * M), np.uint8); prec[M:M + h, M:M + l] = image
        image = image.copy()
        for k in range(n):
            by, bx = divmod(k, nx)
            x0, y0 = bx * bl, by * bh
            w, hh = min(bl, l - x0), min(bh, h - y0)
            dx, dy = int(vec[k, 0]), int(vec[k, 1])
            vx, vy = dx >> 1, dy >> 1
            if vx or vy:
                image[y0:y0 + hh, x0:x0 + w] = prec[M + y0 + vy:M + y0 + vy + hh, M + x0 + vx:M + x0 + vx + w]
            if dx & 1:
                bloc = np.frombuffer(brut[p:p + w * hh], np.uint8).reshape(hh, w)
                image[y0:y0 + hh, x0:x0 + w] ^= bloc
                p += w * hh
        yield image, pal

if __name__ == "__main__":
    f = Path(sys.argv[1])
    dossier = Path(sys.argv[sys.argv.index("-p") + 1]) if "-p" in sys.argv else None
    trames, us = chunks_video(f.read_bytes())
    hz = 1e6 / us
    print(f"{f.name} : {len(trames)} trames a {hz:.2f} Hz ({len(trames) / hz:.1f} s)")
    prec = None; changes = []
    for n, (im, pal) in enumerate(decoder(trames)):
        if prec is not None and not np.array_equal(im, prec):
            changes.append(n)
        if dossier and n % round(hz) == 0:
            from PIL import Image
            dossier.mkdir(parents=True, exist_ok=True)
            rgb = pal.reshape(256, 3)[im]
            rgb = (rgb.astype(np.uint16) * 255 // 63).astype(np.uint8) if pal.max() < 64 else rgb
            Image.fromarray(rgb).save(dossier / f"{f.stem}_{n // round(hz):03d}s.png")
        prec = im
    ch = np.array(changes)
    print("seconde : trames changees")
    sec = np.bincount((ch / hz).astype(int), minlength=int(len(trames) / hz) + 1)
    print(" ".join(f"{s}:{c}" for s, c in enumerate(sec)))
    if len(ch) > 1:
        ecarts = np.diff(ch)
        v, c = np.unique(ecarts, return_counts=True)
        print("ecarts entre changements (trames de 70 Hz) :", dict(zip(v.tolist(), c.tolist())))
