#!/usr/bin/env python3
# Test des fonctions d'un objet de src/vol.i (rotations 0x2b155, mouvement 0x2b1e0, actionneur
# 0x2ceb6, consigne 0x2d09b / 0x2d124, postcombustion 0x2f80d) contre le modele (ia.py, vol.py),
# sur des etats tires de parties reelles du banc (les quatre adversaires, le joueur tirant) :
#   test_objet68.py etats [PAR_ADVERSAIRE] : capture -> build/data/etats_reels.npz (DGROUP)
#   test_objet68.py cas [GRAINE] : cas -> build/data/volo.bin (etats en ordre 68000 : jamais diffuse)
#   test_objet68.py comparer : emu/hd/VOLO.BIN (VOLO.PRG dans Hatari) contre le modele.
# Variantes : etat ou minuteur de l'objet forces (postcombustion, etats 3, 5, 6, 8) pour couvrir les
# branches rares. Lance par scripts/vol68_objet.sh.
import random
import struct
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import ia
import etat68
import test_vol

RACINE = Path(__file__).resolve().parents[2]
ETATS = RACINE / "build/data/etats_reels.npz"
CAS = RACINE / "build/data/volo.bin"
SORTIE = RACINE / "emu/hd/VOLO.BIN"
SANS = 0x7FFF
NOMS = {1: "rotations", 2: "mouvement", 3: "actionneur", 4: "consigne", 5: "consigne vers",
        6: "postcombustion", 7: "rotations, roulis force", 8: "mouvement, C364 force"}
# zones comparees (memes que src/volo.s) : adresse, pas par objet, octets
ZONES = [(0xA9C2, 12, 12), (0xCAE2, 12, 12), (0xAEB6, 12, 12), (0xB1B6, 12, 12), (0xB4B6, 12, 12),
         (0xCA56, 2, 2), (0xC68A, 2, 2), (0xBF42, 2, 2), (0xBD9A, 2, 2), (0xD1AC, 2, 2),
         (0xC6BE, 2, 2), (0xC378, 2, 2), (0xB8E2, 2, 2), (0xBE6C, 4, 4), (0xB9F6, 4, 4),
         (0xC458, 1, 1), (0x3BD0, 0, 4), (0x9152, 0, 4), (0xBB82, 0, 12), (0x3F4A, 0, 10)]
NOMS_ZONES = ["position", "vitesse", "droite", "haut", "avant", "etat", "minuteur", "tangage",
              "lacet", "roulis", "vise tangage", "vise lacet", "vise roulis", "energie",
              "consigne", "C458", "hasard", "son postcombustion", "acceleration joueur", "racine"]
TAILLE = sum(z[2] for z in ZONES)


def capturer(par_adv):
    import banc
    import verif_ia
    etats = []
    for nom, (x, y) in verif_ia.ENNEMIS.items():
        b = banc.Banc()
        b.jouer((banc.RACINE / "tools-py/wc/scripts/simulateur.txt").read_text()
                .replace("clic 72 45", "clic %d %d" % (x, y)))
        rnd = random.Random(len(etats) + 3)
        p0, t0, dernier = b.pas, b.ticks, None
        pas_capture = sorted(rnd.sample(range(20, 600), par_adv))
        while pas_capture and b.ticks < t0 + 8 * 700 and b.fini is None:
            d = b.dgroup()
            if b.pas - p0 >= pas_capture[0] and dernier != b.pas:
                etats.append(np.frombuffer(bytes(d), np.uint8))
                pas_capture.pop(0)
                dernier = b.pas
            ex, ey, cx, cy = (struct.unpack_from("<h", d, a)[0]
                              for a in (ia.ECRAN_X + 2, 0xAD44 + 2, 0x3BE4, 0x3BE6))
            if ex != -0x7FFF and 0 <= ex + cx < 320 and 0 <= ey + cy < 200:
                b.souris[0], b.souris[1], b.souris[2] = ex + cx, ey + cy, 1
            else:
                b.souris[2] = 0
                if b.ticks % 20 == 0:
                    b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
            if b.ticks % 41 == 0:
                b.appuyer(rnd.choice(["haut", "bas", "gauche", "droite", "+", "-", "tab"]),
                          rnd.randint(4, 30))
            b.tick()
        print(f"{nom} : {len(etats)} etats")
    ETATS.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(ETATS, dgroup=np.array(etats))


def mot(d, a):
    return struct.unpack_from("<h", d, a)[0]


