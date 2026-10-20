#!/usr/bin/env python3
# Overlays VROOMM de WC.EXE (Turbo C++) : talons dans l'image (paragraphe qui commence par
# int 3Fh) : +0 CD 3F, +2 (mot), +4 offset du code dans la zone d'overlays (32 bits), +8 taille du
# code, +A taille des relocations, +C nombre de points d'entree ; points d'entree a +0x20, 5
# octets chacun : CD 3F, offset de la fonction dans le code de l'overlay, 00.
# Code de l'overlay : fichier = debut FBOV + 0x10 + offset (verifie par les prologues 55 8B EC).
# Usage : overlays.py [WC.EXE] : liste (segment du talon, offset fichier, taille, entrees).
import re, struct, sys

def overlays(d):
    F = d.index(b"FBOV", 0x1200)
    img = d[0x1200:F]
    res = []
    for m in re.finditer(re.escape(b"\xcd\x3f"), img):
        a = m.start()
        if a % 16:
            continue
        off, taille, rel, n = struct.unpack("<IHHH", img[a + 4:a + 14])
        if taille == 0 or F + 0x10 + off + taille > len(d) or img[a + 0x20:a + 0x22] != b"\xcd\x3f":
            continue  # faux talon (points d'entree d'un autre talon)
        entrees = []
        for k in range(n):
            e = a + 0x20 + 5 * k
            if img[e:e + 2] != b"\xcd\x3f":
                break
            entrees.append(struct.unpack("<H", img[e + 2:e + 4])[0])
        res.append(dict(seg=a // 16, fichier=F + 0x10 + off, taille=taille, rel=rel, entrees=entrees))
    return res

def trouver(ovs, fichier_adr):
    for o in ovs:
        if o["fichier"] <= fichier_adr < o["fichier"] + o["taille"]:
            return o
    return None

if __name__ == "__main__":
    d = open(sys.argv[1] if len(sys.argv) > 1 else "orig/gog/WC.EXE", "rb").read()
    ovs = overlays(d)
    for o in ovs:
        debut = d[o["fichier"]:o["fichier"] + 3].hex()
        print(f"seg {o['seg']:04x} fichier {o['fichier']:06x} code {o['taille']:5d} rel {o['rel']:4d} "
              f"entrees {len(o['entrees']):3d} debut {debut}")
    print(len(ovs), "overlays,", sum(o["taille"] for o in ovs), "octets de code")
