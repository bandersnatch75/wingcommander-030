#!/usr/bin/env python3
# Resout un call lointain de WC.EXE (seg:off) to l'offset fname de la function appelee :
# image residente (seg*16 + off + 0x1200) ou stub d'overlay (seg du stub, 0x20 + 5 k -> entree k).
# Dans le code d'un overlay, un segment multiple de 8 et inferieur a 178*8 est un indice inside la
# table des segments de VROOMM (fname 0x11840, 8 raw par entree : segment, ...) : 0x10 ->
# entree 2 -> segment 0x5ea (verifie : 0:3676 = decalage 32 bits du runtime).
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from overlays import overlays

TABLE_SEG, NSEG = 0x11840, 178


def resolve(ovs, seg, off, d=None, in_overlay=False):
    if in_overlay and d is not None and seg % 8 == 0 and seg < NSEG * 8:
        seg = int.from_bytes(d[TABLE_SEG + seg:TABLE_SEG + seg + 2], "little")
    for o in ovs:
        if o["seg"] == seg and off >= 0x20 and (off - 0x20) % 5 == 0:
            k = (off - 0x20) // 5
            if k < len(o["entrees"]):
                return o["fname"] + o["entrees"][k], f"ovl {seg:04x}"
    return seg * 16 + off + 0x1200, "resident"

if __name__ == "__main__":
    from capstone import Cs, CS_ARCH_X86, CS_MODE_16
    d = open("orig/gog/WC.EXE", "rb").read()
    ovs = overlays(d)
    from overlays import find
    a, n = int(sys.argv[1], 0), int(sys.argv[2], 0)
    ov = find(ovs, a) is not None
    for i in Cs(CS_ARCH_X86, CS_MODE_16).disasm(d[a:a + n], a):
        s = f"{i.address:06x}  {i.mnemonic} {i.op_str}"
        if i.mnemonic == "lcall" and "," in i.op_str and "[" not in i.op_str:
            seg, off = (int(x, 0) for x in i.op_str.split(","))
            f, w = resolve(ovs, seg, off, d, ov)
            s += f"    -> {f:06x} ({w})"
        print(s)
