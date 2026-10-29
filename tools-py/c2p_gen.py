#!/usr/bin/env python3
"""Conversion chunky -> plans entrelaces du Falcon (8 bits), par fusions de registres : genere
build/data/c2p8.i (32 pixels read en (a0)+ -> 2 groupes de 16 px written en 0-31(a1) ; modifie
d0-d7/a6) et le verifie (mini-interpreteur des instructions utilisees, compare a une conversion
de reference sur des pixels aleatoires).

Fusion (A, B, s, mask) : t = ((A >> s) ^ B) & mask ; B ^= t ; A ^= t << s. Cinq passes
(decalages 16, 8, 4, 2, 1) between registres dont l'indice differe d'un bit : la sequence ci-dessous
est la seule (recherche exhaustive) qui kept l'order des pixels ; le plan p est alors inside le
registre PLAN_DE.index(p). Les 8 valeurs occupent les 8 registres de payload : une est garee inside
a6, d7 sert de temporaire. Outil de mesure (src/bancmem.s), step utilise par le jeu.
Usage : c2p_gen.py OUTPUT.i"""
import random
import sys

PASSES = [(16, 2), (8, 1), (4, 0), (2, 2), (1, 1)]   # (decalage, bit d'indice) ; A = indice avec le bit
MASK = {8: "$00ff00ff", 4: "$0f0f0f0f", 2: "$33333333", 1: "$55555555"}
PLAN_DE = [7, 3, 6, 2, 5, 1, 4, 0]                  # plan content par chaque value a la over


def generate():
    place = {v: f"d{v}" for v in range(7)}
    place[7] = "a6"
    code = ["\tmovem.l\t(a0)+,d0-d6\t\t; 28 pixels", "\tmove.l\t(a0)+,a6\t\t; 4 pixels (gares)"]
    for s, m in PASSES:
        for i in range(8):
            if (i >> m) & 1:
                continue
            A, B = i | (1 << m), i
            for v in (A, B):
                if place[v] == "a6":   # la ramener en registre de payload, a la place d'une other
                    w = next(x for x in range(8) if x not in (A, B) and place[x] != "a6")
                    code.append(f"\texg\t{place[w]},a6")
                    place[v], place[w] = place[w], "a6"
            a, b = place[A], place[B]
            if s == 16:   # t = (A >> 16) ^ B.w, word haut a 0 : step de mask, swap pour t << 16
                code += [f"\tmove.l\t{a},d7", "\tclr.w\td7", "\tswap\td7", f"\teor.w\t{b},d7",
                         f"\teor.l\td7,{b}", "\tswap\td7", f"\teor.l\td7,{a}"]
            else:
                code += [f"\tmove.l\t{a},d7", f"\tlsr.l\t#{s},d7", f"\teor.l\t{b},d7",
                         f"\tand.l\t#{MASK[s]},d7", f"\teor.l\td7,{b}", f"\tlsl.l\t#{s},d7",
                         f"\teor.l\td7,{a}"]
    for v in range(8):   # la value garee : inside d7 (le temporaire est free)
        if place[v] == "a6":
            code.append("\tmove.l\ta6,d7")
            place[v] = "d7"
    for v in range(8):   # word haut -> group 0 (pixels 0-15), word bas -> group 1
        p, r = PLAN_DE[v], place[v]
        code += [f"\tmove.w\t{r},{16 + 2 * p}(a1)", f"\tswap\t{r}", f"\tmove.w\t{r},{2 * p}(a1)"]
    return code


def execute(code, pixels):
    """Execute le code genere sur 32 pixels -> 32 raw de output."""
    M = 0xFFFFFFFF
    R = {f"d{i}": 0 for i in range(8)}
    R["a6"] = 0
    output, pos = bytearray(32), 0

    def read():
        nonlocal pos
        pos += 4
        return int.from_bytes(bytes(pixels[pos - 4:pos]), "big")
    for line in code:
        line = line.split(";")[0].strip()
        op, args = line.split(None, 1)
        a = [x.strip() for x in args.split(",")]
        if op == "movem.l":
            for i in range(7):
                R[f"d{i}"] = read()
        elif op == "move.l":
            R[a[1]] = read() if a[0] == "(a0)+" else R[a[0]]
        elif op == "exg":
            R[a[0]], R[a[1]] = R[a[1]], R[a[0]]
        elif op == "clr.w":
            R[a[0]] &= 0xFFFF0000
        elif op == "swap":
            R[a[0]] = ((R[a[0]] << 16) | (R[a[0]] >> 16)) & M
        elif op == "eor.w":
            R[a[1]] ^= R[a[0]] & 0xFFFF
        elif op == "eor.l":
            R[a[1]] ^= R[a[0]]
        elif op == "lsr.l":
            R[a[1]] >>= int(a[0][1:])
        elif op == "lsl.l":
            R[a[1]] = (R[a[1]] << int(a[0][1:])) & M
        elif op == "and.l":
            R[a[1]] &= int(a[0][2:], 16)
        elif op == "move.w":
            d = int(a[1].split("(")[0])
            output[d:d + 2] = (R[a[0]] & 0xFFFF).to_bytes(2, "big")
        else:
            raise ValueError(line)
    return output


def reference(pixels):
    output = bytearray(32)
    for g in range(2):
        for p in range(8):
            w = 0
            for x in range(16):
                w = (w << 1) | ((pixels[16 * g + x] >> p) & 1)
            output[16 * g + 2 * p:16 * g + 2 * p + 2] = w.to_bytes(2, "big")
    return output


code = generate()
for _ in range(2000):
    px = [random.randrange(256) for _ in range(32)]
    assert execute(code, px) == reference(px), "c2p genere incorrect"
open(sys.argv[1], "w").write("; c2p8.i - genere par tools-py/c2p_gen.py (ne step modifier)\n"
                             + "\n".join(code) + "\n")
