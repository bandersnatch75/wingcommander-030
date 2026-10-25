#!/usr/bin/env python3
# Profil des acces memoire du vol en 68030 (Unicorn, le meme binaire que aff68.py) : par routine,
# mots de 16 bits lus et ecrits par tour (bus de la ST-RAM du Falcon : un acces de 4 octets = 2
# mots), et instructions executees. Sur le vrai Falcon, chaque mot coute ~15 cycles (bus 16 bits,
# vol de bus du Videl en true color : mesure 2026-10-24), les instructions presque rien : ce profil
# predit le vrai 030 mieux que celui de Hatari.
#   memprof68.py [ADVERSAIRE [TOURS [SAUT]]] (SAUT=n : une image sur n tours ; defaut 1)
# DEFS=A,B : symboles definis pour l'assemblage (variantes, ex. SCORE_ECRAN).
# CACHE=1 : cache de donnees du 68030 modelise (256 octets, 16 lignes de 16 octets, correspondance
# directe, un bit de validite par mot long, ecriture immediate avec allocation : CACR $3111 du
# TOS 4.04) ; une lecture trouvee dans le cache ne coute rien, toute ecriture va sur le bus.
# Avec le cache, cout estime = 12,4 cycles par mot + 4,9 par instruction : ajuste sur le vrai 030
# (kit du 2026-10-25 00:43, 8 placements : 54,0 ms par tour dessine, 17,16 sans image) ; les
# routines sont alors classees par ce cout. MANQUES=n : les n mots longs les plus souvent lus hors du
# cache (variable la plus proche) : conflits a eviter en placant les variables. Avec le cache, cout
# PLACEMENTS=n (defaut 8) : le cache est simule pour n placements relatifs tires au hasard du
# binaire, du DGROUP, de la pile et des tampons (decalages modulo 256 : sur le Falcon ils dependent de
# l'adresse de chargement et des allocations) ; les mots comptes sont la moyenne : un changement
# n'est plus juge sur un conflit de cache propre au placement du banc d'essai.
# Cout aussi par affichage (crochet aff_crochet_r, sous-routines comprises) et pour la logique ;
# SOUS=r1,r2... : de meme pour ces routines (cout compte a la plus interieure).
# Les tours de l'etape (lancement) ne sont pas comptes. Ecran true color factice (aff_tc) : la
# recopie de la vue prend le chemin direct, comme VOL.PRG.
import bisect
import os
import random
import struct
import sys
from collections import Counter
from pathlib import Path

from unicorn import UC_HOOK_CODE, UC_HOOK_MEM_READ, UC_HOOK_MEM_WRITE
from unicorn.m68k_const import UC_M68K_REG_A7, UC_M68K_REG_D0, UC_M68K_REG_PC

sys.path.insert(0, str(Path(__file__).parent))
import aff68  # noqa: E402
import etat68  # noqa: E402
import etat_depart  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import monde  # noqa: E402
import test_ia68  # noqa: E402
import vol  # noqa: E402


