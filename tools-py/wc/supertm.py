#!/usr/bin/env python3
# Execute le code original de mise a l'echelle / rotation des images (SUPERTM.DRV de la copie du
# joueur, bloc 0 = VGA chunky, entree 0x15e9) dans un emulateur x86 16 bits (Unicorn), sur nos
# propres appels : reference exacte pour la reimplementation (docs/analysis.md, "Mise a l'echelle").
#
# Appel (convention C, retour lointain) : f(desc, x, y, image_off, image_seg, index, angle,
# echelle, drapeaux). desc (proche, dans DS) : segment du tampon, table des lignes (offsets dans
# le tampon, lue par SS:BP), clip x0, y0, x1, y1. image : bloc "collection" (voir images.py),
# index : numero de l'image dans le bloc. echelle : 0x100 = 1. angle : degres.
# Le rappel cs:[0xc] (verrouillage d'une ressource : pointeur -> pointeur) est remplace par un
# talon qui rend le pointeur recu.
import struct
import sys
from pathlib import Path
import numpy as np
from unicorn import Uc, UC_ARCH_X86, UC_MODE_16, UC_HOOK_CODE
from unicorn.x86_const import (UC_X86_REG_CS, UC_X86_REG_DS, UC_X86_REG_ES, UC_X86_REG_SS,
                               UC_X86_REG_SP, UC_X86_REG_IP, UC_X86_REG_BP)

sys.path.insert(0, str(Path(__file__).parent))
from conteneur import blocs

SEG_PILOTE = 0x1000      # code du pilote
SEG_TALON = 0x3000       # talon du rappel, adresse de retour
SEG_DONNEES = 0x4000     # DS = SS : descripteur, table des lignes, pile
SEG_IMAGE = 0x5000       # bloc d'images (64 Ko au plus)
SEG_ECRAN = 0xA000       # tampon 320x200
L, H = 320, 200


class Pilote:
    def __init__(self, chemin_drv, bloc=0, rappel=0xC):
        """rappel : place du pointeur du rappel de verrouillage (SUPERTM : cs:[0xC], TM : cs:[0x2E])."""
        self.code = blocs(Path(chemin_drv).read_bytes())[bloc][3]
        self.mu = Uc(UC_ARCH_X86, UC_MODE_16)
        self.mu.mem_map(0, 0x100000)
        self.mu.mem_write(SEG_PILOTE * 16, self.code)
        # talon : push bp / mov bp,sp / mov ax,[bp+6] / mov dx,[bp+8] / pop bp / retf ; puis hlt
        talon = bytes.fromhex("55 8b ec 8b 46 06 8b 56 08 5d cb".replace(" ", "")) + b"\xf4"
        self.mu.mem_write(SEG_TALON * 16, talon)
        self.mu.mem_write(SEG_PILOTE * 16 + rappel, struct.pack("<HH", 0, SEG_TALON))
        self.fin = SEG_TALON * 16 + len(talon) - 1      # hlt = adresse de retour
        # descripteur et table des lignes
        self.desc = 0x100
        self.table = 0x200
        self.mu.mem_write(SEG_DONNEES * 16 + self.table, struct.pack(f"<{H}H", *[L * y for y in range(H)]))

    def dessiner(self, bloc_images, index, x, y, echelle=0x100, angle=0, drapeaux=0,
                 clip=(0, 0, L - 1, H - 1), fond=0xFF, ecran=None, etat=None, couleur=None, tm=None):
        """etat : valeur a mettre dans cs:[0x4aa] avant l'appel (indicateur de pas secondaire de la
        rotation, garde d'un appel a l'autre par l'original) ; self.etat : sa valeur apres.
        couleur : entree d'effacement ; tm : adresse d'une entree de TM.DRV (pilote construit avec
        rappel=0x2E) : image without echelle (0xe86) ou effacement de son rectangle (0x17cc)."""
        mu = self.mu
        assert len(bloc_images) < 0x10000
        mu.mem_write(SEG_IMAGE * 16, bytes(bloc_images))
        mu.mem_write(SEG_ECRAN * 16, bytes([fond]) * (L * H) if ecran is None else
                     bytes(np.asarray(ecran, np.uint8)))
        mu.mem_write(SEG_DONNEES * 16 + self.desc,
                     struct.pack("<6H", SEG_ECRAN, self.table, *[c & 0xFFFF for c in clip]))
        mu.mem_write(SEG_PILOTE * 16, b"\0\0")                  # cs:[0] : pilote libre
        if etat is not None:
            mu.mem_write(SEG_PILOTE * 16 + 0x4AA, struct.pack("<H", etat))
        args = [self.desc, x, y, 0, SEG_IMAGE, index, angle, echelle, drapeaux]
        if couleur is not None:             # entree 1 (0x1532) : effacement de la boite
            args.append(couleur)
        entree = 0x15E9 if couleur is None else 0x1532
        if tm is not None:                  # pilote TM.DRV : (desc, x, y, image, index[, couleur])
            entree = tm
            args = args[:6] + ([] if couleur is None else [couleur])
        sp = 0xFF00
        self._args = args
        pile = struct.pack("<HH", (self.fin - SEG_TALON * 16), SEG_TALON) + \
            struct.pack(f"<{len(args)}H", *[a & 0xFFFF for a in args])
        sp -= len(pile)
        mu.mem_write(SEG_DONNEES * 16 + sp, pile)
        for r, v in ((UC_X86_REG_CS, SEG_PILOTE), (UC_X86_REG_DS, SEG_DONNEES),
                     (UC_X86_REG_ES, SEG_DONNEES), (UC_X86_REG_SS, SEG_DONNEES),
                     (UC_X86_REG_SP, sp), (UC_X86_REG_BP, 0)):
            mu.reg_write(r, v)
        mu.emu_start(SEG_PILOTE * 16 + entree, self.fin, count=20_000_000)
        self.etat = struct.unpack("<H", mu.mem_read(SEG_PILOTE * 16 + 0x4AA, 2))[0]
        return np.frombuffer(mu.mem_read(SEG_ECRAN * 16, L * H), np.uint8).reshape(H, L).copy()


if __name__ == "__main__":
    # essai : la vue 0 de SHIP.V04 a quelques echelles -> planche PNG
    from PIL import Image
    racine = Path(__file__).resolve().parents[2]
    p = Pilote(racine / "orig/gog/GAMEDAT/SUPERTM.DRV")
    b = blocs((racine / "orig/gog/GAMEDAT/SHIP.V04").read_bytes())[0][3]
    sortie = []
    for e in (0x100, 0xC0, 0x80, 0x40, 0x180):
        sortie.append(p.dessiner(b, 0, 160, 100, echelle=e))
    im = np.vstack(sortie)
    Image.fromarray(np.where(im == 0xFF, 40, im).astype(np.uint8)).save(sys.argv[1] if len(sys.argv) > 1 else "supertm.png")
    print("ok")
