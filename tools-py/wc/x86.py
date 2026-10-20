#!/usr/bin/env python3
# Desassemblage x86 16 bits d'une zone d'un fichier (capstone), pour l'analyse de WC.EXE.
# Usage : x86.py FICHIER DEBUT LONGUEUR   (offsets dans le fichier ; pour WC.EXE l'image du
# programme commence a 0x1200 : adresse = offset - 0x1200)
import sys
from capstone import Cs, CS_ARCH_X86, CS_MODE_16
f, debut, n = sys.argv[1], int(sys.argv[2], 0), int(sys.argv[3], 0)
d = open(f, "rb").read()[debut:debut + n]
for i in Cs(CS_ARCH_X86, CS_MODE_16).disasm(d, debut):
    print(f"{i.address:06x}  {i.bytes.hex():16s} {i.mnemonic} {i.op_str}")
