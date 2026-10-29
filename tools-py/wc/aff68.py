#!/usr/bin/env python3
# Affichage du vol en 68030 (src/pilotes.i, texte.i, cockpit.i, instruments.i, depart.i, avec la
# logique : vol.i, ia.i, combat.i, boucle.i, mission.i, et echelle.i en 8 bits) execute dans
# Unicorn et compare au monde du Falcon en Python (monde.py) : meme etat de depart (WC.EXE du
# joueur), memes entrees ; apres l'etape du TrainSim puis apres chaque tour : DGROUP (ordre 68000,
# etat68.convertir), ecran et tampon de la vue (index), tas lointain, DAC.
#   aff68.py [ADVERSAIRE [TOURS [GRAINE]]] [-i FICHIER.png] (ecran du 68030 a la fin ; ADVERSAIRE :
#   0 a 3, ou c : mission de la campagne, monde.CAMPAGNE) ; SAUT=n : une
#   image sur n tours (tours sans image : m.sauter / aff_sauter des deux cotes) ; NAV=n : tous les n
#   tours, joueur place pres du point de navigation choisi (660D : arrivee 0x22bb7) ; RADIO=n : tous
#   les n tours, message radio en attente (D236 + k) pour un vaisseau au hasard (0x26230). Horloge de
#   l'original (84B4, ticks de 60 Hz) : 2,4 par tour, comme VOL.PRG. CAS_NAV=n (campagne) : apres
#   l'etape, n arrivees a un point de navigation (0x22bb7) appelees directement sur des etats forces
#   (point, choisi, visites, groupe, vaisseaux du point, mode 10, force), puis l'ecran de droite
#   redessine (0x24a1f, deux images : clignotement), compares au modele. BRIEFING=1 (campagne) : apres
#   l'etape, les repliques du briefing (briefing.py), une par une.
#   Campagne, fin du vol avec AE = 4 : la mort (mission.F_3b300 / mort.i), ses images, l'etat et les pas
#   du fondu (mission.fondu) compares. CINE=dossier : aussi les images differentes (les deux) ;
#   PLAGES=1 : plages des ecarts du DGROUP. EJECT=n : Ctrl E au tour n ; fin du vol avec AE = 2 :
#   l'ejection (mission.F_3b960 / ejection.i), 0x249ea, le pilote perdu (AE = 3 : F_3be82), compares ;
#   PERDU=1 : AE = 3 force apres 0x249ea (le pilote est perdu). APPONT=n : au tour n, joueur devant le
#   porte-avions (verif_ia -l) ; fin du vol avec AE = 1 : l'appontage (mission.F_3c22e / appontage.i),
#   le debriefing, la fin de la mission ; FIN_SERIE=n : derniere mission de la serie, n points cumules ;
#   AILIER_MORT=p : ailier p mort pendant la mission (puis ses funerailles). Mort du joueur (AE = 4) :
#   ensuite la fin de la mission (0x3f63c) et les funerailles (funerailles.py / funerailles.i).
# Binaire brut (une seule section, a $1000) dans build/u68/ ; images.bin : make_images.py.
import random
import struct
import subprocess
import sys
from pathlib import Path

from unicorn import Uc, UcError, UC_ARCH_M68K, UC_MODE_BIG_ENDIAN, UC_HOOK_MEM_WRITE
from unicorn.m68k_const import (UC_CPU_M68K_M68030, UC_M68K_REG_A5, UC_M68K_REG_A7,
                                UC_M68K_REG_D0, UC_M68K_REG_PC)

sys.path.insert(0, str(Path(__file__).parent))
import etat68  # noqa: E402
import etat_depart  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import monde  # noqa: E402
import test_ia68  # noqa: E402
import vol  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
DOSSIER = RACINE / "build/u68"
MODULES = ["vol.i", "ia.i", "combat.i", "boucle.i", "mission.i", "asteroides.i", "echelle.i", "pilotes.i",
           "texte.i", "cockpit.i", "instruments.i", "depart.i", "carte.i", "briefing.i", "autopilote.i", "mort.i", "ejection.i", "appontage.i", "debriefing.i", "fin_mission.i", "funerailles.i", "title_menu.i", "trainsim.i", "bar.i", "barracks.i", "radio.i"]
SYMS = ["aff_cine", "aff_fondu_vu", "aff_images", "aff_ecran", "aff_vue", "aff_tas", "aff_carte", "aff_dac", "si_6e29",
        "nm_code", "aff_script", "aff_proche", "aff_loin", "aff_sauter", "vol_rapide"]
DGROUP, ECRAN, VUE, TAS, CARTE, IMAGES, SCRIPT = (0x200000, 0x210000, 0x220000, 0x230000,
                                                  0x240000, 0x300000, 0xA00000)
PILE, RETOUR = 0xFFFF0, 0xF00
OPS = {"init": 0, "etape": 1, "tour": 2, "mission": 3, "briefing": 4, "pas": 5, "mort": 6, "ejection": 7, "perdu": 8, "appontage": 9,
       "debrief_debut": 10, "debrief_rep": 11, "debrief_fin": 12,
       "fm_avant": 13, "fm_apres": 14, "fm_fin": 15, "fu_debut": 16, "fu_cer": 17, "fu_fin": 18, "fm_suiv": 19}

ENTREE = """
	org	$1000
	bra.w	aff_entree
	dc.l	{syms}
; d0 = operation : 0 init (init_affichage, init_ecran), 1 etape du TrainSim, 2 tour de boucle,
; 3 mission de la campagne (monde.CAMPAGNE), 4 replique d1 du briefing de la mission preparee (0 : ecran
; efface d'abord), 5 un pas du briefing (brief_pas -> d0)
aff_cine:				; (image d'une cinematique : CINE=dossier)
	rts
aff_fondu:				; (fondu de la mort : chaque pas compare a mission.fondu)
	movem.l	d0-d7/a0-a4,-(sp)
	bsr	fondu_debut
	bsr	aff_fondu_vu		; (depart)
.l:	bsr	fondu_pas
	beq.s	.f
	bsr	aff_fondu_vu
	bra.s	.l
.f:	movem.l	(sp)+,d0-d7/a0-a4
	rts
aff_fondu_vu:
	rts
aff_entree:
	move.l	sp,nm_sp
	move.l	#.r,nm_retour
	clr.w	nm_code
	move.l	#.son,crochet_son
	move.l	#aff_crochet,crochet_affichage
	move.l	#aff_crochet_r,crochet_rapide
	move.l	#aff_cine,crochet_image
	move.l	#aff_fondu,crochet_fondu
	move.l	#.ent,crochet_entree
	tst.w	d0
	bne.s	.e
	bsr	vol_facteurs_prets
	bsr	init_affichage
	bsr	init_ecran
	move.w	$8501(a5),si_6e29
	rts
.e:	cmp.w	#19,d0
	bne.s	.e15
	bra	fm_suivante
.e15:	cmp.w	#15,d0
	bne.s	.e16
	bra	F_3f63c
.e16:	cmp.w	#16,d0
	bne.s	.e17
	move.w	d1,d0
	bra	fu_debut
.e17:	cmp.w	#17,d0
	bne.s	.e18
	bra	fu_ceremonie
.e18:	cmp.w	#18,d0
	bne.s	.e13
	bra	fu_salves
.e13:	cmp.w	#13,d0
	bne.s	.e14
	bra	fm_avant_debrief
.e14:	cmp.w	#14,d0
	bne.s	.e10
	move.w	d1,d0
	bra	fm_apres_debrief
.e10:	cmp.w	#10,d0
	bne.s	.e11
	move.w	d1,d0			; (debriefing : d1 = serie << 8 | numero)
	lsr.w	#8,d0
	and.w	#$ff,d1
	bra	debrief_debut
.e11:	cmp.w	#11,d0
	bne.s	.e12
	move.w	d1,d0
	bra	debrief_replique
.e12:	cmp.w	#12,d0
	bne.s	.e9
	bra	debrief_fin
.e9:	cmp.w	#9,d0
	bne.s	.e8
	bra	F_appontage		; (appontage : 0x3f459, 0x3c22e)
.e8:	cmp.w	#8,d0
	bne.s	.e7
	bra	F_3be82			; (pilote perdu)
.e7:	cmp.w	#7,d0
	bne.s	.e6
	bsr	F_3b960			; (ejection, puis 0x249ea : pilote recupere ou perdu)
	bra	F_249ea
.e6:	cmp.w	#6,d0
	bne.s	.e5
	bra	F_3b300
.e5:	cmp.w	#5,d0
	bne.s	.e4
	bra	brief_pas
.e4:	cmp.w	#4,d0
	bne.s	.e0
	move.w	d1,-(sp)
	bne.s	.b0
	moveq	#{serie},d0
	moveq	#{numero},d1
	bsr	brief_preparer
	bsr	brief_debut
.b0:	moveq	#{serie},d0
	moveq	#{numero},d1
	bsr	brief_mission
	move.w	(sp)+,d0
	bra	brief_jouer
.e0:	cmp.w	#3,d0
	bne.s	.e1
	moveq	#{serie},d0
	moveq	#{numero},d1
	bra	F_mission
.e1:	cmp.w	#1,d0
	bne.s	.t
	bra	F_etape_trainsim
.t:	bra	tour_de_boucle
.r:	rts
.son:	moveq	#0,d0
	rts
.ent:	move.l	aff_script,a1		; (comme IAT : entrees scriptees)
	cmp.w	#ENT_CLAVIER,d0
	bne.s	.p
	move.l	(a1)+,(a0)
	moveq	#0,d0
	bra.s	.f
.p:	cmp.w	#ENT_PEEK,d0
	beq.s	.ev
	cmp.w	#ENT_POLL,d0
	bne.s	.x
.ev:	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.w	-16(a1),d0
	bra.s	.f
.x:	cmp.w	#ENT_ETAT,d0
	bne.s	.j
	move.w	(a1)+,d0
	bra.s	.f
.j:	moveq	#0,d0
	rts
.f:	move.l	a1,aff_script
	rts
"""


