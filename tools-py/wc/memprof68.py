#!/usr/bin/env python3
# Profil des acces memoire du vol en 68030 (Unicorn, le meme binaire que aff68.py) : par routine,
# mots de 16 bits lus et ecrits par tour (bus de la ST-RAM du Falcon : un acces de 4 octets = 2
# mots), et instructions executees. Sur le vrai Falcon, chaque mot coute ~15 cycles (bus 16 bits,
# vol de bus du Videl en true color : mesure 2026-10-24), les instructions presque rien : ce profil
# predit le vrai 030 mieux que celui de Hatari.
#   memprof68.py [ADVERSAIRE [TOURS [SAUT]]] (SAUT=n : une image sur n tours ; defaut 1)
# Les tours de l'etape (lancement) ne sont pas comptes. Ecran true color factice (aff_tc) : la
# recopie de la vue prend le chemin direct, comme VOL.PRG.
import bisect
import random
import struct
import sys
from collections import Counter
from pathlib import Path

from unicorn import UC_HOOK_CODE, UC_HOOK_MEM_READ, UC_HOOK_MEM_WRITE
from unicorn.m68k_const import UC_M68K_REG_PC

sys.path.insert(0, str(Path(__file__).parent))
import aff68  # noqa: E402
import etat68  # noqa: E402
import etat_depart  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import monde  # noqa: E402
import test_ia68  # noqa: E402
import vol  # noqa: E402


def main():
    a = sys.argv[1:]
    adv = int(a[0]) if a else 0
    tours = int(a[1]) if len(a) > 1 else 100
    saut = int(a[2]) if len(a) > 2 else 1
    exe = (aff68.RACINE / "orig/gog/WC.EXE").read_bytes()
    m = monde.Monde(etat_depart.etat_falcon(exe, adv), vol.Tables.depuis_exe(exe))
    u = aff68.Aff68(etat68.convertir(bytes(m.d[:0x10000])))
    syms = aff68.symboles()
    noms = {n: ad for ad, n in syms}
    adrs = [ad for ad, n in syms if "." not in n]
    nms = [n for ad, n in syms if "." not in n]
    u.mu.mem_write(0x600000, bytes(128000))              # ecran true color factice
    u.mu.mem_write(noms["aff_tc"], struct.pack(">L", 0x600000))
    u.mu.mem_write(noms["aff_tc_pal"], struct.pack(">L", 0x700000))
    lect, ecr, ins = Counter(), Counter(), Counter()
    actif = [False]

    def routine(pc):
        k = bisect.bisect_right(adrs, pc) - 1
        return nms[k] if k >= 0 else "?"

    def acces(mu, genre, ad, taille, v, _):
        if actif[0]:
            r = routine(mu.reg_read(UC_M68K_REG_PC))
            mots = (taille + 1) // 2
            (lect if genre == 16 else ecr)[r] += mots     # (UC_MEM_READ = 16)

    def instr(mu, ad, taille, _):
        if actif[0]:
            ins[routine(ad)] += 1
    u.mu.hook_add(UC_HOOK_MEM_READ, acces)
    u.mu.hook_add(UC_HOOK_MEM_WRITE, acces)
    u.mu.hook_add(UC_HOOK_CODE, instr)
    monde.init_ecran(m)
    m.si_6e29 = m.w(0x8501) & 0xFFFF
    u.appel("init")
    mission.F_etape_trainsim(m)
    u.appel("etape")
    script = test_ia68.script_entrees(random.Random(1), tours)
    n = 0
    for t in range(tours):
        m.sauter = t % saut != saut - 1
        u.mu.mem_write(u.adr["aff_sauter"], bytes([1 if m.sauter else 0]))
        m.tour(script[t])
        r = ia.tour_de_boucle(m)
        actif[0] = True
        u.appel("tour", test_ia68.coder_script([script[t]]))
        actif[0] = False
        n += 1
        if r:
            break
    tot = Counter()
    for c in (lect, ecr):
        tot.update(c)
    T = sum(tot.values())
    print(f"{n} tours (une image sur {saut}) : {T / n:.0f} mots par tour "
          f"(~{T / n * 15 / 16000:.1f} ms a 15 cycles le mot, 16 MHz), {sum(ins.values()) / n:.0f} instructions")
    print(f"{'routine':18s} {'mots/tour':>9s} {'lus':>7s} {'ecrits':>7s} {'%':>5s} {'instr':>7s}")
    for r, v in tot.most_common(35):
        print(f"{r:18s} {v / n:9.0f} {lect[r] / n:7.0f} {ecr[r] / n:7.0f} {100 * v / T:5.1f} {ins[r] / n:7.0f}")


if __name__ == "__main__":
    main()
