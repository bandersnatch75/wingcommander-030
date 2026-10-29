#!/usr/bin/env python3
# Execute le code original de mise a l'scale / rotation des images (SUPERTM.DRV de la copy du
# player, block 0 = VGA chunky, entree 0x15e9) inside un emulateur x86 16 bits (Unicorn), sur nos
# propres calls : reference exacte pour la reimplementation (docs/analysis.md, "Mise a l'scale").
#
# Appel (convention C, retour lointain) : f(desc, x, y, image_off, image_seg, index, angle,
# scale, flags). desc (near, inside DS) : segment du buffer, table des lines (offsets inside
# le buffer, lue par SS:BP), clip x0, y0, x1, y1. image : block "collection" (see images.py),
# index : number de l'image inside le block. scale : 0x100 = 1. angle : degres.
# Le recall cs:[0xc] (verrouillage d'une ressource : pointeur -> pointeur) est remplace par un
# stub qui rend le pointeur recu.
import struct
import sys
from pathlib import Path
import numpy as np
from unicorn import Uc, UC_ARCH_X86, UC_MODE_16, UC_HOOK_CODE
from unicorn.x86_const import (UC_X86_REG_CS, UC_X86_REG_DS, UC_X86_REG_ES, UC_X86_REG_SS,
                               UC_X86_REG_SP, UC_X86_REG_IP, UC_X86_REG_BP)

sys.path.insert(0, str(Path(__file__).parent))
from container import blocks

SEG_PILOT = 0x1000      # code du pilote
SEG_STUB = 0x3000       # stub du recall, address de retour
SEG_DATA = 0x4000     # DS = SS : descripteur, table des lines, stack
SEG_IMAGE = 0x5000       # block d'images (64 Ko au plus)
SEG_SCREEN = 0xA000       # buffer 320x200
L, H = 320, 200


class Pilot:
    def __init__(self, path_drv, block=0, recall=0xC):
        """recall : place du pointeur du recall de verrouillage (SUPERTM : cs:[0xC], TM : cs:[0x2E])."""
        self.code = blocks(Path(path_drv).read_bytes())[block][3]
        self.mu = Uc(UC_ARCH_X86, UC_MODE_16)
        self.mu.mem_map(0, 0x100000)
        self.mu.mem_write(SEG_PILOT * 16, self.code)
        # stub : push bp / mov bp,sp / mov ax,[bp+6] / mov dx,[bp+8] / pop bp / retf ; puis hlt
        stub = bytes.fromhex("55 8b ec 8b 46 06 8b 56 08 5d cb".replace(" ", "")) + b"\xf4"
        self.mu.mem_write(SEG_STUB * 16, stub)
        self.mu.mem_write(SEG_PILOT * 16 + recall, struct.pack("<HH", 0, SEG_STUB))
        self.over = SEG_STUB * 16 + len(stub) - 1      # hlt = address de retour
        # descripteur et table des lines
        self.desc = 0x100
        self.table = 0x200
        self.mu.mem_write(SEG_DATA * 16 + self.table, struct.pack(f"<{H}H", *[L * y for y in range(H)]))

    def draw(self, block_images, index, x, y, scale=0x100, angle=0, flag_bits=0,
                 clip=(0, 0, L - 1, H - 1), bg=0xFF, scrn=None, state=None, colour=None, tm=None):
        """state : value a mettre inside cs:[0x4aa] before l'call (indicateur de step secondaire de la
        rotation, kept d'un call a l'other par l'original) ; self.state : sa value after.
        colour : entree d'effacement ; tm : address d'une entree de TM.DRV (pilote construit avec
        recall=0x2E) : image without scale (0xe86) ou effacement de sound rectangle (0x17cc)."""
        mu = self.mu
        assert len(block_images) < 0x10000
        mu.mem_write(SEG_IMAGE * 16, bytes(block_images))
        mu.mem_write(SEG_SCREEN * 16, bytes([bg]) * (L * H) if scrn is None else
                     bytes(np.asarray(scrn, np.uint8)))
        mu.mem_write(SEG_DATA * 16 + self.desc,
                     struct.pack("<6H", SEG_SCREEN, self.table, *[c & 0xFFFF for c in clip]))
        mu.mem_write(SEG_PILOT * 16, b"\0\0")                  # cs:[0] : pilote free
        if state is not None:
            mu.mem_write(SEG_PILOT * 16 + 0x4AA, struct.pack("<H", state))
        args = [self.desc, x, y, 0, SEG_IMAGE, index, angle, scale, flag_bits]
        if colour is not None:             # entree 1 (0x1532) : effacement de la box
            args.append(colour)
        entree = 0x15E9 if colour is None else 0x1532
        if tm is not None:                  # pilote TM.DRV : (desc, x, y, image, index[, colour])
            entree = tm
            args = args[:6] + ([] if colour is None else [colour])
        sp = 0xFF00
        self._args = args
        stack = struct.pack("<HH", (self.over - SEG_STUB * 16), SEG_STUB) + \
            struct.pack(f"<{len(args)}H", *[a & 0xFFFF for a in args])
        sp -= len(stack)
        mu.mem_write(SEG_DATA * 16 + sp, stack)
        for r, v in ((UC_X86_REG_CS, SEG_PILOT), (UC_X86_REG_DS, SEG_DATA),
                     (UC_X86_REG_ES, SEG_DATA), (UC_X86_REG_SS, SEG_DATA),
                     (UC_X86_REG_SP, sp), (UC_X86_REG_BP, 0)):
            mu.reg_write(r, v)
        mu.emu_start(SEG_PILOT * 16 + entree, self.over, count=20_000_000)
        self.state = struct.unpack("<H", mu.mem_read(SEG_PILOT * 16 + 0x4AA, 2))[0]
        return np.frombuffer(mu.mem_read(SEG_SCREEN * 16, L * H), np.uint8).reshape(H, L).copy()


if __name__ == "__main__":
    # trial : la view 0 de SHIP.V04 a quelques scales -> sheet PNG
    from PIL import Image
    root = Path(__file__).resolve().parents[2]
    p = Pilot(root / "orig/gog/GAMEDAT/SUPERTM.DRV")
    b = blocks((root / "orig/gog/GAMEDAT/SHIP.V04").read_bytes())[0][3]
    output = []
    for e in (0x100, 0xC0, 0x80, 0x40, 0x180):
        output.append(p.draw(b, 0, 160, 100, scale=e))
    im = np.vstack(output)
    Image.fromarray(np.where(im == 0xFF, 40, im).astype(np.uint8)).save(sys.argv[1] if len(sys.argv) > 1 else "supertm.png")
    print("ok")