def sans_sections(f, bss):
    out, dans_bss = [], False
    for ligne in Path(f).read_text().splitlines():
        if ligne.startswith("\tsection"):
            dans_bss = "bss" in ligne
            continue
        if ligne.startswith("\tinclude\t"):
            out += sans_sections(RACINE / "src" / ligne.split('"')[1], bss)
            continue
        (bss if dans_bss else out).append(ligne)
    return out


def assembler():
    DOSSIER.mkdir(parents=True, exist_ok=True)
    bss = ["aff_script:\tds.l\t1"]
    corps = []
    for m in MODULES:
        corps += sans_sections(RACINE / "src" / m, bss)
    defs = "".join(f"{d.split('=')[0]}\tequ\t{d.split('=')[1] if '=' in d else 1}\n"
                   for d in __import__("os").environ.get("DEFS", "").split(",") if d)   # (NOM ou NOM=valeur)
    src = (defs + "AFFICHAGE\tequ\t1\nECH_BPP\tequ\t1\nECH_LIGNE\tequ\t320\n"
           + ENTREE.format(syms=",".join(SYMS), serie=monde.CAMPAGNE[0], numero=monde.CAMPAGNE[1]) + "\n".join(corps)
           + "\n\tdata\ndonnees_mission:\n\tincbin\t\"mission.bin\"\n\teven\n" + "\n".join(bss) + "\n\teven\nfin_binaire:\n")
    (DOSSIER / "aff_u.s").write_text(src.replace("\tdata\n", "\teven\n"))
    r = subprocess.run([str(RACINE / "tools/bin/vasmm68k_mot"), "-m68030", "-Fbin", "-quiet",
                        "-I", str(RACINE / "build/data"), "-L", str(DOSSIER / "aff_u.lst"),
                        "-o", str(DOSSIER / "aff_u.bin"), str(DOSSIER / "aff_u.s")],
                       capture_output=True, text=True)
    if r.returncode:
        print(r.stdout[-6000:], r.stderr[-6000:])
        sys.exit(1)
    return (DOSSIER / "aff_u.bin").read_bytes()


def symboles():
    """Etiquettes du listing (adresse, nom), par adresse : pour situer un PC."""
    import re
    t, dans, etiq = [], False, set()
    for ligne in (DOSSIER / "aff_u.lst").read_text(errors="replace").splitlines():
        if ligne.startswith("Symbols by value:"):
            dans = True
        elif dans and len(ligne) > 9 and ligne[8] == " ":
            a = int(ligne[:8], 16)
            if 0x1000 <= a < DGROUP and (ligne[9:] in etiq or "." in ligne[9:]):
                t.append((a, ligne[9:]))     # (pas les constantes equ de meme valeur)
        elif not dans:
            m = re.search(r"\s\d+: ([A-Za-z_]\w*):", ligne)
            if m:
                etiq.add(m.group(1))
    return sorted(t)


def lieu(syms, pc):
    import bisect
    k = bisect.bisect_right(syms, (pc, "\xff")) - 1
    return f"{syms[k][1]}+{pc - syms[k][0]:#x}" if k >= 0 else hex(pc)


class ModeleDSP:
    """Port hote du DSP pour DEFS=DSP_GEOM : le programme geom.a56 (commande 7, un tour de projection)
    remplace par son modele (test_geom.projeter) ; le 68030 lit et ecrit HOTE_ISR / HOTE_DATA."""

    def __init__(self):
        import collections
        import test_geom
        self.tg = test_geom
        self.t = test_geom.tables()
        self.sortie = collections.deque()
        self.mots, self.etat = [], "cmd"
        self.n = 0                                  # objets projetes

    @staticmethod
    def valeur(h, b):
        return vol_s32(((h & 0xFF) << 24) | b)

    def recevoir(self, w):
        if self.etat == "cmd":
            if w == 7:
                self.etat, self.mots = "entete", []
            return
        self.mots.append(w)
        if self.etat == "entete" and len(self.mots) == 24:
            v = [self.valeur(self.mots[2 * k], self.mots[2 * k + 1]) for k in range(12)]
            self.lim, self.k, self.l16, self.cam = v[0], v[1], v[2], v[3:]
            self.etat, self.mots = "obj", []
        elif self.etat == "obj":                    # (format empaquete : 6 mots)
            if len(self.mots) == 1 and w == 0xFFFFFF:
                self.etat = "cmd"
            elif len(self.mots) == 6:
                m = self.mots
                hauts = [(m[4] >> 16) & 0xFF, (m[4] >> 8) & 0xFF, m[4] & 0xFF]
                v = [self.valeur(hauts[k], m[1 + k]) for k in range(3)]
                r = m[5] - (1 << 24) if m[5] & 0x800000 else m[5]
                rep = self.tg.projeter(self.t, m[0] >> 16, v, vol_s32(r << 8), m[0] & 0xFFFF,
                                       self.lim, self.k, self.l16, self.cam)
                self.sortie.extend(x & 0xFFFFFF for x in rep)
                self.n += 1
                self.mots = []

    def ecrire(self, mu, acces, a, n, v, _):
        if a == 0xFFFFA204 and n == 4:
            self.recevoir(v & 0xFFFFFF)

    def lire(self, mu, acces, a, n, v, _):
        if a == 0xFFFFA202:
            mu.mem_write(0xFFFFA202, bytes([2 | (1 if self.sortie else 0)]))
        elif a == 0xFFFFA204:
            w = self.sortie.popleft() if self.sortie else 0
            mu.mem_write(0xFFFFA204, struct.pack(">L", w))


def vol_s32(x):
    x &= 0xFFFFFFFF
    return x - (1 << 32) if x & 0x80000000 else x


