#!/usr/bin/env python3
# Verifie le modele du mouvement (vol.py) contre le code original, dans le banc (banc.py) mene
# jusqu'au combat du TrainSim : 1) primitives (fmul, fdiv, sinus, cosinus, longueur, produit
# vectoriel, normalisation, rotations, reorthonormalisation) appelees sur des arguments tires au
# hasard ; 2) pas reels : a l'entree et au retour de 0x2b155 (rotations) et 0x2b1e0 (vitesse,
# position), pour chaque objet, pendant N pas du combat. 0 ecart attendu.
# Usage : test_vol.py [N_ALEA [PAS [GRAINE]]]
import random
import struct
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import banc
import vol
from unicorn import UC_HOOK_CODE
from unicorn.x86_const import UC_X86_REG_EFLAGS

EXE = (banc.RACINE / "orig/gog/WC.EXE").read_bytes()
OVL_110B = 0x26AD0              # code de l'overlay 110B dans WC.EXE (vecteurs, rotations)
OVL_112A = 0x29800              # 112A (boucle des objets)
TABLES = vol.Tables.depuis_exe(EXE)      # le modele ne lit que WC.EXE
RETOUR = banc.SEG_BIOS * 16 + 0x400   # adresse de retour des appels (hors des services du BIOS)
REGS = ['ax', 'bx', 'cx', 'dx', 'si', 'di', 'bp', 'sp', 'cs', 'ds', 'es', 'ss', 'ip', 'fl']


def charge(b, ovl, n=64):
    """Adresse lineaire ou l'overlay est charge (comparaison approchee de ses premiers octets)."""
    mem = np.frombuffer(bytes(b.mu.mem_read(0, 0xA0000)), np.uint8)
    w = np.frombuffer(EXE[ovl:ovl + n], np.uint8)
    fen = np.lib.stride_tricks.sliding_window_view(mem, n)
    egaux = (fen == w).sum(axis=1)
    k = int(egaux.argmax())
    assert egaux[k] >= n - 8 and (egaux >= n - 8).sum() == 1, "overlay introuvable"
    return k


class Appels:
    def __init__(self, b):
        self.b = b
        self.ds = b.base + banc.DGROUP
        self.o110 = charge(b, OVL_110B)

    def lin(self, off):
        if off < 0x20BC0:
            return self.b.base * 16 + off - 0x1200
        return self.o110 + off - OVL_110B

    def appel(self, off, mots, avant=None):
        """Appel lointain (convention C) de la fonction off de WC.EXE ; mots : arguments (16 bits) ;
        avant(dgroup) : ecritures prealables. Rend (dx:ax, DGROUP apres). DGROUP et registres
        rendus tels quels ensuite."""
        b = self.b
        sauve = {r: b.r(r) for r in REGS}
        dg = b.dgroup()
        if avant:
            avant()
        sp = (sauve['sp'] - 0x400) & 0xFFFF
        pile = struct.pack("<HH", RETOUR & 0xF, RETOUR >> 4) + struct.pack(f"<{len(mots)}H", *[m & 0xFFFF for m in mots])
        sp -= len(pile)
        b.mu.mem_write(sauve['ss'] * 16 + sp, pile)
        a = self.lin(off)
        b.w('sp', sp)
        b.w('ds', self.ds)
        b.w('es', self.ds)
        b.w('cs', (a - 0x8000) >> 4)        # (IP vers 0x8000 : appels proches de part et d'autre)
        b.w('ip', a - ((a - 0x8000) >> 4) * 16)
        b.mu.emu_start(a, RETOUR, count=2_000_000)
        assert b.r('cs') * 16 + b.r('ip') == RETOUR, "pas de retour"
        res = (b.r('dx') << 16) | b.r('ax')
        apres = b.dgroup()
        b.mu.mem_write(self.ds * 16, dg)
        for r in REGS:
            if r == 'fl':
                b.mu.reg_write(UC_X86_REG_EFLAGS, sauve[r])
            else:
                b.w(r, sauve[r])
        return res, apres

    def ecrire_vec(self, a, v):
        self.b.mu.mem_write(self.ds * 16 + a, struct.pack("<3i", *v))


def vec(d, a):
    return list(struct.unpack_from("<3i", d, a))


def mots32(x):
    return [x & 0xFFFF, (x >> 16) & 0xFFFF]


