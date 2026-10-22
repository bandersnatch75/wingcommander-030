#!/usr/bin/env python3
# Verifie les fonctions de l'IA modelisees (ia.py) contre l'original, sur des pas reels du combat
# du TrainSim (banc.py) : a l'entree de chaque fonction, DGROUP et les arguments ; au retour,
# DGROUP et la valeur rendue ; le modele rejoue l'appel sur la copie : DGROUP entier (hors pile)
# et valeur rendue identiques attendus.
# Usage : verif_ia.py [salthi|dralthi|krant|gratha] [PAS [GRAINE]] [FONCTION...]   (offsets en
# hexa ; defaut : toutes)
import random
import struct
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import banc
import ia
import test_vol
from overlays import overlays
from unicorn import UC_HOOK_CODE

EXE = test_vol.EXE
OVS = overlays(EXE)

# offset -> (modele, nombre d'arguments, valeur rendue : 0 aucune, 16 ax, 32 dx:ax)
FONCTIONS = {
    0x27DE1: (ia.F_27de1, 2, 16), 0x27E1D: (ia.F_27e1d, 2, 16), 0x27E41: (ia.F_27e41, 2, 0),
    0x27EAD: (ia.F_27ead, 2, 0), 0x44DF8: (ia.F_44df8, 2, 16), 0x44E25: (ia.F_44e25, 2, 0),
    0x44E3F: (ia.F_44e3f, 1, 0), 0x4588F: (ia.F_4588f, 2, 0), 0x2D1C9: (ia.F_2d1c9, 1, 0),
    0x44E62: (ia.F_44e62, 2, 0), 0x44F12: (ia.F_44f12, 2, 16), 0x450F5: (ia.F_450f5, 2, 16),
    0x45162: (ia.F_45162, 1, 16), 0x45353: (ia.F_45353, 1, 16), 0x2D09B: (ia.F_2d09b, 2, 0),
    0x2D124: (ia.F_2d124, 2, 0), 0x2D1ED: (ia.F_2d1ed, 1, 16),
    0x4596C: (ia.F_4596c, 1, 0), 0x458E1: (ia.F_458e1, 1, 0), 0x44EB2: (ia.F_44eb2, 1, 0),
    0x44EE4: (ia.F_44ee4, 1, 16), 0x45440: (ia.F_45440, 1, 16), 0x43ED8: (ia.F_43ed8, 2, 0),
    0x43BC7: (ia.F_43bc7, 4, 0), 0x43AF5: (ia.F_43af5, 3, 0), 0x2F80D: (ia.F_2f80d, 2, 0),
    0x43CB3: (ia.F_43cb3, 1, 0), 0x43DB7: (ia.F_43db7, 1, 16), 0x43E01: (ia.F_43e01, 1, 16),
    0x4646E: (ia.F_4646e, 1, 16), 0x46435: (ia.F_46435, 5, 16), 0x45841: (ia.F_45841, 2, 0),
    0x457FA: (ia.F_457fa, 2, 0), 0x457A6: (ia.F_457a6, 2, 0), 0x45589: (ia.F_45589, 1, 16),
    0x451DD: (ia.F_451dd, 1, 16), 0x45F97: (ia.F_45f97, 1, 16), 0x2F637: (ia.F_2f637, 2, 16),
    0x45AFA: (ia.F_45afa, 2, 16), 0x45CB9: (ia.F_45cb9, 2, 16), 0x45A56: (ia.F_45a56, 2, 16),
    0x4546B: (ia.F_4546b, 2, 16), 0x45500: (ia.F_45500, 1, 16), 0x46388: (ia.F_46388, 1, 16),
    0x43E60: (ia.F_43e60, 1, 0), 0x42069: (ia.F_42069, 1, 16), 0x420B3: (ia.F_420b3, 1, 16),
    0x44541: (ia.F_44541, 1, 16), 0x44565: (ia.F_44565, 1, 16), 0x44740: (ia.F_44740, 2, 16),
    0x447F2: (ia.F_447f2, 2, 16), 0x44596: (ia.F_44596, 2, 16), 0x44859: (ia.F_44859, 2, 0),
    0x448ED: (ia.F_448ed, 2, 0), 0x444C9: (ia.F_444c9, 1, 0), 0x449D4: (ia.F_449d4, 1, 0),
}
# ecrits par les interruptions pendant l'appel : pilote de musique, compteurs a 60 Hz
HORS = ((0x7700, 0x7A00), (0x84B0, 0x84D0), (0xD400, 0xD500))   # (+ etat des sons)
LONGS = {0x2D09B: (1,), 0x2D124: (1,)}   # arguments 32 bits (indices des arguments longs)


