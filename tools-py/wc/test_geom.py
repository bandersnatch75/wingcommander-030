#!/usr/bin/env python3
# Etude du DSP en coprocesseur (docs/dsp_geometrie.md) : src/geom.a56 (fmul, fdiv, longueur au bit
# pres) contre le modele (vol.py), et temps du DSP (aller-retour par le port hote) et du 68030 (vol.i)
# sur les memes cas. scripts/geom_test.sh.
#   test_geom.py cas [N [GRAINE]] : N cas par operation -> build/data/dspt.bin ; tables des facteurs
#       (segments du quotient) -> build/data/geom_tab.bin
#   test_geom.py comparer : emu/hd/DSPT.BIN contre le modele
#   test_geom.py tables : build/data/geom_tab.bin seul (VOLG.PRG)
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


def projeter(t, typ, v, R, ta, LIM, K, L16, cam):
    """Projection d'un objet (F_28d7b, boucle.i ; commande 7 de geom.a56) -> mots de la reponse."""
    s32, fm, fd = vol.s32, vol.fmul, vol.fdiv
    mot = lambda x: x & 0xFFFF
    d = s32(t.longueur(v))
    etat, G, S, vis = 0, None, None, None
    while True:
        if LIM > d or (typ == 4 and d > 0x57800):
            break
        G = [s32(fm(v[0], cam[3 * k]) + fm(v[1], cam[3 * k + 1]) + fm(v[2], cam[3 * k + 2])) for k in range(3)]
        etat |= 2
        if LIM > G[2] or fd(G[2], d) < 0x94:
            break
        A2 = d if R < d else s32(R + 1)
        if typ >= 5:
            w = (fm(fd(L16, s32(A2 - R)), ta) >> 8) & 0xFFFF
            w = w - 0x10000 if w & 0x8000 else w
            w = 0 if w < 0 else min(w, 0x2000)
            S = w
            etat |= 4
            if w <= 4:
                break
        vis = [mot(A2 >> 8), mot(fd(fm(K, G[0]), G[2]) >> 8), mot(fd(fm(K, G[1]), G[2]) >> 8)]
        if typ == 4:
            vis.append(mot(fm(fd(LIM, A2), 0x900) >> 8))
        etat |= 1
        break
    rep = [etat | ((S or 0) << 8)]            # (format empaque, geom.a56)
    if etat & 2:
        rep += [g & 0xFFFFFF for g in G]
        rep.append(((G[0] >> 24) & 0xFF) << 16 | ((G[1] >> 24) & 0xFF) << 8 | ((G[2] >> 24) & 0xFF))
    if etat & 1:
        rep.append(vis[0] << 8 | vis[1] >> 8)
        rep.append((vis[1] & 0xFF) << 16 | vis[2])
        rep += [x & 0xFFFF for x in vis[3:]]
    return rep


def entree_objet(typ, v, R, ta):
    """Mots envoyes pour un objet (commande 7, format empaquete) ; R = rayon << 8."""
    s32 = vol.s32
    return ([(typ << 16) | (ta & 0xFFFF)] + [x & 0xFFFFFF for x in v]
            + [((v[0] >> 24) & 0xFF) << 16 | ((v[1] >> 24) & 0xFF) << 8 | ((v[2] >> 24) & 0xFF),
               s32(R) >> 8 & 0xFFFFFF])


def cas_projection(rnd):
    """LIM, K, L16, camera (9), type, v (3), R, taille."""
    s32 = vol.s32
    l2 = rnd.choice([160, 159, 100])
    lim = s32(rnd.choice([64, 128, 256, rnd.randint(-100, 2000)]) << 8)
    import math
    a, b = rnd.uniform(0, 6.3), rnd.uniform(-1.5, 1.5)
    f = [math.cos(b) * math.cos(a), math.sin(b), math.cos(b) * math.sin(a)]
    dr = [-math.sin(a), 0, math.cos(a)]
    h = [f[1] * dr[2] - f[2] * dr[1], f[2] * dr[0] - f[0] * dr[2], f[0] * dr[1] - f[1] * dr[0]]
    cam = [round(256 * c) for c in dr + h + f]
    if rnd.random() < 0.05:
        cam = [s32(rnd.getrandbits(32) >> rnd.randint(0, 31)) for _ in range(9)]
    echelle = rnd.choice([8, 12, 16, 20, 24])
    v = [s32(rnd.randint(-(1 << echelle), 1 << echelle)) for _ in range(3)]
    if rnd.random() < 0.5:                     # devant la camera
        loin = rnd.randint(1, 1 << echelle)
        v = [s32(v[k] + int(loin * f[k])) for k in range(3)]
    typ = rnd.choice([2, 3, 4, 4, 5, 6, 8, 10, 11, 12, 13])
    R = s32(rnd.choice([0, 1, 5, 20, 40, rnd.randint(-32768, 32767)]) << 8)
    ta = rnd.choice([0, 1, 256, 512, rnd.randint(0, 65535)])
    return [lim, l2 << 8, l2 << 16] + cam + [typ] + v + [R, ta]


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
    out += struct.pack(">L", n)                # projection : 18 valeurs par cas
    for _ in range(n):
        out += struct.pack(">18l", *cas_projection(rnd))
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
    np_ = struct.unpack_from(">L", d, p + 4)[0]
    proj = [list(struct.unpack_from(">18l", d, p + 8 + 72 * k)) for k in range(np_)]
    rp = [list(struct.unpack_from(">12L", s, 8 * total + 40 + 48 * k)) for k in range(np_)]
    tp, tb = struct.unpack_from(">2L", s, 8 * total + 40 + 48 * np_)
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
    e, etats = 0, {}
    for c, r in zip(proj, rp):
        lim, k, l16 = c[0:3]
        cam, typ, v, R, ta = c[3:12], c[12], c[13:16], c[16], c[17]
        att = projeter(t, typ, v, R, ta, lim, k, l16, cam)
        etats[att[0] & 7] = etats.get(att[0] & 7, 0) + 1
        obt = [x & 0xFFFFFF for x in r[:len(att)]]
        if typ == 4 and att[0] & 1:
            obt[-1] &= 0xFFFF
        if obt != att:
            e += 1
            if e <= 3:
                print(f"  projection {c} :\n    DSP {[hex(x) for x in r[:len(att)]]}\n    att {[hex(x) for x in att]}")
    print(f"  projection {np_} cas : {e} ecart(s) ; etats {etats} ; {5000 * tp / np_:.1f} us par objet (aller-retour) ; "
          f"calcul seul (50 cas x 200) : {5000 * tb / 10000:.1f} us par objet")


if __name__ == "__main__":
    if sys.argv[1] == "tables":
        ecrire_tables(tables())
    elif sys.argv[1] == "cas":
        cas(int(sys.argv[2]) if len(sys.argv) > 2 else 3000, int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    else:
        comparer()
