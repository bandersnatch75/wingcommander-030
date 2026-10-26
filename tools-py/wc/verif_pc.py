#!/usr/bin/env python3
# Verifie les modeles de l'affichage du vol (cockpit, textes, instruments : cockpit.py) contre
# l'original execute dans le banc (banc.py). Un "site" = un morceau de code de l'original, de son
# entree a sa sortie (appel d'une fonction : de l'instruction d'appel a celle qui suit ; ou fonction
# entiere, de son entree a son retour). A l'entree, le premier Mo entier est copie dans une memoire
# du modele (pc.MemPC) et le modele du site l'execute ; a la sortie, la memoire de l'original doit
# etre la meme : le DGROUP (hors pile et hors etat du pilote du son, change par les interruptions),
# l'ecran VGA, et tout octet que le modele a ecrit. Etat de la rotation de SUPERTM : cs:[0x4aa].
# Usage : verif_pc.py [-p] [-t] [-w] [-n] [-r] [-s SCRIPT] [-i DOSSIER] [ADVERSAIRE] [PAS [GRAINE]] [SITE...]
# (-s tools-py/wc/scripts/campagne.txt : premiere mission de la campagne ; -n : tous les 100 pas,
# joueur place pres du point de navigation choisi (660D) : arrivee 0x22bb7 ; -r : tous les 60 pas,
# message radio en attente (D236 + k, 0 a 10) pour un vaisseau k au hasard : 0x26230)
import random
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import banc  # noqa: E402
import cockpit  # noqa: E402
import ia  # noqa: E402
import pc  # noqa: E402
import verif_ia  # noqa: E402

ENNEMIS = {"salthi": (72, 45), "dralthi": (72, 150), "krant": (250, 45), "gratha": (250, 150)}
VGA = (0xA0000, 0xA0000 + 64000)
# octets du DGROUP changes par les interruptions (horloge, musique, souris) pendant un site
BRUIT = set(range(0x7700, 0x7A39)) | set(range(0x84B0, 0x84BC)) | set(range(0xD400, 0xD580))   # (D500..D57F :
# musique, interpretee par l'interruption de l'horloge : 0xc04f ; 79B9..7A38 : touches enfoncees, par code
# de touche, ecrites par l'interruption du clavier)