# ecran "SELECT ENEMY" du TrainSim
ENNEMIS = {"salthi": (72, 45), "dralthi": (72, 88), "krant": (248, 45), "gratha": (248, 88)}


def adresse(b, off):
    if off < 0x20BC0:
        return b.base * 16 + off - 0x1200
    for o in OVS:
        if o["fichier"] <= off < o["fichier"] + o["taille"]:
            return test_vol.charge(b, o["fichier"]) + off - o["fichier"]
    raise ValueError(hex(off))


def main():
    a = sys.argv[1:]
    ennemi = "salthi"
    if a and a[0] in ENNEMIS:
        ennemi = a.pop(0)
    npas = int(a[0]) if a else 400
    graine = int(a[1]) if len(a) > 1 else 1
    choix = [int(x, 16) for x in a[2:]] or list(FONCTIONS)
    b = banc.Banc()
    script = (banc.RACINE / "tools-py/wc/scripts/simulateur.txt").read_text()
    b.jouer(script.replace("clic 72 45", "clic %d %d" % ENNEMIS[ennemi]))
    ds = (b.base + banc.DGROUP) * 16
    stats = {off: [0, 0, None] for off in choix}
    attente = {}
    hooks = {}

    def entree(off):
        modele, nargs, rendu = FONCTIONS[off]
        attendu = EXE[off:off + 8]

        def f(mu, adr, taille, _):
            if bytes(mu.mem_read(adr, 8)) != attendu:
                return
            sp = b.r('sp')
            mots = struct.unpack("<HH" + "h" * (nargs + len(LONGS.get(off, ()))),
                                 mu.mem_read(b.r('ss') * 16 + sp, 4 + 2 * (nargs + len(LONGS.get(off, ())))))
            ip, cs, brut = mots[0], mots[1], list(mots[2:])
            args, k = [], 0
            for n in range(nargs):
                if n in LONGS.get(off, ()):
                    args.append(ia.s32((brut[k] & 0xFFFF) | (brut[k + 1] << 16)))
                    k += 2
                else:
                    args.append(brut[k])
                    k += 1
            ret = cs * 16 + ip
            attente.setdefault((ret, (sp + 4) & 0xFFFF), []).append(
                (off, args, bytes(mu.mem_read(ds, 0x10000)), sp))
            if ret not in hooks:
                hooks[ret] = mu.hook_add(UC_HOOK_CODE, retour, None, ret, ret)
        return f

    def retour(mu, adr, taille, _):
        cle = (adr, b.r('sp'))
        if cle not in attente or not attente[cle]:
            return
        off, args, avant, sp = attente[cle].pop()
        apres = bytes(mu.mem_read(ds, 0x10000))
        modele, nargs, rendu = FONCTIONS[off]
        m = ia.Mem(avant, test_vol.TABLES)
        try:
            r = modele(m, *args)
        except ia.NonModelise as e:
            nm = stats.setdefault(("non modelise", str(e)), [0, 0, None])
            nm[0] += 1
            return
        limite = (sp - 0x1000) & 0xFFFF
        diff = [x for x in range(limite) if m.d[x] != apres[x] and not any(d <= x < f for d, f in HORS)]
        ok = not diff
        if rendu:
            obtenu = b.r('ax') if rendu == 16 else (b.r('dx') << 16) | b.r('ax')
            ok = ok and ((r or 0) & (0xFFFF if rendu == 16 else 0xFFFFFFFF)) == obtenu
        s = stats[off]
        s[0] += 1
        if not ok:
            s[1] += 1
            if s[2] is None:
                s[2] = (b.pas, args, [hex(x) for x in diff[:12]],
                        [(hex(x), avant[x], apres[x], m.d[x]) for x in diff[:6]],
                        (r, b.r('ax'), b.r('dx')) if rendu else None)
    for off in choix:
        adr = adresse(b, off)
        b.mu.hook_add(UC_HOOK_CODE, entree(off), None, adr, adr)
    rnd = random.Random(graine)
    p0, t0 = b.pas, b.ticks
    touches = ["haut", "bas", "gauche", "droite", "+", "-", "tab"]
    while b.pas < p0 + npas and b.ticks < t0 + 8 * npas and b.fini is None:
        if b.ticks % 20 == 0:
            b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        if b.ticks % 41 == 0:
            b.appuyer(rnd.choice(touches), rnd.randint(4, 30))
        b.tick()
    print(f"{b.pas - p0} pas")
    for off, (n, faux, ex) in stats.items():
        if isinstance(off, tuple):
            print(f"  {off[0]} : {off[1]} ({n} appels)")
            continue
        print(f"  {off:06x} {FONCTIONS[off][0].__name__:10s} {n:6d} appels, {faux} ecart(s)"
              + (f"\n     ex. {ex}" if ex else ""))


if __name__ == "__main__":
    main()
