#!/usr/bin/env python3
# Regroupe un profil sauve par Hatari ("profile save", programme charge avec "symbols prg") par
# routine : part des cycles, instructions, cycles par instruction, defauts du cache d'instructions.
# Usage : profil_symboles.py profil.txt [N]   (scripts/profil.sh le fait)
import re
import sys
from collections import Counter

n = int(sys.argv[2]) if len(sys.argv) > 2 else 25
cyc, ins, mis = Counter(), Counter(), Counter()
nom, total = '?', 0
for l in open(sys.argv[1]):
    l = l.rstrip()
    if re.match(r'^[A-Za-z_.][\w.]*:$', l):
        nom = l[:-1]
        continue
    m = re.match(r'^\$?([0-9A-Fa-f]+) .*% \(([^)]*)\)$', l)
    if not m:
        continue
    a = int(m.group(1), 16)
    c = [int(v) for v in m.group(2).split(',')]
    k = 'ROM TOS' if a >= 0xe00000 else nom
    ins[k] += c[0]; cyc[k] += c[1]; mis[k] += c[2]; total += c[1]
print(f'{"routine":22s} {"cycles":>7s} {"instr.":>11s} {"cycl/instr":>10s} {"defauts cache":>13s}')
for k, c in cyc.most_common(n):
    print(f'{k:22s} {100 * c / total:6.1f}% {ins[k]:11d} {c / max(ins[k], 1):10.2f} {mis[k]:13d}')