def lister_cas(etats, rnd):
    liste = []
    for s, d in enumerate(etats):
        d = bytes(d)
        for i in range(61):
            t = mot(d, ia.TYPE + 2 * i)
            if t >= 8:
                liste.append((1, s, i, SANS, SANS, 0))
                liste.append((7, s, i, SANS, SANS, rnd.choice([1, -1, 5, -30, 30, rnd.randint(-30, 30)])))
            if t > 3:
                liste.append((2, s, i, SANS, SANS, 0))
            if i < 10 and t >= 11:
                if i:
                    liste.append((3, s, i, SANS, SANS, 0))
                    liste.append((3, s, i, 8, SANS, 0))
                for e, mn in ((1, rnd.choice([1, 2, 5])), (3, rnd.choice([1, 4])), (5, SANS),
                              (6, SANS), (-1, SANS)):
                    liste.append((2, s, i, e, mn, 0))
                liste.append((4, s, i, SANS, SANS, rnd.choice([256, -256, -2, rnd.randint(-5000, 5000)])))
                liste.append((5, s, i, SANS, SANS, rnd.choice([0, 0x500, rnd.randint(0, 0x3000)])))
                liste.append((6, s, i, rnd.choice([SANS, -1, 1, 8]), SANS, rnd.choice([2, 5, 8, 10, 40])))
                liste.append((8, s, i, rnd.choice([SANS, 1, 3]), SANS, rnd.choice([1, 0, 4])))
    return liste


def cas(graine):
    etats = np.load(ETATS)["dgroup"]
    liste = lister_cas(etats, random.Random(graine))
    data = bytearray(struct.pack(">H", len(etats)))
    for d in etats:
        data += etat68.convertir(bytes(d))
    data += struct.pack(">H", len(liste))
    for op, s, i, e, mn, a in liste:
        data += struct.pack(">5hi", op, s, i, e, mn, a)
    CAS.write_bytes(data)
    print(f"{len(etats)} etats, {len(liste)} cas -> {CAS.relative_to(RACINE)}")


def modele(d, op, i, e, mn, a):
    m = ia.Mem(d, test_vol.TABLES)
    if e != SANS:
        m.so(ia.ETAT, i, e)
    if mn != SANS:
        m.so(ia.MINUTEUR, i, mn)
    if op == 1:
        ia._rotations(m, i)
    elif op == 2:
        ia._mouvement(m, i)
    elif op == 3:
        ia._actionneur(m, i)
    elif op == 4:
        ia.F_2d09b(m, i, a)
    elif op == 5:
        ia.F_2d124(m, i, a)
    elif op == 6:
        ia.F_2f80d(m, i, a & 0xFFFF)
    elif op == 7:
        m.so(0xD1AC, i, a)
        ia._rotations(m, i)
    elif op == 8:
        m.so(0xC364, i, a)
        ia._mouvement(m, i)
    image = etat68.convertir(bytes(m.d))
    sortie = bytearray()
    for adr, pas, n in ZONES:
        sortie += image[adr + pas * i:adr + pas * i + n]
    return bytes(sortie)


def comparer():
    etats = np.load(ETATS)["dgroup"]
    data = CAS.read_bytes()
    k = 2 + 0x10000 * len(etats)
    n = struct.unpack_from(">H", data, k)[0]
    sortie = SORTIE.read_bytes()
    if len(sortie) != 128 * n:
        print(f"VOLO.BIN : {len(sortie)} octets, {128 * n} attendus")
        return 1
    stats, exemples = {}, []
    for c in range(n):
        op, s, i, e, mn, a = struct.unpack_from(">5hi", data, k + 2 + 14 * c)
        obtenu = sortie[128 * c:128 * c + TAILLE]
        att = modele(bytes(etats[s]), op, i, e, mn, a)
        cle = (op, e != SANS or mn != SANS)
        st = stats.setdefault(cle, [0, 0])
        st[0] += 1
        if obtenu != att:
            st[1] += 1
            if len(exemples) < 10:
                faux, pos = [], 0
                for nom, (_, _, t) in zip(NOMS_ZONES, ZONES):
                    if obtenu[pos:pos + t] != att[pos:pos + t]:
                        faux.append((nom, obtenu[pos:pos + t].hex(), att[pos:pos + t].hex()))
                    pos += t
                exemples.append((NOMS[op], s, i, e, mn, a, faux))
    for (op, force), (nb, f) in sorted(stats.items()):
        print(f"  {NOMS[op]:15s}{' (force)' if force else '':9s} {nb:6d} cas, {f} ecart(s)")
    for x in exemples:
        print("  ex.", x)
    return 1 if exemples else 0


if __name__ == "__main__":
    c = sys.argv[1]
    if c == "etats":
        capturer(int(sys.argv[2]) if len(sys.argv) > 2 else 6)
    elif c == "cas":
        cas(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    else:
        sys.exit(comparer())
