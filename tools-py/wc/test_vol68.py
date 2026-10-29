#!/usr/bin/env python3
# Test de src/vol.i (logique du vol en 68030) contre le modele Python (vol.py, ia.py) :
#   test_vol68.py cas [N [GRAINE]] : tire N cas par operation -> build/data/volt.bin (etat du vol
#     en ordre 68000 : tables du WC.EXE du joueur, jamais diffuse ; puis les cas)
#   test_vol68.py comparer : lit emu/hd/VOLT.BIN (ecrit par VOLT.PRG dans Hatari), compare au
#     modele cas par cas.
# Lance par scripts/vol68_test.sh.
import random
import struct
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import ia
import vol
from vol import s32, fmul, fdiv
import etat68

RACINE = Path(__file__).resolve().parents[2]
CAS = RACINE / "build/data/volt.bin"
LEAVE = RACINE / "emu/hd/VOLT.BIN"
EXE = (RACINE / "orig/gog/WC.EXE").read_bytes()
TABLES = vol.Tables.depuis_exe(EXE)
NOMS = {1: "fmul", 2: "fdiv", 3: "facteur", 4: "longueur", 5: "hasard", 6: "hypot",
        7: "cos / sin", 8: "acos / asin", 9: "vectoriel", 10: "normaliser", 11: "scalaire"}


def u32(x):
    return x & 0xFFFFFFFF


def attendu(op, e):
    """Resultat du modele (4 mots longs) pour l'operation op et les entrees e (6 mots longs)."""
    m = ia.Mem(TABLES.d, TABLES)
    if op == 1:
        return [fmul(e[0], e[1])]
    if op == 2:
        return [fdiv(e[0], e[1])]
    if op == 3:
        return [TABLES.facteur(u32(e[0]), u32(e[1]))]
    if op == 4:
        return [TABLES.longueur(e[:3])]
    if op == 5:
        v, etat = vol.hasard(u32(e[0]), e[1] & 0xFFFF)
        return [v, etat]
    if op == 6:
        r = ia.F_8cd1(m, e[0], e[1])
        return [r, 1, 0]
    if op == 7:
        return [TABLES.cos(e[0]), TABLES.sin(e[0])]
    if op == 8:
        return [ia.F_8bcb(m, e[0]), ia.F_8ba1(m, e[0])]
    if op == 9:
        return vol.vectoriel(e[:3], e[3:6])
    if op == 10:
        n = s32(TABLES.longueur(e[:3]))
        return vol.normaliser(TABLES, e[:3]) + [1 if n else 0]
    if op == 11:
        return [vol.scalaire(e[:3], e[3:6])]
    return []


def tirer(op, rnd):
    """Entrees d'un cas : valeurs typiques du vol, et extremes."""
    def grand():
        return s32(rnd.getrandbits(32))

    def pos():
        k = rnd.random()
        if k < 0.1:
            return rnd.choice([0, 1, -1, 0x7FFFFFFF, -0x80000000, 256, -256])
        if k < 0.4:
            return grand()
        return rnd.randint(-(1 << rnd.randint(1, 30)), 1 << rnd.randint(1, 30))

    def axis():                          # composante d'un vecteur de longueur 256
        return rnd.randint(-300, 300)
    if op in (1, 2):
        return [pos(), pos() if op == 1 or rnd.random() < 0.9 else rnd.choice([1, -1, 255])]
    if op == 3:
        return [u32(pos()) if rnd.random() < 0.5 else rnd.randint(0, 0xFFFF), u32(pos())]
    if op in (4, 10):
        return [pos(), pos(), pos()] if rnd.random() < 0.7 else [axis(), axis(), axis()]
    if op == 5:
        return [rnd.getrandbits(32), rnd.choice([0, 1, 2, 3, 99, 100, 7000, 0xFFFF,
                                                 rnd.randint(0, 0xFFFF)])]
    if op == 6:
        return [pos(), pos()]
    if op == 7:
        return [rnd.randint(-360, 359)]
    if op == 8:
        return [rnd.randint(-300, 300) if rnd.random() < 0.8 else pos()]
    if op in (9, 11):
        return [pos() if rnd.random() < 0.5 else axis() for _ in range(6)]
    return []


def cas(n, graine):
    rnd = random.Random(graine)
    liste = []
    for op in NOMS:
        for _ in range(n):
            e = tirer(op, rnd)
            liste.append((op, e + [0] * (6 - len(e))))
    rnd.shuffle(liste)
    assert len(liste) <= 40000, "VOLT.PRG : 40 000 cas au plus"
    image = etat68.tables(TABLES.d)
    data = bytearray(image) + struct.pack(">H", len(liste))
    for op, e in liste:
        data += struct.pack(">HH6I", op, 0, *[u32(x) for x in e])
    CAS.parent.mkdir(parents=True, exist_ok=True)
    CAS.write_bytes(data)
    print(f"{len(liste)} cas -> {CAS.relative_to(RACINE)}")


def comparer():
    data = CAS.read_bytes()
    n = struct.unpack_from(">H", data, 0x10000)[0]
    sortie = LEAVE.read_bytes()
    if len(sortie) != 16 * n:
        print(f"VOLT.BIN : {len(sortie)} octets, {16 * n} attendus")
        return 1
    stats, ecarts = {}, []
    for k in range(n):
        op, _, *e = struct.unpack_from(">HH6I", data, 0x10002 + 28 * k)
        e = [s32(x) for x in e]
        obtenu = [s32(x) for x in struct.unpack_from(">4I", sortie, 16 * k)]
        att = [s32(x) for x in attendu(op, e)]
        att += [0] * (4 - len(att))
        s = stats.setdefault(op, [0, 0])
        s[0] += 1
        if obtenu != att:
            s[1] += 1
            if len(ecarts) < 12:
                ecarts.append((NOMS[op], e, obtenu, att))
    for op, (nb, faux) in sorted(stats.items()):
        print(f"  {NOMS[op]:12s} {nb:6d} cas, {faux} ecart(s)")
    for nom, e, o, a in ecarts:
        print(f"  ex. {nom} {e} -> 68030 {o}, modele {a}")
    return 1 if ecarts else 0


if __name__ == "__main__":
    if sys.argv[1] == "cas":
        cas(int(sys.argv[2]) if len(sys.argv) > 2 else 500,
            int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    else:
        sys.exit(comparer())
