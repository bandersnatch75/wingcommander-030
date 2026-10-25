#!/usr/bin/env python3
# Etude du DSP en coprocesseur (docs/dsp_geometrie.md) : src/geom.a56 (fmul, fdiv, longueur au bit
# pres) contre le modele (vol.py), et temps du DSP (aller-retour par le port hote) et du 68030 (vol.i)
# sur les memes cas. scripts/geom_test.sh.
#   test_geom.py cas [N [GRAINE]] : N cas par operation -> build/data/dspt.bin ; tables des facteurs
#       (segments du quotient) -> build/data/geom_tab.bin
#   test_geom.py comparer : emu/hd/DSPT.BIN contre le modele
# dspt.bin : par operation (1 fmul, 2 fdiv, 3 longueur) : nombre (long), puis par cas 3 longs
# (arguments) ; fin : 0. DSPT.BIN : resultats DSP, puis resultats 68030 (un long par cas), puis
# par operation les tics de 200 Hz du DSP et du 68030, puis les bancs : calcul seul sur le DSP
# (1 000 fois, 20 fois, par operation), echo (20 000).
import random
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import vol  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
CAS = RACINE / "build/data/dspt.bin"
TAB = RACINE / "build/data/geom_tab.bin"
SORTIE = RACINE / "emu/hd/DSPT.BIN"
OPS = {1: "fmul", 2: "fdiv", 3: "longueur"}


def tables():
    exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
    return vol.Tables.depuis_exe(exe)


def facteur_q(t, q):
    """Facteur du quotient q (fin de Tables.facteur : le plus proche des cles de l'arbre)."""
    m = t.mot
    meilleur_noeud = 0x2A
    d = (q - m(0x4060)) & 0xFFFF
    if q < m(0x4060):
        c = t.octet(0x3F54 + 0x54)
        d = (-d) & 0xFFFF
    else:
        c = t.octet(0x3F55 + 0x54)
    meilleur = d
    while c != 0xFF:
        k = m(0x4008 + 2 * c)
        e = (q - k) & 0xFFFF
        if q < k:
            suiv = t.octet(0x3F54 + 2 * c)
            e = (-e) & 0xFFFF
        else:
            suiv = t.octet(0x3F55 + 2 * c)
        if e < meilleur:
            meilleur, meilleur_noeud = e, c
        c = suiv
    return m(0x40BC + 2 * meilleur_noeud)


def segments(t):
    segs = []
    for q in range(65536):
        f = facteur_q(t, q)
        if not segs or segs[-1][1] != f:
            segs.append((q, f))
    return segs


def ecrire_tables(t):
    segs = segments(t)
    assert len(segs) == 81, len(segs)          # (NSEG de geom.a56)
    idx = []
    for k in range(256):
        q = 16 * k
        idx.append(max(i for i, (d, _) in enumerate(segs) if d <= q))
    mots = [t.mot(0x416E)] + [d for d, _ in segs] + [f for _, f in segs] + idx
    TAB.write_bytes(struct.pack(">H", len(mots)) + b"".join(struct.pack(">L", v) for v in mots))


def tirer(op, rnd):
    def val():
        v = rnd.getrandbits(32) >> rnd.randint(0, 31)
        return vol.s32(-v if rnd.random() < 0.5 else v)
    speciaux = [0, 1, -1, 255, 256, -256, 2**23, 2**23 - 1, 2**24, 2**31 - 1, -2**31, 0x7FFF, 0x8000]
    if op == 3:
        return [rnd.choice(speciaux) if rnd.random() < 0.1 else val() for _ in range(3)]
    return [rnd.choice(speciaux) if rnd.random() < 0.1 else val() for _ in range(2)] + [0]


def attendu(t, op, a):
    if op == 1:
        return vol.fmul(a[0], a[1]) & 0xFFFFFFFF
    if op == 2:
        return vol.fdiv(a[0], a[1]) & 0xFFFFFFFF
    return t.longueur(a) & 0xFFFFFFFF


def cas(n, graine):
    t = tables()
    ecrire_tables(t)
    rnd = random.Random(graine)
    out = b""
    for op in OPS:
        out += struct.pack(">L", n)
        for _ in range(n):
            out += struct.pack(">3l", *tirer(op, rnd))
    out += struct.pack(">L", 0)
    CAS.write_bytes(out)
    print(f"{n} cas par operation -> {CAS.relative_to(RACINE)}")


def comparer():
    t = tables()
    d = CAS.read_bytes()
    lots, p = [], 0
    for op in OPS:
        n = struct.unpack_from(">L", d, p)[0]
        p += 4
        lots.append((op, [list(struct.unpack_from(">3l", d, p + 12 * k)) for k in range(n)]))
        p += 12 * n
    s = SORTIE.read_bytes()
    total = sum(len(c) for _, c in lots)
    dsp = struct.unpack_from(f">{total}L", s, 0)
    m68 = struct.unpack_from(f">{total}L", s, 4 * total)
    tics = struct.unpack_from(">6L", s, 8 * total)
    bancs = struct.unpack_from(">4L", s, 8 * total + 24)
    k = 0
    for i, (op, c) in enumerate(lots):
        e_dsp = e_68 = 0
        for a in c:
            v = attendu(t, op, a)
            if dsp[k] != v:
                e_dsp += 1
                if e_dsp <= 3:
                    print(f"  {OPS[op]} {a} : DSP {dsp[k]:08x}, attendu {v:08x}")
            if m68[k] != v:
                e_68 += 1
            k += 1
        us = lambda n: 5000 * n / len(c)
        print(f"  {OPS[op]:9s} {len(c)} cas : DSP {e_dsp} ecart(s), 68030 {e_68} ; "
              f"{us(tics[2 * i]):.1f} us par appel au DSP (aller-retour), {us(tics[2 * i + 1]):.1f} us au 68030, "
              f"calcul seul sur le DSP {5000 * bancs[i] / 20000:.2f} us")
    print(f"  echo (un mot aller, un retour) : {5000 * bancs[3] / 20000:.2f} us")


if __name__ == "__main__":
    if sys.argv[1] == "cas":
        cas(int(sys.argv[2]) if len(sys.argv) > 2 else 3000, int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    else:
        comparer()