CW, CI = 12.4, 4.9                                         # cycles par mot, par instruction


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
    grp, gpile = Counter(), []                           # cout par affichage : (nom, sp d'entree)
    sous = {noms[r]: r for r in os.environ.get("SOUS", "").split(",") if r}
    actif = [False]

    def routine(pc):
        k = bisect.bisect_right(adrs, pc) - 1
        return nms[k] if k >= 0 else "?"

    cache = os.environ.get("CACHE") == "1"
    long_entier = os.environ.get("LONG") == "1"            # LONG=1 : un manque lit le mot long entier
    manques = Counter()
    hasard = random.Random(7)
    zones = (aff68.DGROUP, 0xF0000, 0x110000)              # (code, DGROUP, pile, le reste)

    class Cache:
        def __init__(self, decal):
            self.etiq, self.valide, self.decal = [-1] * 16, [0] * 16, decal

        def mots(self, genre, ad, taille, compter):
            z = 2 if zones[1] <= ad < zones[2] else 0 if ad < zones[0] else 1 \
                if ad < aff68.DGROUP + 0x10000 else 3
            d = self.decal[z]
            mots = 0
            a, fin = ad, ad + taille
            while a < fin:
                ml = a & ~3
                n = min(fin, ml + 4) - a
                mp = ml + d
                ligne, et, bit = (mp >> 4) & 15, mp >> 8, 1 << ((mp >> 2) & 3)
                if genre == 16:
                    if not (self.etiq[ligne] == et and self.valide[ligne] & bit):
                        mots += 2 if long_entier else (n + 1) // 2
                        if compter:
                            manques[ml] += 1
                        if self.etiq[ligne] != et:
                            self.etiq[ligne], self.valide[ligne] = et, 0
                        self.valide[ligne] |= bit
                else:
                    mots += (n + 1) // 2
                    if self.etiq[ligne] == et or (n == 4 and a == ml):
                        if self.etiq[ligne] != et:
                            self.etiq[ligne], self.valide[ligne] = et, 0
                        if n == 4 or self.valide[ligne] & bit:
                            self.valide[ligne] |= bit
                a += n
            return mots

    nplac = int(os.environ.get("PLACEMENTS", "8"))
    caches = [Cache((0, 0, 0, 0))] + [Cache(tuple(4 * hasard.randrange(64) for _ in range(4)))
                                      for _ in range(nplac - 1)]

    def dans_cache(genre, ad, taille):
        # mots de 16 bits qui vont sur le bus pour cet acces (moyenne des placements)
        if not cache:
            return (taille + 1) // 2
        return sum(c.mots(genre, ad, taille, i == 0) for i, c in enumerate(caches)) / len(caches)

    def acces(mu, genre, ad, taille, v, _):
        if actif[0]:
            r = routine(mu.reg_read(UC_M68K_REG_PC))
            w = dans_cache(genre, ad, taille)
            (lect if genre == 16 else ecr)[r] += w     # (UC_MEM_READ = 16)
            grp[gpile[-1][0] if gpile else "logique"] += CW * w

    def instr(mu, ad, taille, _):
        if actif[0]:
            ins[routine(ad)] += 1
            if gpile and mu.reg_read(UC_M68K_REG_A7) > gpile[-1][1]:
                gpile.pop()
            if ad == noms["aff_crochet_r"]:
                gpile.append((f"aff {mu.reg_read(UC_M68K_REG_D0) & 0xFFFF:04X}", mu.reg_read(UC_M68K_REG_A7)))
            elif ad in sous:
                gpile.append((sous[ad], mu.reg_read(UC_M68K_REG_A7)))
            grp[gpile[-1][0] if gpile else "logique"] += CI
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
    I = sum(ins.values())
    print(f"{n} tours (une image sur {saut}) : {T / n:.0f} mots par tour "
          f"(~{T / n * 15 / 16000:.1f} ms a 15 cycles le mot, 16 MHz), {I / n:.0f} instructions")
    cout = Counter({r: CW * tot[r] + CI * ins[r] for r in set(tot) | set(ins)}) if cache else tot
    if cache:
        print(f"cout estime : {(CW * T + CI * I) / n / 16000:.1f} ms par tour")
    print(f"{'routine':18s} {'mots/tour':>9s} {'lus':>7s} {'ecrits':>7s} {'%':>5s} {'instr':>7s} {'ms':>6s}")
    if cache:
        print("par affichage (ms par tour) : " + ", ".join(
            f"{g} {v / n / 16000:.2f}" for g, v in grp.most_common(30)))
    nm = int(os.environ.get("MANQUES", "0"))
    tout = sorted(syms)
    for ad, v in manques.most_common(nm):
        k = bisect.bisect_right([a for a, _ in tout], ad) - 1
        print(f"  manque ${ad:06X} ({tout[k][1]}+{ad - tout[k][0]}, ligne {(ad >> 4) & 15}) {v / n:6.1f} par tour")
    C = sum(cout.values())
    for r, v in cout.most_common(40):
        print(f"{r:18s} {tot[r] / n:9.0f} {lect[r] / n:7.0f} {ecr[r] / n:7.0f} {100 * v / C:5.1f} {ins[r] / n:7.0f}"
              f" {(CW * tot[r] + CI * ins[r]) / n / 16000:6.2f}")


if __name__ == "__main__":
    main()
