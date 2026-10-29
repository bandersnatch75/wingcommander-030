#!/usr/bin/env python3
# src/echelle.i (68030) execute dans Unicorn (68040, sur l'hote) et compare au modele echelle.py :
# des milliers de cas en quelques secondes, without Hatari (verification rapide pendant l'ecriture ;
# le test de reference reste scripts/echelle_test.sh, dans Hatari). La routine est assemblee en
# binaire brut (une seule section, a $1000) dans build/u68/.
#   echelle68.py [N [GRAINE [BPP [SMIN SMAX [DROITS]]]]] (echelles 8.8 de SMIN a SMAX - 1 ; DROITS = 1 :
#   angles 0, 90, 180, 270 aussi)
import os
import struct
import subprocess
import sys
from pathlib import Path
import numpy as np
from unicorn import Uc, UC_ARCH_M68K, UC_MODE_BIG_ENDIAN
from unicorn.m68k_const import UC_CPU_M68K_M68040, UC_M68K_REG_A0, UC_M68K_REG_A7

sys.path.insert(0, str(Path(__file__).parent))
import echelle
import test_echelle as T
from images import collection

RACINE = echelle._RACINE
DOSSIER = RACINE / "build/u68"
VARS = ["scl_x", "scl_y", "scl_s", "scl_angle", "scl_flags", "scl_clip", "scl_state", "scl_target",
        "scl_trig", "scl_palette", "scl_nboite"]
TRIG, PAL, IMG, CIBLE, PILE, RETOUR = 0x300000, 0x301000, 0x310000, 0x100000, 0x7FFFC, 0x900


def assembler(bpp):
    DOSSIER.mkdir(parents=True, exist_ok=True)
    src = os.environ.get("ECH_SRC", RACINE / "src/echelle.i")
    bss = []

    def sans_sections(f):           # une seule section, comme le .PRG : variables (bss) a la fin
        out, dans_bss = [], False
        for l in Path(f).read_text().splitlines():
            if l.startswith("\tsection"):
                dans_bss = "bss" in l
                continue
            if l.startswith("\tinclude\t"):
                out += sans_sections(RACINE / "src" / l.split('"')[1])
                continue
            (bss if dans_bss else out).append(l)
        return out
    corps = sans_sections(src)
    (DOSSIER / "echelle_u.i").write_text("\n".join(corps + ["\teven"] + bss))
    (DOSSIER / "echu.s").write_text(
        f"SCL_BPP\tequ\t{bpp}\nSCL_LINE\tequ\t{320 * bpp}\n\torg\t$1000\n\tdc.w\t$4ef9\n"
        f"\tdc.l\tscl_draw\n\tdc.l\t{','.join(VARS + ['scl_missing'])}\n"
        f"\tinclude\t\"echelle_u.i\"\n")
    subprocess.run([str(RACINE / "tools/bin/vasmm68k_mot"), "-m68030", "-Fbin", "-quiet", "-o",
                    str(DOSSIER / "echu.bin"), str(DOSSIER / "echu.s")], check=True)
    return (DOSSIER / "echu.bin").read_bytes()


class M68:
    def __init__(self, bpp=1):
        self.bpp = bpp
        code = assembler(bpp)
        self.mu = mu = Uc(UC_ARCH_M68K, UC_MODE_BIG_ENDIAN)
        mu.ctl_set_cpu_model(UC_CPU_M68K_M68040)
        mu.mem_map(0, 0x400000)
        mu.mem_write(0x1000, code)
        noms = VARS + ["scl_missing"]
        self.adr = dict(zip(noms, struct.unpack(f">{len(noms)}L", code[6:6 + 4 * len(noms)])))
        cos, sin = echelle.tables_trigo()
        mu.mem_write(TRIG, bytes(cos) + bytes(sin))
        mu.mem_write(PAL, b"".join(struct.pack(">H", i) for i in range(256)))   # palette identite
        for nom, v in (("scl_target", CIBLE), ("scl_trig", TRIG), ("scl_palette", PAL)):
            mu.mem_write(self.adr[nom], struct.pack(">L", v))
        mu.mem_write(RETOUR, b"\x4e\x71")

    def dessiner(self, img, x, y, s, angle, drap, clip, etat):
        mu, a = self.mu, self.adr
        mu.mem_write(IMG, img)
        mu.mem_write(CIBLE, (b"\xff" if self.bpp == 1 else b"\x00\xff") * 64000)
        for nom, v in (("scl_x", x), ("scl_y", y), ("scl_s", s), ("scl_angle", angle),
                       ("scl_flags", drap), ("scl_state", etat)):
            mu.mem_write(a[nom], struct.pack(">H", v & 0xFFFF))
        mu.mem_write(a["scl_clip"], struct.pack(">4H", *[c & 0xFFFF for c in clip]))
        mu.mem_write(PILE, struct.pack(">L", RETOUR))
        mu.reg_write(UC_M68K_REG_A0, IMG)
        mu.reg_write(UC_M68K_REG_A7, PILE)
        mu.emu_start(0x1000, RETOUR, count=50_000_000)
        im = np.frombuffer(bytes(mu.mem_read(CIBLE, 64000 * self.bpp)),
                           np.uint8 if self.bpp == 1 else ">u2").reshape(200, 320).astype(np.int32)
        self.manque = "scl_missing" in a and struct.unpack(">H", mu.mem_read(a["scl_missing"], 2))[0]
        return im, struct.unpack(">H", mu.mem_read(a["scl_state"], 2))[0]


def verifier(n=1000, graine=1, bpp=1, smin=2, smax=256, droits=0, montrer=5):
    m, cas, bls = M68(bpp), T.tirer(n, graine, smin, smax, droits), T.images()
    faux = manque = 0
    for k, c in enumerate(cas):
        b = bls[c["bloc"]][1]
        moi, e = m.dessiner(T.image_preparee(b, collection(b)[c["index"]]), c["x"], c["y"], c["s"],
                            c["angle"], c["drap"], c["clip"], c["etat"])
        if m.manque:                # (trace pas encore ecrit en 68030)
            manque += 1
            continue
        ref, er = T.attendu(c, bls)
        d = int((moi != ref).sum())
        if d or e != er:
            faux += 1
            if faux <= montrer:
                print(f"  cas {k} : {d} pixels, etat {e} (attendu {er}) ; {c}")
    print(f"{n} cas, {faux} avec un ecart" + (f", {manque} pas encore traites (agrandissement tourne en 8 bits)" if manque else ""))
    return faux


if __name__ == "__main__":
    a = [int(v) for v in sys.argv[1:]]
    sys.exit(1 if verifier(*a) else 0)
