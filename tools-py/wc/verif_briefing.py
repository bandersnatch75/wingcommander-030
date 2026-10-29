#!/usr/bin/env python3
# Verifie le sous-titre du briefing (briefing.sous_titre) contre l'original : le banc joue le
# parcours de la campagne (scripts/campagne.txt) jusqu'au briefing ; a chaque nouveau sous-titre a
# l'ecran (lignes 160-199), le modele dessine la replique suivante sur une copie de la memoire de
# l'original (memes codes $C, $T, $D... ; police 0 retrouvee dans sa memoire) ; zone du sous-titre
# identique attendue (les scenes ne sont pas modelisees : seule la couleur du texte est comparee).
# Usage : verif_briefing.py [-d] [SERIE NUMERO]   (defaut : 1 0, Enyo 1) ; -d : le debriefing du
# commandant (0x35cf8) : vol de la campagne, joueur place devant le porte-avions (verif_ia -l),
# appontage, debriefing au hangar, puis les repliques du debriefing dans l'ordre que donnent leurs
# conditions (briefing.suite, calcule sur la memoire de l'original au premier sous-titre).
import hashlib
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import banc  # noqa: E402
import briefing  # noqa: E402
import pc  # noqa: E402
import verif_ia  # noqa: E402


def main():
    a = sys.argv[1:]
    debrief = a[:1] == ["-d"]
    a = a[1:] if debrief else a
    serie, numero = (int(x) for x in a[:2]) if len(a) > 1 else (1, 0)
    reps = briefing.repliques(serie, numero, briefing.DEBRIEFING if debrief else briefing.BRIEFING)
    import mission
    police = mission.bloc("FONTS.FNT", 0)[:64]
    lignes = (banc.RACINE / "tools-py/wc/scripts/campagne.txt").read_text().splitlines()
    k = [i for i, l in enumerate(lignes) if "clic 300 50" in l][0]
    b = banc.Banc()
    b.jouer("\n".join(lignes if debrief else lignes[:k + 1]))
    ds = b.base + banc.DGROUP
    suite = None
    if debrief:                          # (appontage, puis le debriefing du hangar : 2 000 ticks)
        for _ in range(60):
            b.tick()
        verif_ia.placer_appontage(b, ds * 16)
        t1 = b.ticks
        while b.ticks < t1 + 1900:
            b.tick()
    t0, der, i, ok, vus = b.ticks, None, 0, 0, []
    while b.ticks < t0 + 7000 and (suite is None or i < len(suite)) and i < len(reps) and reps[i][0] != briefing.FIN:
        b.tick()
        if b.ticks % 5:
            continue
        z = bytes(b.mu.mem_read(0xA0000 + 320 * 160, 320 * 40))
        h = hashlib.md5(z).hexdigest()
        if h == der or not any(z):
            der = h
            continue
        der = h
        ram = bytes(b.mu.mem_read(0, 0x100000))
        a = ram.find(police)                 # (police 0 chargee par le briefing, hors de 9EB4)
        assert a > 0, "police 0 absente de la memoire"
        p_police = ((a >> 4) << 16) | (a & 15)
        o = np.frombuffer(z, np.uint8).reshape(40, 320)
        if debrief and suite is None:        # (ordre des repliques : conditions sur cette memoire)
            m = pc.MemPC(bytearray(ram), ds)
            m.t = verif_ia.test_vol.TABLES
            suite = briefing.suite(m, reps)
            print("  suite :", suite)
        meilleur = None
        cands = (i, i + 1) if suite is None else [suite[x] for x in (i, i + 1) if x < len(suite)]
        for j in cands:                      # (la replique suivante, ou une sautee without texte)
            if j >= len(reps) or reps[j][0] == briefing.FIN:
                continue
            m = pc.MemPC(bytearray(ram), ds)
            m.t = verif_ia.test_vol.TABLES
            m.sl(0x9EB4, p_police)
            briefing.sous_titre(m, reps[j])
            e = np.frombuffer(bytes(m.ram[0xA0000 + 320 * 160:0xA0000 + 320 * 200]), np.uint8).reshape(40, 320)
            coul = m.w(briefing.COULEURS + 2 * reps[j][1])
            d = int(((e == coul) != (o == coul)).sum())
            if meilleur is None or d < meilleur[0]:
                meilleur = (d, j)
        d, j = meilleur
        vus.append((b.ticks - t0, j, d))
        if d == 0:
            ok += 1
            i = (j if suite is None else suite.index(j)) + 1
        print(f"  tick {b.ticks - t0:5d} : replique {j:2d} ({reps[j][4][:40]!r}) : {d} pixels d'ecart")
    n = len(suite) if suite is not None else sum(1 for r in reps if r[0] != briefing.FIN)
    print(f"{ok} sous-titres sur {n} identiques a l'original")
    return 0 if ok == n else 1


if __name__ == "__main__":
    sys.exit(main())