class Aff68:
    def __init__(self, dgroup68):
        code = assembler()
        assert 0x1000 + len(code) < DGROUP
        self.mu = mu = Uc(UC_ARCH_M68K, UC_MODE_BIG_ENDIAN)
        mu.ctl_set_cpu_model(UC_CPU_M68K_M68030)
        mu.mem_map(0, 0x1000000)
        mu.mem_write(0x1000, code)
        self.adr = dict(zip(SYMS, struct.unpack(f">{len(SYMS)}L", code[4:4 + 4 * len(SYMS)])))
        images = (RACINE / "build/data/images.bin").read_bytes()
        assert IMAGES + len(images) <= SCRIPT, "images.bin deborde sur SCRIPT"
        mu.mem_write(IMAGES, images)
        for nom, v in (("aff_images", IMAGES), ("aff_ecran", ECRAN), ("aff_vue", VUE),
                       ("aff_tas", TAS), ("aff_carte", CARTE)):
            mu.mem_write(self.adr[nom], struct.pack(">L", v))
        mu.mem_write(DGROUP, dgroup68)
        rapide = __import__("os").environ.get("RAPIDE", "1") == "1"   # chemins 64 bits (68030)
        mu.mem_write(self.adr["vol_rapide"], bytes([1 if rapide else 0]))
        mu.mem_write(RETOUR, b"\x4e\x71")
        if "DSP_GEOM" in __import__("os").environ.get("DEFS", ""):     # projection sur le DSP (modele)
            from unicorn import UC_HOOK_MEM_READ
            mu.mem_map(0xFFFFA000, 0x1000)
            self.dsp = ModeleDSP()
            mu.hook_add(UC_HOOK_MEM_READ, self.dsp.lire, begin=0xFFFFA202, end=0xFFFFA207)
            mu.hook_add(UC_HOOK_MEM_WRITE, self.dsp.ecrire, begin=0xFFFFA204, end=0xFFFFA207)
            dg = {n: a for a, n in symboles()}["dsp_geom"]
            mu.mem_write(dg, b"\x01")
        self.pas = 0
        # images d'une cinematique (pilote automatique) : ecran du 68030 compare a celui du modele
        # (images_modele, rempli par Monde.image) ; CINE=dossier : une image sur dix en PNG
        cine = __import__("os").environ.get("CINE")
        self.images_modele, self.cine_ecarts = [], []
        from unicorn import UC_HOOK_CODE
        self.cine_n = n = [0]

        def image(mu_, adr, taille, _):
            e = self.lire(ECRAN, 64000)
            if n[0] < len(self.images_modele):
                d = sum(1 for a, b in zip(e, self.images_modele[n[0]]) if a != b)
                if d:
                    self.cine_ecarts.append((n[0], d))
                    if cine:                    # (image differente : les deux en PNG)
                        from PIL import Image
                        pal = bytes(min(255, v * 4 + v // 16) for v in self.lire(self.adr["aff_dac"], 768))
                        for nom, octets in (("68", e), ("mod", self.images_modele[n[0]])):
                            im = Image.frombytes("P", (320, 200), bytes(octets))
                            im.putpalette(pal)
                            im.save(Path(cine) / f"ecart_{n[0]:03d}_{nom}.png")
            n[0] += 1
            if cine and n[0] % 10 == 1:
                from PIL import Image
                im = Image.frombytes("P", (320, 200), e)
                im.putpalette(bytes(min(255, v * 4 + v // 16) for v in self.lire(self.adr["aff_dac"], 768)))
                im.save(Path(cine) / f"cine_{n[0]:03d}.png")
        mu.hook_add(UC_HOOK_CODE, image, None, self.adr["aff_cine"], self.adr["aff_cine"])
        self.fondu = f = {"ref": None, "k": 0, "ecarts": 0}     # (fondu : pas compares au modele)

        def fondu(mu_, adr, taille, _):
            dac = self.lire(self.adr["aff_dac"], 768)
            if f["ref"] is None:
                import mission
                f["ref"] = mission.fondu(dac, self.lire(ECRAN, 64000), self.lire(DGROUP + 0x2E16, 1)[0])
                f["k"], f["ecarts"] = 0, 0
                return
            if f["k"] >= len(f["ref"]) or f["ref"][f["k"]] != dac:
                f["ecarts"] += 1
            f["k"] += 1
        mu.hook_add(UC_HOOK_CODE, fondu, None, self.adr["aff_fondu_vu"], self.adr["aff_fondu_vu"])
        garde = __import__("os").environ.get("GARDE")       # GARDE=debut-fin (DGROUP) : ecritures
        if garde:
            lo, hi = (int(x, 16) for x in garde.split("-"))
            syms = symboles()

            def ecrit(mu, acces, a, n, v, _):
                pc = mu.reg_read(UC_M68K_REG_PC)
                print(f"  ecriture {a - DGROUP:04X} ({n}) = {v & ((1 << 8 * n) - 1):x} : {lieu(syms, pc)}")
            mu.hook_add(UC_HOOK_MEM_WRITE, ecrit, begin=DGROUP + lo, end=DGROUP + hi)

    def appel(self, op, script=b"", d1=0):
        mu = self.mu
        from unicorn.m68k_const import UC_M68K_REG_D1
        mu.reg_write(UC_M68K_REG_D1, d1)
        mu.mem_write(SCRIPT, script + bytes(64))
        mu.mem_write(self.adr["aff_script"], struct.pack(">L", SCRIPT))
        mu.mem_write(PILE, struct.pack(">L", RETOUR))
        mu.reg_write(UC_M68K_REG_A7, PILE)
        mu.reg_write(UC_M68K_REG_A5, DGROUP)
        mu.reg_write(UC_M68K_REG_D0, OPS[op])
        try:
            mu.emu_start(0x1000, RETOUR, count=200_000_000)
        except UcError as e:
            raise RuntimeError(f"{op} : {e} (pc {mu.reg_read(UC_M68K_REG_PC):#x})")
        return struct.unpack(">h", mu.mem_read(self.adr["nm_code"], 2))[0]

    def fonction(self, nom, **regs):
        """Appel direct d'une routine (registres d0..a6 donnes en mots longs) -> d0."""
        from unicorn import m68k_const as K
        mu = self.mu
        if not hasattr(self, "syms"):
            self.syms = {n: a for a, n in symboles()}
        mu.mem_write(PILE, struct.pack(">L", RETOUR))
        mu.reg_write(UC_M68K_REG_A7, PILE)
        mu.reg_write(UC_M68K_REG_A5, DGROUP)
        for r, v in regs.items():
            mu.reg_write(getattr(K, "UC_M68K_REG_" + r.upper()), v & 0xFFFFFFFF)
        mu.emu_start(self.syms[nom], RETOUR, count=50_000_000)
        return mu.reg_read(UC_M68K_REG_D0)

    def ecrire_var(self, nom, v, f=">h"):
        if not hasattr(self, "syms"):
            self.syms = {n: a for a, n in symboles()}
        self.mu.mem_write(self.syms[nom], struct.pack(f.upper(), v & (0xFFFF if "h" in f.lower() else 0xFFFFFFFF)))

    def lire(self, a, n):
        return bytes(self.mu.mem_read(a, n))


def ecarts(nom, a, b, sortie, base=0, pas=None):
    d = [k for k in range(min(len(a), len(b))) if a[k] != b[k]]
    if d:
        if pas:
            ex = ", ".join(f"({(k % pas)},{k // pas}) {a[k]:02x}/{b[k]:02x}" for k in d[:8])
        else:
            ex = ", ".join(f"{base + k:04X} {a[k]:02x}/{b[k]:02x}" for k in d[:12])
        sortie.append(f"  {nom} : {len(d)} octets ({ex})")
        if __import__("os").environ.get("PLAGES") and not pas:     # (PLAGES=1 : plages d'ecarts)
            pl = []
            for k in d:
                if pl and k - pl[-1][1] <= 8:
                    pl[-1][1] = k
                else:
                    pl.append([k, k])
            sortie.append("    plages : " + " ".join(f"{base + x:04X}-{base + y:04X}" for x, y in pl[:40]))
    return len(d)


def placer_appontage(m, u):
    """Joueur devant le porte-avions (classe 8 parmi 0-9) a son rayon + 400, face a lui, immobile ;
    B8 / C9C = 1 (comme verif_ia -l) : dans le modele et dans le 68030 (ordre 68000)."""
    c = [m.o(ia.CLASSE, s) for s in range(10)].index(8)
    av, r = m.vec(ia.AVANT + 12 * c), m.o(ia.RAYON, c)
    vecs = {ia.POS: [ia.s32(p + x * (r + 400)) for p, x in zip(m.vec(ia.pv(c)), av)],
            ia.DROITE: [-x for x in m.vec(ia.DROITE + 12 * c)], ia.HAUT: m.vec(ia.HAUT + 12 * c),
            ia.AVANT: [-x for x in av], ia.VIT: [0, 0, 0]}
    for a, v in vecs.items():
        m.svec(a, v)
        u.mu.mem_write(DGROUP + a, struct.pack(">3i", *v))
    m.sw(0xB8, 1)
    u.mu.mem_write(DGROUP + 0xB8, struct.pack(">h", 1))
    m.sb(0xC9C, 1)
    u.mu.mem_write(DGROUP + 0xC9C, b"\x01")


def comparer(m, u, quand, vues=False):
    """Ecarts entre le monde Python m et le 68030 u (68030 / Python) ; vues : etat68.convertir."""
    s = []
    attendu = etat68.convertir(bytes(m.d[:0x10000]), vues=vues)
    if vues and getattr(m, "vues_capsule", None):   # (table des vues de la capsule : des mots)
        a, n = m.vues_capsule
        attendu = bytearray(attendu)
        for k in range(a, a + n, 2):
            attendu[k:k + 2] = m.d[k:k + 2][::-1]
        attendu = bytes(attendu)
    obtenu = u.lire(DGROUP, 0x10000)
    ecarts("DGROUP", obtenu, attendu, s)
    ecarts("ecran", u.lire(ECRAN, 64000), bytes(m.ram[0xA0000:0xA0000 + 64000]), s, pas=320)
    v = monde.VUE_SEG * 16
    ecarts("vue", u.lire(VUE, 320 * 105), bytes(m.ram[v:v + 320 * 105]), s, pas=320)
    t = monde.TAS_LOIN * 16
    ecarts("tas lointain", u.lire(TAS, 0x10000), bytes(m.ram[t:t + 0x10000]), s, base=t)
    ecarts("DAC", u.lire(u.adr["aff_dac"], 768), bytes(m.dac), s)
    if s:
        print(f"{quand} :")
        print("\n".join(s))
        d = __import__("os").environ.get("ECARTS")     # (ECARTS=dossier : les deux ecrans en PNG)
        if d:
            from PIL import Image
            pal = bytes(min(255, x * 4 + x // 16) for x in m.dac)
            for nom, im in (("68030", u.lire(ECRAN, 64000)), ("python", bytes(m.ram[0xA0000:0xA0000 + 64000]))):
                i = Image.frombytes("P", (320, 200), im)
                i.putpalette(pal)
                i.save(Path(d) / f"{quand}_{nom}.png")
    return not s


def main():
    a = sys.argv[1:]
    image = None
    if "-i" in a:                       # -i FICHIER.png : ecran du 68030 a la fin
        k = a.index("-i")
        image = a[k + 1]
        del a[k:k + 2]
    adv = monde.adversaire(a[0]) if a else 0
    tours = int(a[1]) if len(a) > 1 else 20
    graine = int(a[2]) if len(a) > 2 else 1
    exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
    m = monde.Monde(etat_depart.etat_falcon(exe, adv), vol.Tables.depuis_exe(exe))
    u = Aff68(etat68.convertir(bytes(m.d[:0x10000])))
    monde.init_ecran(m)
    m.si_6e29 = m.w(0x8501) & 0xFFFF
    nm = u.appel("init")
    if nm or not comparer(m, u, "init"):
        print("init : branche non modelisee", nm) if nm else None
        return 1
    print("init : 0 ecart")
    if __import__("os").environ.get("MENU"):
        return menu_case(m, u)
    if __import__("os").environ.get("NEW_CAMPAIGN"):
        return new_campaign_case(m, u)
    if __import__("os").environ.get("BAR"):
        return bar_case(m, u)
    if __import__("os").environ.get("BARRACKS"):
        return barracks_case(m, u)
    if __import__("os").environ.get("FORCED"):      # FORCED=1 : TrainSim stage 2 of a new campaign
        for a, v in ((0x3004, 1), (0x3079, 2), (0xC178, 0x10)):   # (3004 : the wave forced ; C178 :
                                                                   #  as the title leaves it)
            m.sw(a, v)
            u.mu.mem_write(DGROUP + a, struct.pack(">h", v))
    monde.depart(m, adv)
    nm = u.appel("etape" if adv is not None else "mission")
    if nm or not comparer(m, u, "etape"):
        print("etape : branche non modelisee", nm) if nm else None
        return 1
    print("etape : 0 ecart")
    if __import__("os").environ.get("BRIEFING"):
        return briefing_cas(m, u)
    if __import__("os").environ.get("CAS_NAV"):
        return cas_nav(m, u, int(__import__("os").environ["CAS_NAV"]), graine)
    script = test_ia68.script_entrees(random.Random(graine), tours)
    if __import__("os").environ.get("AUTO"):     # AUTO=n : touche A (pilote automatique) au tour n
        n = int(__import__("os").environ["AUTO"])
        for t, code in ((n, 0x1E), (n + 1, 0x9E)):
            if t < tours:
                clavier, peek, etats, evs = script[t]
                evs = [e for e in evs if e[0] != 3]
                evs.insert(0, (3, code, 0, evs[-1][3], evs[-1][4], 0, 160, 80))
                script[t] = (clavier, peek, etats, evs)
    if __import__("os").environ.get("EJECT"):    # EJECT=n : Ctrl E (ejection) au tour n
        n = int(__import__("os").environ["EJECT"])
        for t, code in ((n, 0x12), (n + 1, 0x92)):
            if t < tours:
                clavier, peek, etats, evs = script[t]
                evs = [e for e in evs if e[0] != 3]
                evs.insert(0, (3, code, 0, evs[-1][3], evs[-1][4], 0, 160, 80))
                script[t] = ((1, 0, 0), peek, etats, evs)
    if __import__("os").environ.get("KEYS"):     # KEYS="t:code,..." : key code (hex) at turn t
        for e in __import__("os").environ["KEYS"].split(","):
            n, c = int(e.split(":")[0]), int(e.split(":")[1], 16)
            for t, code in ((n, c), (n + 1, c | 0x80)):
                if t < tours:
                    clavier, peek, etats, evs = script[t]
                    evs = [e_ for e_ in evs if e_[0] != 3]
                    evs.insert(0, (3, code, 0, evs[-1][3], evs[-1][4], 0, 160, 80))
                    script[t] = ((0, 0, 0), peek, etats, evs)
    saut = int(__import__("os").environ.get("SAUT", "1"))   # SAUT=n : une image sur n tours
    env = __import__("os").environ
    nav, radio = int(env.get("NAV", "0")), int(env.get("RADIO", "0"))
    appont = int(env["APPONT"]) if env.get("APPONT") else None
    rnd = random.Random(graine + 100)
    for t in range(tours):
        h = (t + 1) * 12 // 5
        m.sl(0x84B4, h)
        u.mu.mem_write(DGROUP + 0x84B4, struct.pack(">L", h))
        if appont is not None and t == appont:      # APPONT=n : joueur devant le porte-avions
            placer_appontage(m, u)
            if env.get("AILIER_MORT"):              # AILIER_MORT=p : ailier p mort pendant la
                p = int(env["AILIER_MORT"])         #  mission (9E42 ; C260 + 2 p : 4 serie + mission)
                for a, v in ((0x9E42, 1), (0xC260 + 2 * p, m.b(0xC256) * 4 + m.b(0xC255))):
                    m.sw(a, v)
                    u.mu.mem_write(DGROUP + a, struct.pack(">h", v))
            if env.get("FIN_SERIE"):                # FIN_SERIE=n : derniere mission de la serie,
                serie = (m.w(0x9A88) + (m.b(0xC256) - 1) * 0x5A) & 0xFFFF   # n points cumules
                m.sb(0xC255, m.b(serie + 2) - 1)
                u.mu.mem_write(DGROUP + 0xC255, bytes([m.d[0xC255]]))
                m.sw(0xC280, int(env["FIN_SERIE"]))
                u.mu.mem_write(DGROUP + 0xC280, struct.pack(">h", int(env["FIN_SERIE"])))
        if nav and t % nav == nav // 2:
            n = m.b(0x660D)
            if 0 <= n < m.b(0xBD18):
                x, y, z = m.vec(0xD263 + 0x19 * n)
                v = [x, y, ia.s32(z - 800)]
                m.svec(ia.pv(0), v)
                u.mu.mem_write(DGROUP + ia.pv(0), struct.pack(">3l", *v))
                print(f"  (tour {t} : joueur au point {n})")
        if radio and t % radio == radio // 2:
            ks = [k for k in range(1, 10) if m.w(ia.TYPE + 2 * k) >= 0xC]
            if ks:
                k, msg = rnd.choice(ks), rnd.randint(0, 10)
                m.sb(0xD236 + k, msg)
                u.mu.mem_write(DGROUP + 0xD236 + k, bytes([msg]))
        m.sauter = t % saut != saut - 1
        u.mu.mem_write(u.adr["aff_sauter"], bytes([1 if m.sauter else 0]))
        u.images_modele.clear()
        u.cine_n[0] = 0
        m.image = lambda: u.images_modele.append(bytes(m.ram[0xA0000:0xA0000 + 64000]))
        m.tour(script[t])
        try:
            r = ia.tour_de_boucle(m)
        except ia.NonModelise as e:
            print(f"tour {t} : modele : {e}")
            return 0
        u.cine_ecarts.clear()
        nm = u.appel("tour", test_ia68.coder_script([script[t]]))
        if u.images_modele:
            print(f"  (tour {t} : cinematique, {len(u.images_modele)} images,"
                  f" {len(u.cine_ecarts)} differentes)" + (f" : {u.cine_ecarts[:4]}" if u.cine_ecarts else ""))
            if u.cine_ecarts:
                return 1
        if nm or not comparer(m, u, f"tour {t}"):
            print(f"tour {t} : branche non modelisee {nm}") if nm else None
            return 1
        if r:
            print("fin du vol, AE =", r, "3079 =", m.w(0x3079), "307B =", m.w(0x307B))
            fin_ts = env.get("TS_END")
            if fin_ts and adv is not None:   # TS_END=victory / game_over : TrainSim cinematic
                import trainsim as TS
                u.images_modele.clear()
                u.cine_n[0] = 0
                u.cine_ecarts.clear()
                try:
                    (TS.victory if fin_ts == "victory" else TS.game_over)(m)
                except ia.NonModelise as e:
                    print(fin_ts, ": modele :", e)
                    return 1
                u.fonction("ts_victory" if fin_ts == "victory" else "ts_game_over")
                print(f"  ({fin_ts} : {len(u.images_modele)} images, 68030 {u.cine_n[0]}, {len(u.cine_ecarts)} differentes)")
                if u.cine_ecarts or u.cine_n[0] != len(u.images_modele) or not comparer(m, u, fin_ts, vues=True):
                    print(f"{fin_ts} : ecarts {u.cine_ecarts[:4]}")
                    return 1
                print(fin_ts, ": 0 ecart")
            if r == 4 and adv is None:       # campagne : mort du joueur (0x3b300)
                import mission
                u.images_modele.clear()
                u.cine_n[0] = 0
                u.cine_ecarts.clear()
                try:
                    mission.F_3b300(m)
                except ia.NonModelise as e:
                    print("mort : modele :", e)
                    return 1
                nm = u.appel("mort")
                print(f"  (mort : cinematique, {len(u.images_modele)} images,"
                      f" {len(u.cine_ecarts)} differentes)" + (f" : {u.cine_ecarts[:4]}" if u.cine_ecarts else ""))
                fd = u.fondu
                fd_ok = fd["ref"] is not None and fd["k"] == len(fd["ref"]) and not fd["ecarts"]
                print(f"  (mort : fondu, {fd['k']} pas sur {len(fd['ref'] or [])}, {fd['ecarts']} differents)")
                if nm or not comparer(m, u, "mort", vues=True) or u.cine_ecarts or not fd_ok:
                    print(f"mort : branche non modelisee {nm}") if nm else None
                    return 1
                print("mort : 0 ecart")
                mission.F_3f63c(m)
                nm = u.appel("fm_fin")
                if nm or not comparer(m, u, "fin de la mission", vues=True):
                    print(f"fin de la mission : branche non modelisee {nm}") if nm else None
                    return 1
                if funerailles_cas(m, u, 1):
                    return 1
            if r == 1 and adv is None:       # campagne : appontage (0x3f459, 0x3c22e)
                import mission
                u.images_modele.clear()
                u.cine_n[0] = 0
                u.cine_ecarts.clear()
                try:
                    mission.F_3f459(m)
                    mission.F_3c22e(m, m.w(0x662E))
                    m.sw(0xAE, 0)
                    m.sw(0x662E, -1)
                    mission.F_3f63c(m)
                    mission.F_39c55(m, mission.F_6f38(m))
                    a_b = (m.b(0xC256), m.b(0xC255))
                    mission.F_40143(m)
                    mission.F_40301(m)
                except ia.NonModelise as e:
                    print("appontage : modele :", e)
                    return 1
                nm = u.appel("appontage")
                print(f"  (appontage, debriefing, fin de la mission : {len(u.images_modele)} images, {len(u.cine_ecarts)} differentes)"
                      + (f" : {u.cine_ecarts[:4]}" if u.cine_ecarts else ""))
                if nm or not comparer(m, u, "appontage", vues=True) or u.cine_ecarts:
                    print(f"appontage : branche non modelisee {nm}") if nm else None
                    return 1
                print(f"  (bilan : serie {m.b(0xC256)}, mission {m.b(0xC255)}, classe {m.w(0xC242)}, 3008"
                      f" {m.w(0x3008)}, 300A {m.w(0x300A)}, medaille 3006 {m.w(0x3006)}, C27C {m.w(0xC27C)})")
                print("appontage : 0 ecart")
                if debriefing_cas(m, u, *a_b):
                    return 1
            if r == 2 and adv is None:       # campagne : ejection (0x3b960), 0x249ea, pilote perdu
                import mission
                u.images_modele.clear()
                u.cine_n[0] = 0
                u.cine_ecarts.clear()
                try:
                    mission.F_3b960(m)
                    mission.F_249ea(m)
                except ia.NonModelise as e:
                    print("ejection : modele :", e)
                    return 1
                nm = u.appel("ejection")
                if not nm and __import__("os").environ.get("PERDU"):   # PERDU=1 : AE = 3 force (porte-
                    m.sw(0xAE, 3)                                     #  avions detruit) : pilote perdu
                    u.mu.mem_write(DGROUP + 0xAE, b"\x00\x03")
                if not nm and m.w(0xAE) == 3:
                    try:
                        mission.F_3be82(m)
                    except ia.NonModelise as e:
                        print("pilote perdu : modele :", e)
                        return 1
                    nm = u.appel("perdu")
                print(f"  (ejection : AE = {m.w(0xAE)}, {len(u.images_modele)} images,"
                      f" {len(u.cine_ecarts)} differentes)" + (f" : {u.cine_ecarts[:4]}" if u.cine_ecarts else ""))
                if nm or not comparer(m, u, "ejection", vues=True) or u.cine_ecarts:
                    print(f"ejection : branche non modelisee {nm}") if nm else None
                    return 1
                print("ejection : 0 ecart")
            break
    print(f"{t + 1} tours : 0 ecart" + (f" ({u.dsp.n} objets projetes par le modele du DSP)" if hasattr(u, "dsp") else ""))
    if image:
        from PIL import Image
        im = Image.frombytes("P", (320, 200), u.lire(ECRAN, 64000))
        im.putpalette(bytes(min(255, v * 4 + v // 16) for v in u.lire(u.adr["aff_dac"], 768)))
        im.resize((640, 400)).save(image)
        print(image)
    return 0


def briefing_cas(m, u):
    """Briefing de la mission (monde.CAMPAGNE) : chaque replique jouee pas a pas (animations) par le
    modele (briefing.jouer) et par le 68030 (BRIEFING=1 : brief_jouer, brief_pas), comparees (ecran,
    DGROUP, tas) a chaque image et a la fin de la replique ; meme suite de pas attendue."""
    import briefing
    from unicorn.m68k_const import UC_M68K_REG_D0
    reps = briefing.repliques(*monde.CAMPAGNE)
    codes = {briefing.IMAGE: 2, briefing.PAS: 1}
    images = 0
    for k, r in enumerate(reps):
        if r[0] == briefing.FIN:
            break
        if k == 0:
            briefing.preparer(m, *monde.CAMPAGNE)
            briefing.debut(m)
        nm = u.appel("briefing", d1=k)
        if nm:
            print(f"replique {k} : branche non modelisee {nm}")
            return 1
        g = briefing.jouer(m, r, reps[k - 1][0] if k else None)
        n = 0
        while True:
            try:
                e = codes[next(g)]
            except StopIteration:
                e = 0
            except ia.NonModelise as ex:
                print(f"replique {k} : modele : {ex}")
                return 1
            nm = u.appel("pas")
            d0 = u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF
            if nm or d0 != e:
                print(f"replique {k}, pas {n} : " + (f"branche non modelisee {nm}" if nm else
                                                      f"68030 {d0}, modele {e}"))
                return 1
            if e != 1 and not comparer(m, u, f"replique {k}, pas {n}"):
                return 1
            images += e == 2
            n += 1
            if not e:
                break
        d = __import__("os").environ.get("BRIEFING_PNG")      # (dossier : ecran du 68030 par replique)
        if d:
            from PIL import Image
            im = Image.frombytes("P", (320, 200), u.lire(ECRAN, 64000))
            im.putpalette(bytes(min(255, v * 4 + v // 16) for v in u.lire(u.adr["aff_dac"], 768)))
            im.save(Path(d) / f"replique_{k:02d}.png")
    print(f"{k} repliques ({images} images) : 0 ecart")
    return 0


def debriefing_cas(m, u, a, b):
    """Apres le bilan : promotion et debriefing du commandant (0x406e0, 0x35cf8) : chaque replique
    (ordre des conditions : le 68030 rend la replique jouee, comparee a briefing.suite) jouee pas a
    pas par le modele (briefing.jouer) et le 68030 (debrief_replique, brief_pas), comparees a chaque
    image ; puis la fin (grade, serie et mission suivantes)."""
    import briefing
    from unicorn.m68k_const import UC_M68K_REG_D0
    ns, nm, joue = mission.fin_avant_debrief(m, a, b)
    nm68 = u.appel("fm_avant")
    j68 = u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF
    if nm68 or j68 != joue or not comparer(m, u, "avant le debriefing", vues=True):
        print(f"avant le debriefing : 68030 {j68} (nm {nm68}), modele {joue}")
        return 1
    if joue:
        reps = briefing.repliques(a, b, briefing.DEBRIEFING)
        briefing.debriefing_debut(m, a, b)
        nm68 = u.appel("debrief_debut", d1=(a << 8) | b)
        if nm68 or not comparer(m, u, "debut du debriefing", vues=True):
            print(f"debut du debriefing : branche non modelisee {nm68}") if nm68 else None
            return 1
        suite = briefing.suite(m, reps)
        codes = {briefing.IMAGE: 2, briefing.PAS: 1}
        k, prec, images = 0, None, 0
        for j in suite:
            nm68 = u.appel("debrief_rep", d1=k)
            k68 = u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF
            if nm68 or k68 != j:
                print(f"debriefing : replique 68030 {k68} (nm {nm68}), modele {j}")
                return 1
            g = briefing.jouer(m, reps[j], prec)
            n = 0
            while True:
                try:
                    e = codes[next(g)]
                except StopIteration:
                    e = 0
                except ia.NonModelise as ex:
                    print(f"debriefing, replique {j} : modele : {ex}")
                    return 1
                nm68 = u.appel("pas")
                d0 = u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF
                if nm68 or d0 != e:
                    print(f"debriefing, replique {j}, pas {n} : " + (f"branche non modelisee {nm68}" if nm68
                                                                     else f"68030 {d0}, modele {e}"))
                    return 1
                if e != 1 and not comparer(m, u, f"debriefing, replique {j}, pas {n}", vues=True):
                    return 1
                images += e == 2
                n += 1
                if not e:
                    break
            prec, k = briefing.scene_jouee(reps[j], prec), j + 1
        nm68 = u.appel("debrief_rep", d1=k)
        if (u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF) != 0xFFFF:
            print("debriefing : le 68030 continue apres la derniere replique du modele")
            return 1
        briefing.debriefing_fin(m)
        u.appel("debrief_fin")
        print(f"  (debriefing du commandant : repliques {suite}, {images} images)")
    mission.fin_apres_debrief(m, ns, nm, joue)
    u.appel("fm_apres", d1=int(joue))
    if not comparer(m, u, "apres le debriefing", vues=True):
        return 1
    print("debriefing : 0 ecart")
    if m.w(0x9E42) and ns != 0xFF:       # ailier mort, campagne pas finie : ses funerailles (avant
        if funerailles_cas(m, u, 0):     #  la serie et la mission suivantes)
            return 1
    mission.fin_suivante(m, ns, nm)
    u.appel("fm_suiv")
    return 0 if comparer(m, u, "serie et mission suivantes", vues=True) else 1


def bar_case(m, u):
    """BAR=1 : the bar (bar.py / bar.i) of series 1, mission 0, after the init, compared (DGROUP,
    screen) : start, 40 steps (the mouse moved over the zones), clicks."""
    import bar as BAR
    for a, v in ((0xC256, 1), (0xC255, 0)):
        m.sb(a, v)
        u.mu.mem_write(DGROUP + a, bytes([v]))
    s = BAR.start(m)
    u.fonction("bar_start")
    if not comparer(m, u, "bar : start"):
        return 1
    places = [(160, 100), (100, 70), (170, 85), (220, 85), (200, 60), (300, 100), (50, 150), (5, 5)]
    for n in range(40):
        x, y = places[(n // 5) % len(places)]
        for a, v in ((0x84EE, x), (0x84F0, y)):
            m.sw(a, v)
            u.mu.mem_write(DGROUP + a, struct.pack(">h", v))
        BAR.step(m, s)
        u.fonction("bar_step")
        c68 = struct.unpack(">h", u.lire(u.syms["bar_cursor"], 2))[0]
        if c68 != s.cursor or not comparer(m, u, f"bar : step {n} (mouse {x}, {y})"):
            print("cursor : 68030", c68, "model", s.cursor)
            return 1
    for x, y in places:
        r = BAR.click(m, s, x, y)
        r68 = u.fonction("bar_click", d0=x, d1=y) & 0xFFFF
        if r68 != {None: 0xFFFF}.get(r, r):
            print(f"bar : click ({x}, {y}) : 68030 {r68}, model {r}")
            return 1
    for k in range(3):                   # the conversations, step by step, then a step of the bar
        if not s.img[k]:
            continue
        reps = BAR.talk_start(m, s, k)
        u.fonction("bar_talk_start", d0=k)
        if not comparer(m, u, f"bar : talk {k}, start", vues=True):
            return 1
        r = repliques_cas(m, u, reps, f"bar : talk {k}")
        if r is None:
            return 1
        print(f"  (talk {k} : replies {r[0]}, {r[1]} images)")
        BAR.talk_end(m, s)
        u.fonction("bar_talk_end")
        BAR.step(m, s)
        u.fonction("bar_step")
        if not comparer(m, u, f"bar : talk {k}, end and a step"):
            return 1
    rnd = random.Random(5)               # the killboard : records shuffled, a wingman dead
    for p in range(9):
        r = 0x9912 + 0x26 * p
        for a, v in ((r + 0x20, rnd.randrange(60)), (r + 0x22, rnd.randrange(8) * 5)):
            m.sw(a, v)
            u.mu.mem_write(DGROUP + a, struct.pack(">h", v))
    for a, v in ((0xC260 + 2 * 3, 5),):
        m.sw(a, v)
        u.mu.mem_write(DGROUP + a, struct.pack(">h", v))
    for clock in (5000, 5010):           # (the second : within the double click's delay)
        m.sl(0x84B4, clock)
        u.mu.mem_write(DGROUP + 0x84B4, struct.pack(">L", clock))
        r = BAR.killboard(m, s)
        r68 = u.fonction("bar_killboard") & 0xFFFF
        if r68 != int(r) or not comparer(m, u, f"bar : killboard ({clock})"):
            print("killboard : 68030", r68, "model", r)
            return 1
        if r:
            BAR.killboard_end(m, s)
            u.fonction("bar_killboard_end")
            BAR.step(m, s)
            u.fonction("bar_step")
            if not comparer(m, u, "bar : killboard, end and a step"):
                return 1
    print("  (killboard :", [m.w(BAR.ORDER + 2 * k) for k in range(9)], ")")
    BAR.finish(m, s)
    u.fonction("bar_finish")
    if not comparer(m, u, "bar : finish"):
        return 1
    print("bar : 0 ecart")
    return 0


def barracks_case(m, u):
    """BARRACKS=1 : the barracks (barracks.py / barracks.i) after the init, compared (DGROUP, screen) :
    start, 400 steps (clock + 2 ticks each : the lights, the drop, the lamp ; the mouse over the
    zones), clicks with and without a game ([300C])."""
    import barracks as BK
    s = BK.start(m)
    u.fonction("barracks_start")
    if not comparer(m, u, "barracks : start"):
        return 1
    places = [(160, 100), (300, 60), (20, 60), (230, 50), (120, 60), (140, 90), (115, 90), (200, 150),
              (5, 5), (240, 120)]
    clock = 1777
    for n in range(400):
        x, y = places[(n // 7) % len(places)]
        clock += 2
        for a, v in ((0x84EE, x), (0x84F0, y)):
            m.sw(a, v)
            u.mu.mem_write(DGROUP + a, struct.pack(">h", v))
        m.sl(0x84B4, clock)
        u.mu.mem_write(DGROUP + 0x84B4, struct.pack(">L", clock))
        BK.step(m, s)
        u.fonction("barracks_step")
        c68 = struct.unpack(">h", u.lire(u.syms["bar_cursor"], 2))[0]
        if c68 != s.cursor or not comparer(m, u, f"barracks : step {n} (mouse {x}, {y})"):
            print("cursor : 68030", c68, "model", s.cursor)
            return 1
    codes = {None: 0xFFFF, BK.MISSION: 7, BK.BACK_TO_BAR: 8, BK.QUIT: 9}
    for game in (0, 1):
        m.sw(0x300C, game)
        u.mu.mem_write(DGROUP + 0x300C, struct.pack(">h", game))
        for x, y in places:
            r = BK.click(m, s, x, y)
            r68 = u.fonction("barracks_click", d0=x, d1=y) & 0xFFFF
            if r68 != codes[r]:
                print(f"barracks : click ({x}, {y}) [300C] {game} : 68030 {r68}, model {r}")
                return 1
    print("barracks : 0 ecart")
    return 0


def new_campaign_case(m, u):
    """NEW_CAMPAIGN=1 : new campaign (trainsim.py / trainsim.i) after the init, compared (DGROUP,
    screen) : reset (0x37869), score placement, name entry key by key (the model replayed from the
    start for each prefix of the keys), high score screen (table, each step of the strip)."""
    import trainsim as TS
    m.sw(0x3004, 1)
    u.mu.mem_write(DGROUP + 0x3004, b"\0\1")
    TS.F_37869(m)
    u.fonction("ts_37869")
    if not comparer(m, u, "new campaign : reset (0x37869)"):
        return 1
    score = 5885
    k = TS.score_place(m, score)
    k68 = u.fonction("ts_score_place", d0=score) & 0xFFFF
    if (k & 0xFFFF) != k68 or not comparer(m, u, "new campaign : score placed"):
        print("score place : 68030", k68, "model", k)
        print("  model ", [(m.b(TS.TABLE + 5 * j), TS._score(m, j)) for j in range(6)])
        t = u.lire(DGROUP + TS.TABLE, 30)
        print("  68030 ", [(t[5 * j], struct.unpack_from(">i", t, 5 * j + 1)[0]) for j in range(6)])
        return 1
    base_d, base_e = bytes(m.d[:0x10000]), bytes(m.ram[0xA0000:0xA0000 + 64000])
    keys = list(b"colx") + [8] + list(b"ombani") + [0x0D] + list(b" falc") + [0x1B] + list(b"Fal con2") + [8, 0x0D]
    u.fonction("ts_ne_start")
    for n in range(len(keys) + 1):
        m.d[:0x10000] = base_d
        m.ram[0xA0000:0xA0000 + 64000] = base_e
        try:
            TS.name_entry(m, keys[:n])
            done = 1
        except ia.NonModelise:
            done = 0
        if n:
            d68 = u.fonction("ts_ne_key", d0=keys[n - 1]) & 0xFFFF
            if d68 != done:
                print(f"name entry, key {n} : 68030 {d68}, model {done}")
                return 1
        if not comparer(m, u, f"new campaign : name entry, {n} keys"):
            return 1
    print("  (name entry :", bytes(m.d[0x9A42:0x9A42 + 0x1C]), ")")
    m.sb(0x9D64, 0x15)                   # (cockpit of the TrainSim : 0x419ee)
    u.mu.mem_write(DGROUP + 0x9D64, b"\x15")
    TS.hs_start(m)
    u.fonction("ts_hs_start")
    if not comparer(m, u, "high scores : start"):
        return 1
    TS.hs_table(m)
    u.fonction("ts_hs_table")
    if not comparer(m, u, "high scores : table"):
        return 1
    TS.hs_scroll_start(m)
    u.fonction("ts_hs_scroll_start")
    n = 0
    while True:
        r = TS.hs_scroll_step(m)
        r68 = u.fonction("ts_hs_scroll_step") & 0xFFFF
        if r68 != int(r) or not comparer(m, u, f"high scores : step {n}"):
            print("step", n, "68030", r68, "model", r)
            return 1
        n += 1
        if not r:
            break
    print(f"  (high scores : {n} steps)")
    print("new campaign : 0 ecart")
    return 0


def menu_case(m, u):
    """MENU=1: title menu (title_menu.py / title_menu.i) after the init, each step compared (DGROUP,
    screen; the fade of the end against mission.fondu): with and without a saved game, events
    (keys, clicks inside and outside the buttons), the Secret Missions message (9A8A = 0)."""
    import title_menu as TM
    base_d, base_e = bytes(m.d[:0x10000]), bytes(m.ram[0xA0000:0xA0000 + 64000])
    cases = (                            # (saved game, Secret Missions installed, events)
        (False, 0, [(TM.KEY, 0x32, 160, 100), (TM.CLICK, 0, 10, 10), (TM.CLICK, 0, 160, 100),
                    (TM.KEY, TM.KEY_C, 0, 0), (TM.KEY, TM.KEY_ENTER, 60, 50)]),
        (True, 0, [(TM.CLICK, 0, 48, 38), (TM.KEY, TM.KEY_SPACE, 150, 150), (TM.KEY, TM.KEY_C, 0, 0)]),
        (True, 0, [(TM.KEY, TM.KEY_S, 0, 0)]),
        (False, 1, [(TM.CLICK, 0, 160, 100)]),
    )
    for saved, secret, events in cases:
        m.d[:0x10000] = base_d
        m.ram[0xA0000:0xA0000 + 64000] = base_e
        m.sw(0x9A8A, secret)
        u.mu.mem_write(DGROUP, etat68.convertir(base_d))
        u.mu.mem_write(DGROUP + 0x9A8A, struct.pack(">h", secret))
        u.mu.mem_write(ECRAN, base_e)
        shown = TM.start(m, saved)
        u.fonction("tm_start", d0=int(saved))
        if not comparer(m, u, f"menu (saved {saved}) : start"):
            return 1
        for kind, key, x, y in events:
            m.sw(0x84A4, x)
            m.sw(0x84A6, y)
            u.mu.mem_write(DGROUP + 0x84A4, struct.pack(">hh", x, y))
            c, c68 = TM.cursor(m), u.fonction("tm_cursor") & 0xFFFF
            r = TM.event(m, shown, kind, key, x, y)
            r68 = u.fonction("tm_event", d0=kind, d1=key, d2=x, d3=y) & 0xFFFF
            want = {None: 0xFFFF, "secret": 3}.get(r, r)
            if r68 != want or c68 != c:
                print(f"menu : event {kind, key, x, y} : 68030 {r68} cursor {c68}, model {r} cursor {c}")
                return 1
            if r == "secret":
                TM.secret_message(m)
                u.fonction("tm_message")
                # (the text, 280 bytes, runs from the buffer A8A6 over A98E..., words in etat68 : the
                # same bytes on both sides, compared as such, then put back as words)
                fin = m.d.index(0, 0xA8A6) + 2
                if u.lire(DGROUP + 0xA8A6, fin - 0xA8A6) != bytes(m.d[0xA8A6:fin]):
                    print("menu : message : text buffer differs")
                    return 1
                u.mu.mem_write(DGROUP + 0xA8A6, etat68.convertir(bytes(m.d[:0x10000]))[0xA8A6:fin])
                if not comparer(m, u, "menu : message"):
                    return 1
                TM.redraw(m, shown)
                u.fonction("tm_redraw")
                if not comparer(m, u, "menu : redrawn"):
                    return 1
            elif r is not None:
                u.fondu["ref"] = None
                TM.finish(m)
                u.fonction("tm_finish")
                fd = u.fondu
                if not (fd["ref"] is not None and fd["k"] == len(fd["ref"]) and not fd["ecarts"]):
                    print("menu : fade", fd["k"], len(fd["ref"] or []), fd["ecarts"])
                    return 1
                if not comparer(m, u, "menu : end"):
                    return 1
                print(f"  (menu, saved {saved} : choice {r}, fade {fd['k']} steps)")
                break
    print("menu : 0 ecart")
    return 0


def repliques_cas(m, u, reps, nom):
    """Repliques reps (0x34b2e) jouees pas a pas par le modele (briefing.jouer) et par le 68030
    (debrief_replique sur db_m, brief_pas), comparees a chaque image ; ordre des conditions : le
    68030 rend la replique jouee, comparee a briefing.suite. -> (repliques, images) ou None."""
    import briefing
    from unicorn.m68k_const import UC_M68K_REG_D0
    codes = {briefing.IMAGE: 2, briefing.PAS: 1}
    k, prec, images = 0, None, 0
    suite = briefing.suite(m, reps)
    for j in suite:
        nm68 = u.appel("debrief_rep", d1=k)
        k68 = u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF
        if nm68 or k68 != j:
            print(f"{nom} : replique 68030 {k68} (nm {nm68}), modele {j}")
            return None
        g = briefing.jouer(m, reps[j], prec)
        n = 0
        while True:
            try:
                e = codes[next(g)]
            except StopIteration:
                e = 0
            except ia.NonModelise as ex:
                print(f"{nom}, replique {j} : modele : {ex}")
                return None
            nm68 = u.appel("pas")
            d0 = u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF
            if nm68 or d0 != e:
                print(f"{nom}, replique {j}, pas {n} : " + (f"branche non modelisee {nm68}" if nm68
                                                            else f"68030 {d0}, modele {e}"))
                return None
            if e != 1 and not comparer(m, u, f"{nom}, replique {j}, pas {n}", vues=True):
                return None
            images += e == 2
            n += 1
            if not e:
                break
        prec, k = briefing.scene_jouee(reps[j], prec), j + 1
    u.appel("debrief_rep", d1=k)
    if (u.mu.reg_read(UC_M68K_REG_D0) & 0xFFFF) != 0xFFFF:
        print(f"{nom} : le 68030 continue apres la derniere replique du modele")
        return None
    return suite, images


def funerailles_cas(m, u, p):
    """Funerailles (0x3a385(p) : 1 le joueur, 0 un ailier) : debut, premier eloge (pas a pas),
    ceremonie, second eloge, salves et fin (images de la cinematique et fondu compares)."""
    import funerailles as FU
    etapes = []
    try:
        a, b = FU.debut(m, p)
        FU.eloge_debut(m)
    except ia.NonModelise as e:
        print("funerailles : modele :", e)
        return 1
    nm = u.appel("fu_debut", d1=p)
    if nm or not comparer(m, u, "debut des funerailles", vues=True):
        print(f"funerailles : branche non modelisee {nm}") if nm else None
        return 1
    for reps, op, nom in ((a, "fu_cer", "premier eloge"), (b, "fu_fin", "second eloge")):
        r = repliques_cas(m, u, reps, nom)
        if r is None:
            return 1
        etapes.append(f"{nom} : repliques {r[0]}, {r[1]} images")
        u.images_modele.clear()
        u.cine_n[0] = 0
        u.cine_ecarts.clear()
        u.fondu["ref"] = None                # (le fondu de la mort : deja passe)
        try:
            FU.eloge_fin(m)
            if op == "fu_cer":
                FU.ceremonie(m)
                FU.eloge_debut(m)
            else:
                FU.salves(m, p)
        except ia.NonModelise as e:
            print(f"funerailles ({op}) : modele : {e}")
            return 1
        nm = u.appel(op)
        etapes.append(f"{op} : {len(u.images_modele)} images, {len(u.cine_ecarts)} differentes")
        fd_ok = True
        if op == "fu_fin":
            fd = u.fondu
            fd_ok = fd["ref"] is not None and fd["k"] == len(fd["ref"]) and not fd["ecarts"]
            etapes.append(f"fondu : {fd['k']} pas sur {len(fd['ref'] or [])}, {fd['ecarts']} differents")
        if nm or u.cine_ecarts or not fd_ok or not comparer(m, u, f"funerailles ({op})", vues=True):
            print(f"funerailles ({op}) : branche non modelisee {nm}" if nm else
                  f"funerailles ({op}) : ecarts {u.cine_ecarts[:4]}, fondu {fd_ok}")
            return 1
    print("  (funerailles : " + " ; ".join(etapes) + ")")
    print("funerailles : 0 ecart")
    return 0


def cas_nav(m, u, n, graine):
    """Arrivees forcees (0x22bb7) : etat de depart de la mission, champs tires au hasard, ecrits des
    deux cotes (DGROUP du 68030 : celui du modele converti), appel, comparaison ; puis 0x24a1f."""
    import instruments
    import texte as T
    rnd = random.Random(graine)
    base = bytes(m.d[:0x10000])
    ecr = bytes(m.ram[0xA0000:0xA0000 + 64000])
    vus = set()
    for c in range(n):
        m.d[:0x10000] = base
        m.ram[0xA0000:0xA0000 + 64000] = ecr
        u.mu.mem_write(ECRAN, ecr)
        nn = m.b(0xBD18)
        k = rnd.randrange(nn)
        m.sb(0x660D, k if rnd.random() < 0.7 else rnd.randrange(nn))
        for j in range(nn):
            m.sb(0xD25E + 0x19 * j, rnd.choice((0, 1, 4, 5)))
            if rnd.random() < 0.3:
                m.sw(0xD25B + 0x19 * j, rnd.randrange(5))
            if rnd.random() < 0.3:
                m.sb(0xD25D + 0x19 * j, rnd.randrange(4))
        m.sb(0xC684, rnd.randrange(nn))
        if rnd.random() < 0.5:
            m.sw(0xD3E6, rnd.randrange(4))
        for s_ in range(10):
            if rnd.random() < 0.2:
                m.sw(0xAE4C + 2 * s_, rnd.choice((1, 0xA)))
            if rnd.random() < 0.2:
                m.sw(0xC974 + 2 * s_, rnd.randrange(4))
            if rnd.random() < 0.2:
                m.sb(0xC8AE + s_, rnd.randrange(4))
        if rnd.random() < 0.3:
            m.sb(0x6EA6 + 0x2A * m.w(0xD3E6), 1)
        if rnd.random() < 0.3:                   # un message deja a l'ecran
            import cockpit
            cockpit.F_21b81(m, rnd.choice((0x8F6, 0x8E6)), m.ds, m.b(0x2E19) & 0xFF, rnd.choice((4, 0xFF)))
        force = 1 if rnd.random() < 0.2 else 0
        m.sl(0x84B4, rnd.randrange(1000))
        u.mu.mem_write(DGROUP, etat68.convertir(bytes(m.d[:0x10000])))
        try:
            instruments.F_22bb7(m, k, force)
            instruments.F_24a1f(m)
            m.sl(0x84B4, m.l(0x84B4) + 40)
            instruments.F_24a1f(m)
        except ia.NonModelise as e:
            print(f"cas {c} : modele : {e}")
            continue
        r = u.fonction("nav_22bb7", d0=k, d1=force)
        r = u.fonction("ecrans_24a1f")
        u.mu.mem_write(DGROUP + 0x84B4, struct.pack(">L", m.l(0x84B4)))
        r = u.fonction("ecrans_24a1f")
        if __import__("os").environ.get("CAS_NAV_DETAIL"):
            print(f"cas {c} : point {k} (choisi {m.b(0x660D)}), force {force}, message "
                  f"{T.chaine_lointaine(m, (m.w(0x8D3C) << 16) | (m.w(0x8D3A) & 0xFFFF))!r}")
        vus.add((k == m.b(0x660D), force))
        if not comparer(m, u, f"cas {c}"):
            return 1
    print(f"{n} arrivees : 0 ecart ({sorted(vus)})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
