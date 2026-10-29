#!/usr/bin/env python3
"""Assemble un source DSP56001 (src/*.a56) avec a56 et written le binary expected par la function
XBIOS Dsp_ExecProg (format "LodToBinary") : pour chaque block de words consecutifs, 3 raw type
de memoire (0 = P, 1 = X, 2 = Y), 3 raw address, 3 raw number de words, puis les words
(3 raw chacun, gros-boutiste).

Ecrit aussi un fname .i (DSP_<NOM>_MOTS : size en words, pour Dsp_ExecProg) et les symbols
exportes du source (lines ";EXPORT name") sub la shape DSP_<NOM>_<SYMBOLE> equ address, et
DSP_<NOM>_FIN_P (address P qui follow le last word).

Programme en memoire P seule, sub l'address 512 : aussi <name>.boot, image de P:0 a la over (3 raw
par word, trous a 0), pour Dsp_ExecBoot (DSP_<NOM>_BOOT_MOTS) : celle-ci remet le DSP a zero before de
load, alors que Dsp_ExecProg suppose le chargeur du TOS inside le DSP (bloque si un programme y
tourne encore : relance after un retour au bureau, 2026-10-24, comme beast-falcon). Source marque
";BOOT_RELOCATE" (chargeur src/dsp_boot.a56) : sa part haute (P >= 512, un block) est mise inside
l'image a la rest de la part basse, en ld_src ; P:0 l'y recopie.

Usage : dsp.py source.a56 output.dsp
"""
import os
import re
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..")
A56 = os.path.join(ROOT, "tools", "bin", "a56")
MEM = {"P": 0, "X": 1, "Y": 2}


def assemble(src):
    """-> (lst de (memoire, address, value), symbols {name: address})."""
    out = os.path.splitext(src)[0] + ".lod.tmp"
    r = subprocess.run([A56, "-o", out, src], capture_output=True, text=True)
    errors = re.search(r"errors=(\d+)", r.stdout)
    if r.returncode or not errors or int(errors.group(1)):
        lines = (r.stdout + r.stderr).splitlines()
        sys.stderr.write("\n".join(x for i, x in enumerate(lines)
                                    if "error" in x or (i and "error" in lines[i - 1])) + "\n")
        sys.exit("a56 : errors d'assemblage")
    words, syms = [], {}
    for line in open(out):
        m = re.match(r"^([PXY]) ([0-9A-F]{4}) ([0-9A-F]{6})$", line.strip())
        if m:
            words.append((m.group(1), int(m.group(2), 16), int(m.group(3), 16)))
        m = re.match(r"^I ([0-9A-F]{6}) (\S+)$", line.strip())
        if m:
            syms[m.group(2)] = int(m.group(1), 16)
    os.remove(out)
    return words, syms


def binary(words):
    blocks = []
    for mem, addr, val in words:
        if blocks and blocks[-1][0] == mem and blocks[-1][1] + len(blocks[-1][2]) == addr:
            blocks[-1][2].append(val)
        else:
            blocks.append((mem, addr, [val]))
    out = bytearray()
    for mem, addr, vals in blocks:
        for v in (MEM[mem], addr, len(vals)) + tuple(vals):
            out += v.to_bytes(3, "big")
    return bytes(out)


def main():
    src, dst = sys.argv[1], sys.argv[2]
    words, syms = assemble(src)
    if "end_int" in syms and syms["end_int"] > 0x200:       # part en P interne (512 words)
        sys.exit(f"{src} : end_int = ${syms['end_int']:x} : la part interne exceeds P:$1FF")
    data = binary(words)
    open(dst, "wb").write(data)
    name = os.path.splitext(os.path.basename(dst))[0].upper()
    wctext = open(src).read()
    exports = re.findall(r"^;EXPORT\s+(\w+)", wctext, re.M)
    boot = None
    if all(m == "P" for m, _, _ in words):
        bas = [(a, v) for _, a, v in words if a < 512]
        haut = sorted((a, v) for _, a, v in words if a >= 512)
        p = [0] * (max(a for a, _ in bas) + 1)
        for a, v in bas:
            p[a] = v
        if haut and re.search(r"^;BOOT_RELOCATE", wctext, re.M):
            if (len(p) != syms["ld_src"] or [a for a, _ in haut] != list(range(haut[0][0], haut[-1][0] + 1))
                    or len(haut) != syms["ld_end"] - syms["ld_start"] or len(haut) != syms.get("LD_N", len(haut))):
                sys.exit(f"{src} : chargeur mal place (ld_src, ld_start, ld_end, LD_N)")
            p += [v for _, v in haut]
        if not haut or re.search(r"^;BOOT_RELOCATE", wctext, re.M):
            boot = b"".join(v.to_bytes(3, "big") for v in p)
            open(os.path.splitext(dst)[0] + ".boot", "wb").write(boot)
    with open(os.path.splitext(dst)[0] + "_dsp.i", "w") as f:
        f.write(f"; genere par tools-py/dsp.py depuis {os.path.basename(src)} - ne step modifier\n")
        f.write(f"DSP_{name}_WORDS\tequ\t{len(data) // 3}\n")
        f.write(f"DSP_{name}_FIN_P\tequ\t${max([a + 1 for m, a, _ in words if m == 'P'] or [0]):x}\n")
        if boot:
            f.write(f"DSP_{name}_BOOT_WORDS\tequ\t{len(boot) // 3}\n")
        for s in exports:
            f.write(f"DSP_{name}_{s.upper()}\tequ\t${syms[s]:x}\n")


if __name__ == "__main__":
    main()