def primitives(b, t, n, rnd):
    ap = Appels(b)
    ecarts = {}
    s32 = vol.s32
    A, B, C = 0xF000, 0xF00C, 0xF018           # vecteurs de travail dans DGROUP (rendu apres)

    def note(nom, ok, quoi):
        e = ecarts.setdefault(nom, [0, 0, None])
        e[0] += 1
        if not ok:
            e[1] += 1
            e[2] = e[2] or quoi

    def nombre():
        return rnd.choice([rnd.randint(-300, 300), rnd.randint(-70000, 70000),
                           rnd.randint(-2**24, 2**24), rnd.randint(-2**31, 2**31 - 1)])

    def vecteur():
        echelle = rnd.choice([300, 70000, 2**20, 2**24])
        return [rnd.randint(-echelle, echelle) for _ in range(3)]

    def axe():
        v = [rnd.randint(-256, 256) for _ in range(3)]
        return v
    for _ in range(n):
        x, y = nombre(), nombre()
        r, _ = ap.appel(0x8A7A, mots32(x) + mots32(y))
        note("fmul", s32(r) == vol.fmul(x, y), (x, y, s32(r), vol.fmul(x, y)))
        if y:
            r, _ = ap.appel(0x89EC, mots32(x) + mots32(y))
            note("fdiv", s32(r) == vol.fdiv(x, y), (x, y, s32(r), vol.fdiv(x, y)))
        g = rnd.randint(-359, 359)
        r, _ = ap.appel(0x8AE9, [g])
        note("sinus", s32(r) == t.sin(g), (g, s32(r), t.sin(g)))
        r, _ = ap.appel(0x8B45, [g])
        note("cosinus", s32(r) == t.cos(g), (g, s32(r), t.cos(g)))
        v = vecteur()
        r, _ = ap.appel(0x8E41, [A], lambda: ap.ecrire_vec(A, v))
        note("longueur", r == t.longueur(v), (v, r, t.longueur(v)))
        u, w = vecteur(), vecteur()
        _, d = ap.appel(0x2748E, [A, B, C], lambda: (ap.ecrire_vec(A, u), ap.ecrire_vec(B, w)))
        note("vectoriel", vec(d, C) == vol.vectoriel(u, w), (u, w, vec(d, C), vol.vectoriel(u, w)))
        r, d = ap.appel(0x2754F, [A], lambda: ap.ecrire_vec(A, v))
        note("normaliser", vec(d, A) == vol.normaliser(t, v), (v, vec(d, A), vol.normaliser(t, v)))
        u, w = axe(), axe()
        for off, lacet, nom in ((0x27641, False, "tangage"), (0x277CC, True, "lacet")):
            _, d = ap.appel(off, [g, A, B], lambda: (ap.ecrire_vec(A, u), ap.ecrire_vec(B, w)))
            m = vol.tourner(t, g, u, w, lacet)
            note(nom, (vec(d, A), vec(d, B)) == m, (g, u, w, vec(d, A), vec(d, B), m))
        # reorthonormalisation des axes de l'objet 60 (rendus ensuite)
        dr, h, av = axe(), axe(), axe()
        _, d = ap.appel(0x27C33, [60], lambda: (ap.ecrire_vec(0xAEB6 + 720, dr),
                                               ap.ecrire_vec(0xB1B6 + 720, h),
                                               ap.ecrire_vec(0xB4B6 + 720, av)))
        m = vol.reorthonormer(t, dr, h, av)
        got = (vec(d, 0xAEB6 + 720), vec(d, 0xB1B6 + 720), vec(d, 0xB4B6 + 720))
        note("reorthonormer", tuple(got) == tuple(m), (dr, h, av, got, m))
        # enveloppes (rotation puis reorthonormalisation) : tangage, lacet, roulis de l'objet 60
        for off, nom in ((0x27D1F, "tangage"), (0x27D50, "lacet"), (0x27D81, "roulis")):
            o = {"droite": dr, "haut": h, "avant": av, "tangage": 0, "lacet": 0, "roulis": 0}
            o[nom] = g
            _, d = ap.appel(off, [g, 60], lambda: (ap.ecrire_vec(0xAEB6 + 720, dr),
                                                  ap.ecrire_vec(0xB1B6 + 720, h),
                                                  ap.ecrire_vec(0xB4B6 + 720, av)))
            # (l'enveloppe tourne et reorthonormalise meme pour un angle nul ; c'est 0x2b155 qui
            # saute les vitesses nulles)
            o2 = dict(o)
            o2[nom] = g if g else 360
            m = vol.rotations(t, o2)
            got = (vec(d, 0xAEB6 + 720), vec(d, 0xB1B6 + 720), vec(d, 0xB4B6 + 720))
            note("objet " + nom, got == (m["droite"], m["haut"], m["avant"]), (g, got, m))
    return ecarts


