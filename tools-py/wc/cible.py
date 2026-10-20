#!/usr/bin/env python3
# Resout un appel lointain de WC.EXE (seg:off) vers l'offset fichier de la fonction appelee :
# image residente (seg*16 + off + 0x1200) ou talon d'overlay (seg du talon, 0x20 + 5 k -> entree k).
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from overlays import overlays

def resoudre(ovs, seg, off):
    for o in ovs:
        if o["seg"] == seg and off >= 0x20 and (off - 0x20) % 5 == 0:
            k = (off - 0x20) // 5
            if k < len(o["entrees"]):
                return o["fichier"] + o["entrees"][k], f"ovl {seg:04x}"
    return seg * 16 + off + 0x1200, "resident"

if __name__ == "__main__":
    from capstone import Cs, CS_ARCH_X86, CS_MODE_16
    d = open("orig/gog/WC.EXE", "rb").read()
    ovs = overlays(d)
    a, n = int(sys.argv[1], 0), int(sys.argv[2], 0)
    for i in Cs(CS_ARCH_X86, CS_MODE_16).disasm(d[a:a + n], a):
        s = f"{i.address:06x}  {i.mnemonic} {i.op_str}"
        if i.mnemonic == "lcall" and "," in i.op_str and "[" not in i.op_str:
            seg, off = (int(x, 0) for x in i.op_str.split(","))
            f, w = resoudre(ovs, seg, off)
            s += f"    -> {f:06x} ({w})"
        print(s)
