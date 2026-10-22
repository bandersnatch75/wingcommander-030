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
M32 = 0xFFFFFFFF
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
        e, nh = rnd.randint(1, M32), rnd.choice([rnd.randint(0, 20), rnd.randint(0, 0xFFFF)])
        r, d = ap.appel(0x86B6, [nh], lambda: ap.b.mu.mem_write(ap.ds * 16 + 0x3BD0,
                                                             struct.pack("<HH", e >> 16, e & 0xFFFF)))
        hi, lo = struct.unpack_from("<HH", d, 0x3BD0)
        note("hasard", (r & 0xFFFF, (hi << 16) | lo) == vol.hasard(e, nh), (e, nh, r & 0xFFFF, vol.hasard(e, nh)))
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
            "minuteur": m(0xC68A), "vise_tangage": m(0xC6BE), "vise_lacet": m(0xC378),
            "vise_roulis": m(0xB8E2), "carburant": struct.unpack_from("<i", d, 0xBE6C + 4 * i)[0],
            "tangage": m(0xBF42), "lacet": m(0xBD9A), "roulis": m(0xD1AC),
            "d1a2": struct.unpack_from("<b", d, 0xD1A2 + i)[0], "drapeaux_c38c": m(0xC38C),
            "consigne": struct.unpack_from("<i", d, 0xB9F6 + 4 * i)[0],
            "position": vec(d, 0xA9C2 + 12 * i), "vitesse": vec(d, 0xCAE2 + 12 * i),
            "droite": vec(d, 0xAEB6 + 12 * i), "haut": vec(d, 0xB1B6 + 12 * i),
            "avant": vec(d, 0xB4B6 + 12 * i)}


def lire_commandes(b, d):
    """Etat des commandes du joueur (DGROUP d)."""
    m = lambda a: struct.unpack_from("<h", d, a)[0]
    clavier = (b.base + 0x8EE) * 16          # table des touches du gestionnaire d'int 9
    return {"classe": m(0xC242), "manche_tangage": m(0xC3AA), "manche_lacet": m(0xC3AC),
            "manche_roulis": m(0xC3AE), "etat": m(0xCA56), "bb8e": m(0xBB8E),
            "tangage": m(0xBF42), "lacet": m(0xBD9A), "roulis": m(0xD1AC), "c6": m(0xC6),
            "touche": struct.unpack_from("<b", d, 0x6609)[0],
            "precedente": struct.unpack_from("<b", d, 0x660A)[0],
            "maj": b.mu.mem_read(clavier + 0x14C, 1)[0] | b.mu.mem_read(clavier + 0x158, 1)[0]}


