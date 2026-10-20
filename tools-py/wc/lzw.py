#!/usr/bin/env python3
# Decompression LZW d'Origin (hypothese : celle d'Ultima VI) : 4 octets = taille decompressee
# (petit-boutiste), puis codes de 9 a 12 bits lus bit de poids faible d'abord ; 0x100 = remise a
# zero du dictionnaire, 0x101 = fin.
import sys

def lzw(d, debut=0):
    taille = int.from_bytes(d[debut:debut + 4], "little")
    pos = (debut + 4) * 8
    largeur, suivant = 9, 0x102
    dico = {i: bytes([i]) for i in range(256)}
    sortie = bytearray()
    prec = None
    fin_bits = len(d) * 8
    while len(sortie) < taille and pos + largeur <= fin_bits:
        octets = d[pos // 8: pos // 8 + 3] + b"\0\0"
        code = (int.from_bytes(octets[:3], "little") >> (pos % 8)) & ((1 << largeur) - 1)
        pos += largeur
        if code == 0x100:
            largeur, suivant, prec = 9, 0x102, None
            dico = {i: bytes([i]) for i in range(256)}
            continue
        if code == 0x101:
            break
        if code in dico:
            ent = dico[code]
        elif code == suivant and prec is not None:
            ent = prec + prec[:1]
        else:
            raise ValueError(f"code {code:#x} invalide a {len(sortie)} (suivant {suivant:#x})")
        sortie += ent
        if prec is not None:
            dico[suivant] = prec + ent[:1]
            suivant += 1
            if suivant >= (1 << largeur) and largeur < 12:
                largeur += 1
        prec = ent
    return taille, bytes(sortie), pos

if __name__ == "__main__":
    d = open(sys.argv[1], "rb").read()
    t, s, p = lzw(d, int(sys.argv[2], 0))
    print(f"annonce {t}, obtenu {len(s)}, fin a l'octet {p // 8:#x}")
    if len(sys.argv) > 3:
        open(sys.argv[3], "wb").write(s)