def main():
    a = sys.argv[1:]
    dossier = None
    tir = prep = pause = nav = radio = False
    fichier = None
    while a[:1] in (["-t"], ["-p"], ["-w"], ["-s"], ["-n"], ["-r"]):
        if a[0] == "-s":                 # autre parcours (scripts/campagne.txt : vol de la campagne)
            fichier = a[1]
            a = a[2:]
            continue
        tir = tir or a[0] == "-t"        # la souris vise l'objet 1 et tire
        prep = prep or a[0] == "-p"      # depuis la preparation de la mission
        pause = pause or a[0] == "-w"    # pause entre les vagues forcee (C4 = 40) tous les 150 pas
        nav = nav or a[0] == "-n"
        radio = radio or a[0] == "-r"
        a = a[1:]
    if a[:1] == ["-i"]:
        dossier = Path(a[1])
        dossier.mkdir(parents=True, exist_ok=True)
        a = a[2:]
    ennemi = a.pop(0) if a and a[0] in ENNEMIS else "salthi"
    npas = int(a[0]) if a and a[0].isdigit() else 200
    if a and a[0].isdigit():
        a.pop(0)
    rnd = random.Random(int(a.pop(0)) if a and a[0].isdigit() else 1)
    choix = a or list(cockpit.SITES)
    b = banc.Banc()
    script = (banc.RACINE / "tools-py/wc/scripts/simulateur.txt").read_text()
    lignes = script.splitlines()
    k_clic = [k for k, x in enumerate(lignes) if "clic 72 45" in x][0]
    if fichier:
        lc = Path(fichier).read_text().splitlines()
        if prep:                         # (campagne : jusqu'au clic sur "Mission Hangar")
            lc = lc[:[k for k, x in enumerate(lc) if "clic 300 50" in x][0]]
        b.jouer("\n".join(lc))
    elif prep:                           # (crochets poses avant le clic sur l'adversaire)
        b.jouer("\n".join(lignes[:k_clic]))
    else:
        b.jouer(script.replace("clic 72 45", "clic %d %d" % ENNEMIS[ennemi]))
    mu = b.mu
    ds = b.base + banc.DGROUP
    # etat du pilote STRAX (son, musique : gestionnaire de l'horloge, int 8), change a chaque tick :
    # hors des releves et des comparaisons
    pil = b.vecteur(8)[1] * 16
    bruit_lin = range(pil, pil + 0x400)
    stats = {nom: [0, 0, 0, None, 0] for nom in choix}  # appels, ecarts, non modelises, exemple, musique
    attente = {}

    def etat_adr(ram):
        return struct.unpack_from("<H", ram, ds * 16 + 0x7A8C)[0] * 16 + 0x4AA

    def entree(nom, verifier_code=True):
        off_ = cockpit.SITES[nom][0]
        msq = verif_ia._masque(off_, 16)
        attendu = verif_ia.EXE[off_:off_ + 16]

        def f(mu_, adr, taille, _):
            if off_ >= 0x20BC0 and verifier_code:   # (overlay deplace : autre code ici ?)
                vu = bytes(mu.mem_read(adr, 16))
                if any(k and vu[j] != attendu[j] for j, k in enumerate(msq)):
                    return
            ram = bytearray(mu.mem_read(0, 0x100000))
            sp = b.r('sp')
            if cockpit.SITES[nom][0] >= 0x20BC0 or len(cockpit.SITES[nom]) > 3:   # fonction entiere
                ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
                sortie = cs * 16 + ip
                args = struct.unpack("<8h", mu.mem_read(b.r('ss') * 16 + sp + 4, 16))
            else:
                sortie = b.base * 16 + cockpit.SITES[nom][1] - 0x1200
                args = ()
            attente[sortie] = (nom, ram, args, sp, b.r('ss'), len(sons), {r: b.r(r) for r in ('si', 'di', 'bp')}, len(fronts), list(b.dac))
            if ("s", sortie) not in crochets:
                crochets["s", sortie] = mu.hook_add(UC_HOOK_CODE, sortie_, None, sortie, sortie)
        return f

    def sortie_(mu_, adr, taille, _):
        if adr not in attente:
            return
        nom, ram0, args, sp, ss, n0, regs, f0, dac0 = attente[adr]
        if not 0 <= ((b.r('sp') - sp) & 0xFFFF) <= 0x20:
            return
        del attente[adr]
        comparer(nom, ram0, args, sp, ss, n0, regs, f0, dac0)

    def comparer(nom, ram0, args, sp, ss, n0, regs, f0, dac0):
        """Le site rejoue par le modele ; l'horloge 84B4 (ticks de 60 Hz, interruption) qui a change
        pendant le site : rejoue avec chacune de ses valeurs (le modele la lit a un moment de son
        choix), le premier sans ecart retenu."""
        ram1 = bytes(mu.mem_read(0, 0x100000))
        h0 = struct.unpack_from("<I", ram0, ds * 16 + 0x84B4)[0]
        h1 = struct.unpack_from("<I", ram1, ds * 16 + 0x84B4)[0]
        hs = range(h0, h1 + 1) if 0 < h1 - h0 < 8 else [h0]
        for k, h in enumerate(hs):
            r0 = bytearray(ram0)
            struct.pack_into("<I", r0, ds * 16 + 0x84B4, h)
            if comparer1(nom, r0, ram1, args, sp, ss, n0, regs, f0, dac0, k == len(hs) - 1):
                return

    def comparer1(nom, ram0, ram1, args, sp, ss, n0, regs, f0, dac0, dernier):
        m = pc.MemPC(bytearray(ram0), ds)
        m.etat_rot = struct.unpack_from("<H", ram0, etat_adr(ram0))[0]
        m.sons = iter(sons[n0:])
        m.regs = regs
        m.frontieres = iter(fronts[f0:])
        m.dac = list(dac0)
        m.t = verif_ia.test_vol.TABLES
        st = stats[nom]
        try:
            cockpit.SITES[nom][2](m, *args)
        except ia.NonModelise as e:
            st[0] += 1
            st[2] += 1
            st[3] = st[3] or str(e)
            if "frontiere" in str(e):
                print(f"  {nom} : frontieres relevees {[(hex(f[0]), len(f[1]), hex(f[2])) for f in fronts[f0:]]}"
                      f" A812 {struct.unpack_from('<6H', ram0, ds * 16 + 0xA812)} -> "
                      f"{struct.unpack_from('<6H', ram1, ds * 16 + 0xA812)} C2 {struct.unpack_from('<h', ram1, ds * 16 + 0xC2)}")
            return True
        r = m.ram
        bas, haut = ss * 16 + ((sp - 0x800) & 0xFFFF), ss * 16 + sp + 0x40
        ecarts = [x for x in range(ds * 16, ds * 16 + 0x10000)
                  if r[x] != ram1[x] and x - ds * 16 not in BRUIT and not bas <= x < haut]
        # pointeurs vers des variables locales (contexte de texte 80CC, texte en cours 80E2 : 0x235b0) :
        # pile de l'original, zone LOCAUX du modele
        for a in (0x80CC, 0x80E2):
            vo = struct.unpack_from("<H", ram1, ds * 16 + a)[0]
            vm = struct.unpack_from("<H", r, ds * 16 + a)[0]
            if vo != vm and bas <= ds * 16 + vo < haut + 0x100 \
                    and cockpit.LOCAUX <= vm < cockpit.LOCAUX + 0x200:
                ecarts = [x for x in ecarts if x - ds * 16 not in (a, a + 1)]
        v = np.frombuffer(ram1, np.uint8)
        mo = np.frombuffer(bytes(r), np.uint8)
        av = np.frombuffer(bytes(ram0), np.uint8)
        hors = np.nonzero((mo != av) & (mo != v))[0]
        ecarts += [int(x) for x in hors if not ds * 16 <= x < ds * 16 + 0x10000 and not bas <= x < haut
                   and x not in bruit_lin]
        ecarts += [int(x) for x in np.nonzero(mo[VGA[0]:VGA[1]] != v[VGA[0]:VGA[1]])[0] + VGA[0]
                   if not (mo[x] != av[x])]
        if getattr(m, "musiques", None):   # (pilote de la musique : frontiere ; seules les ecritures
            st[4] += 1                      # du modele sont comparees)
            ecarts = [x for x in ecarts if r[x] != ram0[x]]
        if m.dac != list(b.dac):
            ecarts.append("dac")
        if m.etat_rot != struct.unpack_from("<H", ram1, etat_adr(ram1))[0]:
            ecarts.append("etat")
        if ecarts and not dernier:
            return False
        st[0] += 1
        if ecarts:
            st[1] += 1
            if st[1] <= 3:
                desc = [(hex(x - ds * 16) if isinstance(x, int) and ds * 16 <= x < ds * 16 + 0x10000
                         else (hex(x) if isinstance(x, int) else x),
                         ram1[x] if isinstance(x, int) else "", r[x] if isinstance(x, int) else "")
                        for x in ecarts[:10]]
                print(f"  {nom} (pas {b.pas}) : {len(ecarts)} octets d'ecart (adresse, original, modele) {desc}"
                      f" ; sons joues par le modele : {len(sons[n0:]) - len(list(m.sons))}")
                if dossier:
                    from PIL import Image
                    pal = bytes(min(255, v_ * 4 + v_ // 16) for v_ in b.dac)
                    for n_, im in (("original", ram1), ("modele", bytes(r))):
                        i = Image.frombytes("P", (320, 200), bytes(im[VGA[0]:VGA[1]]))
                        i.putpalette(pal)
                        i.save(dossier / f"{nom}_{st[1]}_{n_}.png")
        return True

    crochets = {}
    poses = set()
    sons, att_son = [], set()               # poignees rendues par le pilote du son (0xb343)

    def son_entree(mu_, adr, taille, _):
        sp = b.r('sp')
        ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
        ret = cs * 16 + ip
        att_son.add((ret, (sp + 4) & 0xFFFF))
        if ("son", ret) not in crochets:
            crochets["son", ret] = mu.hook_add(UC_HOOK_CODE, son_retour, None, ret, ret)

    def son_retour(mu_, adr, taille, _):
        if (adr, b.r('sp')) in att_son:
            att_son.discard((adr, b.r('sp')))
            sons.append(ia.s32((b.r('dx') << 16) | b.r('ax')))
    fronts, att_fr = [], {}                 # frontieres rejouees : (off, ecritures, dx:ax)

    def fr_entree(off):
        def f(mu_, adr, taille, _):
            if att_fr:                      # (appelee par une autre frontiere : dans son releve)
                return
            sp = b.r('sp')
            ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
            att_fr[cs * 16 + ip] = (off, bytes(mu.mem_read(0, 0x100000)), sp)
            if ("fr", cs * 16 + ip) not in crochets:
                crochets["fr", cs * 16 + ip] = mu.hook_add(UC_HOOK_CODE, fr_retour, None, cs * 16 + ip,
                                                           cs * 16 + ip)
        return f

    def fr_retour(mu_, adr, taille, _):
        if adr not in att_fr or not 4 <= ((b.r('sp') - att_fr[adr][2]) & 0xFFFF) <= 0x20:
            return                          # (retf ou retf n)
        off, avant, _ = att_fr.pop(adr)
        apres = bytes(mu.mem_read(0, 0x100000))
        a0 = np.frombuffer(avant, np.uint8)
        a1 = np.frombuffer(apres, np.uint8)
        ecr = [(int(x), int(a1[x])) for x in np.nonzero(a0 != a1)[0]
               if x >= ds * 16 and x not in bruit_lin]   # (en dessous : code et etat des interruptions)
        fronts.append((off, ecr, (b.r('dx') << 16) | b.r('ax')))
    for off in cockpit.FRONTIERES:
        if off < 0x20BC0:
            a_ = b.base * 16 + off - 0x1200
            mu.hook_add(UC_HOOK_CODE, fr_entree(off), None, a_, a_)
    a_son = verif_ia.adresse(b, verif_ia.PILOTE_SON)
    mu.hook_add(UC_HOOK_CODE, son_entree, None, a_son, a_son)

    def fr_entree_ovl(off):
        g = fr_entree(off)
        attendu, msq = verif_ia.EXE[off:off + 16], verif_ia._masque(off, 16)

        def f(mu_, adr, taille, x):
            vu = bytes(mu.mem_read(adr, 16))
            if not any(k and vu[j] != attendu[j] for j, k in enumerate(msq)):
                g(mu_, adr, taille, x)
        return f
    fr_poses = set()

    def talon(off):
        """Adresse lineaire du point d'entree resident (talon de VROOMM) de la fonction off d'un
        overlay : passage oblige des appels lointains, a une adresse fixe."""
        for o in verif_ia.OVS:
            for k, e in enumerate(o["entrees"]):
                if o["fichier"] + e == off:
                    return b.base * 16 + o["seg"] * 16 + 0x20 + 5 * k
        return None
    for off in cockpit.FRONTIERES:
        if off >= 0x20BC0 and talon(off):
            mu.hook_add(UC_HOOK_CODE, fr_entree(off), None, talon(off), talon(off))
    for nom in choix:
        off = cockpit.SITES[nom][0]
        if off >= 0x20BC0 and talon(off):
            mu.hook_add(UC_HOOK_CODE, entree(nom, verifier_code=False), None, talon(off), talon(off))

    def accrocher():
        verif_ia._CHARGES.clear()
        for off in cockpit.FRONTIERES:        # (frontieres dans un overlay)
            if off >= 0x20BC0:
                try:
                    adr = verif_ia.adresse(b, off)
                except AssertionError:
                    continue
                if (off, adr) not in fr_poses:
                    fr_poses.add((off, adr))
                    mu.hook_add(UC_HOOK_CODE, fr_entree_ovl(off), None, adr, adr)
        for nom in choix:
            off = cockpit.SITES[nom][0]
            try:
                adr = verif_ia.adresse(b, off)
            except AssertionError:
                continue
            if bytes(mu.mem_read(adr, 3)) != verif_ia.EXE[off:off + 3]:
                continue
            if (nom, adr) not in poses:
                poses.add((nom, adr))
                mu.hook_add(UC_HOOK_CODE, entree(nom), None, adr, adr)
    accrocher()
    b.apres_lecture.append(lambda b_, chemin, *_: accrocher() if "WC.EXE" in str(chemin).upper() else None)
    if prep:
        # pendant la preparation, les overlays se chargent et se deplacent : leurs fonctions
        # (sites et frontieres) sont reconnues a chaque instruction, jusqu'au premier tour (0x6ec4)
        signes = {}
        fonctions_ovl = {n for n in choix if cockpit.SITES[n][0] >= 0x20BC0}
        for off, f in ([(cockpit.SITES[n][0], entree(n, verifier_code=False)) for n in choix]
                       + [(o, fr_entree(o)) for o in cockpit.FRONTIERES]):
            if off >= 0x20BC0:
                signes.setdefault(verif_ia.EXE[off:off + 6], []).append(
                    (verif_ia.EXE[off:off + 24], verif_ia._masque(off), f))

        def partout(mu_, adr, taille, x):
            sp_ = b.r('sp')                 # retours (adresse corrigee si l'overlay a bouge : pile)
            for cle, v in list(attente.items()):
                if v[0] in fonctions_ovl and 4 <= ((sp_ - v[3]) & 0xFFFF) <= 0x20:
                    del attente[cle]
                    comparer(*v)
            for cle, (o_, av_, s0) in list(att_fr.items()):
                if 4 <= ((sp_ - s0) & 0xFFFF) <= 0x20:
                    fr_retour(mu_, cle, taille, x)
            if mu_.mem_read(adr, 1)[0] != 0x55:
                return
            for sig, masque, f in signes.get(bytes(mu_.mem_read(adr, 6)), ()):
                lu = mu_.mem_read(adr, 24)
                if all(lu[k] == sig[k] for k in range(24) if masque[k]):
                    f(mu_, adr, taille, x)
        if fichier:                      # (campagne : crochets partout apres le briefing)
            b.clic(300, 50)
            while b.ticks < verif_ia.PREP_CAMPAGNE:
                b.tick()
        h_glob = mu.hook_add(UC_HOOK_CODE, partout)
        mu.ctl_flush_tb()
        tour = [False]
        a_tour = b.base * 16 + 0x6EC4 - 0x1200
        h_tour = mu.hook_add(UC_HOOK_CODE, lambda *_: tour.__setitem__(0, True), None, a_tour, a_tour)
        reste = "\n".join(lignes[k_clic:]).replace("clic 72 45", "clic %d %d" % ENNEMIS[ennemi])
        if not fichier:
            b.jouer(reste.splitlines()[0])
        while not tour[0] and b.fini is None:
            b.tick()
        mu.hook_del(h_glob)
        mu.hook_del(h_tour)
        if not fichier:
            b.jouer("\n".join(reste.splitlines()[1:]))
    p0, t0 = b.pas, b.ticks
    touches = ["haut", "bas", "gauche", "droite", "+", "-"]
    derniere = [None]
    derniere_n, derniere_r = [None], [None]
    while b.pas < p0 + npas and b.ticks < t0 + 8 * npas and b.fini is None:
        if pause and b.pas % 150 == 75 and derniere[0] != b.pas and not attente:
            derniere[0] = b.pas
            d = b.dgroup()
            if struct.unpack_from("<h", d, 0xC4)[0] == 0:
                mu.mem_write(ds * 16 + 0xC4, struct.pack("<h", 40))
        if nav and b.pas % 100 == 50 and derniere_n[0] != b.pas and not attente:
            derniere_n[0] = b.pas
            d = b.dgroup()
            n_ = struct.unpack_from("<b", d, 0x660D)[0]
            if 0 <= n_ < d[0xBD18]:
                x_, y_, z_ = struct.unpack_from("<3i", d, 0xD263 + 0x19 * n_)
                mu.mem_write(ds * 16 + ia.pv(0), struct.pack("<3i", x_, y_, z_ - 800))
                print(f"  (pas {b.pas} : joueur au point {n_})")
        if radio and b.pas % 60 == 30 and derniere_r[0] != b.pas and not attente:
            derniere_r[0] = b.pas
            d = b.dgroup()
            ks = [k for k in range(1, 10) if struct.unpack_from("<h", d, ia.TYPE + 2 * k)[0] >= 0xC]
            if ks:
                k = rnd.choice(ks)
                mu.mem_write(ds * 16 + 0xD236 + k, bytes([rnd.randint(0, 10)]))
        if b.ticks % 50 == 0:
            accrocher()
        if tir:
            d = b.dgroup()
            ex, ey, cx, cy = (struct.unpack_from("<h", d, a_)[0]
                              for a_ in (ia.ECRAN_X + 2, 0xAD44 + 2, 0x3BE4, 0x3BE6))
            ex, ey = ex + cx, ey + cy
            if ex != -0x7FFF + cx and 0 <= ex < 320 and 0 <= ey < 200:
                b.souris[0], b.souris[1], b.souris[2] = ex, ey, 1 if b.ticks % 30 < 20 else 0
            else:
                b.souris[2] = 0
                if b.ticks % 20 == 0:
                    b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        elif b.ticks % 20 == 0:
            b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        if b.ticks % 41 == 0:
            b.appuyer(rnd.choice(touches), rnd.randint(4, 30))
        b.tick()
    print(f"{ennemi} : {b.pas - p0} pas")
    for nom, (n, f, nm, ex, mus) in stats.items():
        print(f"  {nom:<14} {n:5d} appels, {f} avec ecart" + (f", {nm} non modelises ({ex})" if nm else "")
              + (f", {mus} avec la musique" if mus else ""))
    import pilotes
    print("  pilotes :", dict(pilotes.COMPTE))


if __name__ == "__main__":
    main()