def pas_reels(b, npas, graine=7):
    """Fonctions du vol et des commandes sur les pas du combat (le joueur manoeuvre a la souris
    et au clavier) : etat a l'entree, resultat au retour, compare au modele."""
    stats = {}
    ds = (b.base + banc.DGROUP) * 16
    attente = {}                         # adresse de retour -> (verification, entree)
    hooks = {}
    t = TABLES

    def note(nom, ok, quoi):
        s = stats.setdefault(nom, [0, 0, None])
        s[0] += 1
        if not ok:
            s[1] += 1
            s[2] = s[2] or (b.pas,) + quoi

    def dg():
        return bytes(b.mu.mem_read(ds, 0x10000))

    def args(n):
        sp = b.r('ss') * 16 + b.r('sp')
        return struct.unpack(f"<HH{n}h", b.mu.mem_read(sp, 4 + 2 * n))

    # --- verifications : (entree(d, a) -> e ; retour(e, d)) ---
    def rot_entree(d, a):
        return lire_objet(d, a[0])

    def rot_retour(o, d):
        apres = lire_objet(d, o["i"])
        m = vol.rotations(t, o)
        ok = all(m[k] == apres[k] for k in ("droite", "haut", "avant", "tangage", "lacet", "roulis"))
        note("rotations", ok, (o["i"],))
        for axe in ("tangage", "lacet", "roulis"):
            if o[axe]:
                note("rotations, dont " + axe, ok, (o["i"],))

    def mvt_retour(o, d):
        apres = lire_objet(d, o["i"])
        if o["type"] >= 11 and o["etat"] in (5, 6):
            stats.setdefault("mouvement hors modele (etats 5, 6)", [0, 0, None])[0] += 1
            return
        m = vol.mouvement(t, o)
        ok = all(m[k] == apres[k] for k in ("vitesse", "position", "etat", "minuteur", "carburant"))
        note("mouvement", ok, (o["i"], o, {k: apres[k] for k in ("vitesse", "etat", "minuteur")},
                               {k: m[k] for k in ("vitesse", "etat", "minuteur")}))
        if any(m["acc"]):
            note("mouvement, dont acceleration", ok, ())
        if o["etat"] == 1:
            note("mouvement, dont postcombustion", ok, ())
        if o["etat"] == 3:
            note("mouvement, dont etat 3", ok, ())

    def rj_entree(d, a):
        return lire_commandes(b, d)

    def rj_retour(e, d):
        apres = lire_commandes(b, d)
        m = vol.rotations_joueur(t, e)
        ok = all(m[k] == apres[k] for k in ("tangage", "lacet", "roulis", "etat"))
        note("rotations du joueur", ok, (e, {k: apres[k] for k in ("tangage", "lacet", "roulis")}))
        if e["manche_tangage"] or e["manche_lacet"] or e["manche_roulis"]:
            note("rotations du joueur, manche devie", ok, ())
        if e["manche_roulis"]:
            note("rotations du joueur, dont roulis", ok, ())

    def mc_entree(d, a):
        return lire_commandes(b, d)

    def mc_retour(e, d):
        apres = lire_commandes(b, d)
        m = vol.manche_clavier(e)
        cles = ("manche_tangage", "manche_lacet", "manche_roulis", "c6")
        ok = all(m[k] == apres[k] for k in cles) and (m["rendu"] & 0xFFFF) == b.r('ax')
        note("manche au clavier", ok, (e, {k: apres[k] for k in cles}, b.r('ax'), m))
        if e["maj"]:
            note("manche au clavier, dont Maj", ok, ())

    def cons_entree(d, a):
        i, lo, hi = a[0], a[1] & 0xFFFF, a[2] & 0xFFFF
        delta = vol.s32(lo | (hi << 16))
        return (i, delta, struct.unpack_from("<i", d, 0xB9F6 + 4 * i)[0],
                struct.unpack_from("<h", d, 0xAE60 + 2 * i)[0])

    def cons_retour(e, d):
        i, delta, c, vmax = e
        apres = struct.unpack_from("<i", d, 0xB9F6 + 4 * i)[0]
        m = vol.changer_consigne(c, delta, vmax)
        note("consigne", m == apres, (e, apres, m))
        if delta:
            note("consigne, dont + / -", m == apres, ())

    def pc_entree(d, a):
        o = lire_objet(d, a[0])
        o["n"] = a[1]
        return o

    def pc_retour(o, d):
        apres = lire_objet(d, o["i"])
        m = vol.postcombustion(t, o, o["n"])
        ok = m["etat"] == apres["etat"] and m["minuteur"] == apres["minuteur"]
        note("postcombustion (Tab)", ok, (o["i"], o["etat"], o["minuteur"], apres["etat"],
                                          apres["minuteur"], m["etat"], m["minuteur"]))

    def act_retour(o, d):
        apres = lire_objet(d, o["i"])
        if o["etat"] == 8:
            stats.setdefault("actionneur hors modele (etat 8)", [0, 0, None])[0] += 1
            return
        m = vol.actionneur(t, o)
        cles = ("tangage", "lacet", "roulis", "vise_tangage", "vise_lacet", "vise_roulis")
        ok = all(m[k] == apres[k] for k in cles)
        note("actionneur de l'IA", ok, (o["i"], {k: o[k] for k in cles}, {k: apres[k] for k in cles},
                                        {k: m[k] for k in cles}))
        if any(o["vise_" + a] for a in ("tangage", "lacet", "roulis")):
            note("actionneur de l'IA, angle vise non nul", ok, ())

    def entree(nom, lire, verifier, nargs, off):
        attendu = EXE[off:off + 8]
        def f(mu, adresse, taille, _):
            if bytes(mu.mem_read(adresse, 8)) != attendu:
                stats.setdefault("(overlay remplace : appel ignore)", [0, 0, None])[0] += 1
                return
            a = args(nargs)
            ret = a[1] * 16 + a[0]
            attente[ret] = (verifier, lire(dg(), a[2:]))
            if ret not in hooks:
                hooks[ret] = mu.hook_add(UC_HOOK_CODE, retour, None, ret, ret)
        return f

    def retour(mu, adresse, taille, _):
        if adresse in attente:
            verifier, e = attente.pop(adresse)
            verifier(e, dg())

    def souris(bouton):
        """Branche souris de 0x5aed : crans calcules (bp-6, di) depuis le curseur (bp-0x12,
        bp-0x10) ; controle en 0x5d95 (sans bouton) / 0x5d2a (bouton : roulis)."""
        def f(mu, adresse, taille, _):
            bp, ss = b.r('bp'), b.r('ss')
            w = lambda k: struct.unpack("<h", mu.mem_read(ss * 16 + ((bp + k) & 0xFFFF), 2))[0]
            d = dg()
            rect = struct.unpack_from("<4h", d, 0xA816)
            m = vol.manche_souris(t, w(-0x12), w(-0x10), rect)
            got = (w(-6), struct.unpack("<h", struct.pack("<H", b.r('di')))[0])
            note("manche a la souris" + (" (bouton)" if bouton else ""), got == m,
                 (w(-0x12), w(-0x10), rect, got, m))
        return f

    o112 = charge(b, OVL_112A)
    o1135 = charge(b, 0x2C8B0)
    res = lambda off: b.base * 16 + off - 0x1200
    for a, args_ in (
            (o112 + 0x2B155 - OVL_112A, ("rotations", rot_entree, rot_retour, 1, 0x2B155)),
            (o112 + 0x2B1E0 - OVL_112A, ("mouvement", rot_entree, mvt_retour, 1, 0x2B1E0)),
            (res(0x5A2E), ("rotations du joueur", rj_entree, rj_retour, 0, 0x5A2E)),
            (res(0x5725), ("manche au clavier", mc_entree, mc_retour, 0, 0x5725)),
            (o1135 + 0x2D09B - 0x2C8B0, ("consigne", cons_entree, cons_retour, 3, 0x2D09B)),
            (o1135 + 0x2F80D - 0x2C8B0, ("postcombustion", pc_entree, pc_retour, 2, 0x2F80D)),
            (o1135 + 0x2CEB6 - 0x2C8B0, ("actionneur", rot_entree, act_retour, 1, 0x2CEB6))):
        b.mu.hook_add(UC_HOOK_CODE, entree(*args_), None, a, a)
    for off, bouton in ((0x5D95, False), (0x5D2A, True)):
        b.mu.hook_add(UC_HOOK_CODE, souris(bouton), None, res(off), res(off))

    # le joueur manoeuvre : souris au hasard (bouton droit : roulis), touches du manche, de la
    # vitesse et de la postcombustion
    p0 = b.pas
    rnd = random.Random(graine)
    touches = ["haut", "bas", "gauche", "droite", ".", ",", "inser", "suppr", "pave5", "pave7",
               "pave3", "+", "-", "retour", "tab"]
    t0 = b.ticks
    while b.pas < p0 + npas and b.ticks < t0 + 8 * npas and b.fini is None:   # (combat fini)
        if b.ticks % 20 == 0:
            b.souris[0], b.souris[1] = rnd.randint(40, 280), rnd.randint(20, 180)
            b.souris[2] = 2 if rnd.random() < 0.35 else 0
        if b.ticks % 37 == 0:
            if rnd.random() < 0.25:
                b.appuyer("maj", 30)
            b.appuyer(rnd.choice(touches), rnd.randint(4, 40))
        b.tick()
    b.ecran()[0].save(banc.RACINE / "shots/test_vol_fin.png")
    stats["(pas du combat verifies)"] = [b.pas - p0, 0, None]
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
    for nom, (k, faux, ex) in sorted(pas_reels(b, npas, rnd.randint(0, 1 << 30)).items()):
        print(f"{nom:36s} {k:6d} appels, {faux} ecart(s)" + (f"\n  ex. {ex}" if ex else ""))


if __name__ == "__main__":
    main()