def lire_objet(d, i):
    m = lambda a, k=2: struct.unpack_from("<h", d, a + k * i)[0]
    return {"i": i, "type": m(0xBD1A), "etat": m(0xCA56), "c364": m(0xC364), "classe": m(0xBFF8),
            "tangage": m(0xBF42), "lacet": m(0xBD9A), "roulis": m(0xD1AC),
            "d1a2": struct.unpack_from("<b", d, 0xD1A2 + i)[0], "drapeaux_c38c": m(0xC38C),
            "consigne": struct.unpack_from("<i", d, 0xB9F6 + 4 * i)[0],
            "position": vec(d, 0xA9C2 + 12 * i), "vitesse": vec(d, 0xCAE2 + 12 * i),
            "droite": vec(d, 0xAEB6 + 12 * i), "haut": vec(d, 0xB1B6 + 12 * i),
            "avant": vec(d, 0xB4B6 + 12 * i)}


def pas_reels(b, npas):
    """Entrees / sorties de 0x2b155 et 0x2b1e0 sur les pas du combat, comparees au modele."""
    stats = {"rotations": [0, 0, None], "mouvement": [0, 0, None], "hors modele": [0, 0, None],
             "dont rotation non nulle": [0, 0, None], "dont tangage": [0, 0, None],
             "dont lacet": [0, 0, None], "dont roulis": [0, 0, None],
             "dont acceleration": [0, 0, None]}
    ds = (b.base + banc.DGROUP) * 16
    attente = {}                         # adresse de retour -> (nom, objet, etat avant)
    hooks = {}

    def entree(nom):
        def f(mu, adresse, taille, _):
            sp = b.r('ss') * 16 + b.r('sp')
            ip, cs, i = struct.unpack("<HHH", mu.mem_read(sp, 6))
            ret = cs * 16 + ip
            d = bytes(mu.mem_read(ds, 0x10000))
            attente[ret] = (nom, i, lire_objet(d, i))
            if ret not in hooks:
                hooks[ret] = mu.hook_add(UC_HOOK_CODE, retour, None, ret, ret)
        return f

    def retour(mu, adresse, taille, _):
        if adresse not in attente:
            return
        nom, i, o = attente.pop(adresse)
        d = bytes(mu.mem_read(ds, 0x10000))
        apres = lire_objet(d, i)
        t = TABLES
        if nom == "rotations":
            m = vol.rotations(t, o)
            ok = all(m[k] == apres[k] for k in ("droite", "haut", "avant", "tangage", "lacet", "roulis"))
            s = stats["rotations"]
            if o["tangage"] or o["lacet"] or o["roulis"]:
                stats["dont rotation non nulle"][0] += 1
                stats["dont rotation non nulle"][1] += 0 if ok else 1
                for axe in ("tangage", "lacet", "roulis"):
                    if o[axe]:
                        stats["dont " + axe][0] += 1
                        stats["dont " + axe][1] += 0 if ok else 1
        else:
            if o["type"] >= 11 and (o["etat"] in (1, 3, 5, 6) or o["etat"] >= 5):
                stats["hors modele"][0] += 1
                return
            m = vol.mouvement(t, o)
            ok = m["vitesse"] == apres["vitesse"] and m["position"] == apres["position"]
            s = stats["mouvement"]
            if any(m["acc"]):
                stats["dont acceleration"][0] += 1
                stats["dont acceleration"][1] += 0 if ok else 1
        s[0] += 1
        if not ok:
            s[1] += 1
            s[2] = s[2] or (b.pas, i, o, {k: apres[k] for k in ("vitesse", "position", "avant")},
                            {k: m[k] for k in ("vitesse", "position", "avant") if k in m})

    o112 = charge(b, OVL_112A)
    for nom, off in (("rotations", 0x2B155), ("mouvement", 0x2B1E0)):
        a = o112 + off - OVL_112A
        b.mu.hook_add(UC_HOOK_CODE, entree(nom), None, a, a)
    p0 = b.pas
    rnd = random.Random(7)              # le joueur manoeuvre : souris deplacee au hasard
    while b.pas < p0 + npas:
        if b.ticks % 20 == 0:
            b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        b.tick()
    return stats


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    npas = int(sys.argv[2]) if len(sys.argv) > 2 else 200
    rnd = random.Random(int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    b = banc.Banc()
    b.jouer((banc.RACINE / "tools-py/wc/scripts/simulateur.txt").read_text())
    t = TABLES
    for nom, (k, faux, ex) in primitives(b, t, n, rnd).items():
        print(f"{nom:24s} {k:6d} cas, {faux} ecart(s)" + (f"  ex. {ex}" if ex else ""))
    for nom, (k, faux, ex) in pas_reels(b, npas).items():
        print(f"{nom:24s} {k:6d} appels, {faux} ecart(s)" + (f"\n  ex. {ex}" if ex else ""))


if __name__ == "__main__":
    main()
