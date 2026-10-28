#!/usr/bin/env python3
# Banc de l'original : WC.EXE (copie du joueur) execute en entier dans Unicorn (x86 16 bits, mode
# reel), avec un DOS et un BIOS minimaux ecrits ici : reference exacte pour la reimplementation de
# la logique (docs/analyse.md, "Banc de l'original"). Deterministe : horloge a 60 Hz injectee
# toutes les INSTR_TICK instructions (comme le DOSBox de GOG a 4000 cycles), entrees scriptees.
#
# Disque C: = copie neuve de orig/gog dans emu/banc/cPID a chaque lancement (le jeu y ecrit).
# Usage : banc.py [TICKS] [-s script] [-i dossier_images] [-p etats.npz]
#   TICKS : ticks de 60 Hz apres le script ; -s : entrees (Banc.jouer ; tools-py/wc/scripts/) ;
#   -i : une capture PNG toutes les 60 ticks ; -p : DGROUP a l'entree de chaque pas du vol
#   (lecture : etat.py). Exemple : banc.py -s tools-py/wc/scripts/simulateur.txt -p etats.npz
import atexit
import os
import struct
import sys
import shutil
from pathlib import Path
from unicorn import Uc, UcError, UC_ARCH_X86, UC_MODE_16, UC_HOOK_INTR, UC_HOOK_INSN, UC_HOOK_CODE
from unicorn.x86_const import *

RACINE = Path(__file__).resolve().parents[2]
DGROUP = 0x1231            # segment des donnees de WC.EXE (relatif a l'image ; docs/analyse.md)
CURSEUR = 0x84A4
MAJ_VOL = 0x5515 - 0x1200  # mise a jour d'un pas du vol (fichier 0x5515 ; docs/analyse.md)           # DGROUP : x, y du curseur de la souris du jeu (mots)
SEG_BIOS = 0xF000          # vecteurs initiaux : F000:4n -> iret (services ecrits en Python)
SEG_PSP = 0x0820           # (DOSBox + loadfix -1 : premier bloc libre vers 0x0800)
FIN_MEM = 0xA000           # 640 Ko
INSTR_TICK = 66_666        # instructions par tick de 60 Hz (4 000 000 instructions / s)

R16 = {'ax': UC_X86_REG_AX, 'bx': UC_X86_REG_BX, 'cx': UC_X86_REG_CX, 'dx': UC_X86_REG_DX,
       'si': UC_X86_REG_SI, 'di': UC_X86_REG_DI, 'bp': UC_X86_REG_BP, 'sp': UC_X86_REG_SP,
       'cs': UC_X86_REG_CS, 'ds': UC_X86_REG_DS, 'es': UC_X86_REG_ES, 'ss': UC_X86_REG_SS,
       'ip': UC_X86_REG_IP, 'fl': UC_X86_REG_EFLAGS}


# codes de touche du PC (jeu 1)
TOUCHES = {'esc': 0x01, 'entree': 0x1C, 'espace': 0x39, 'haut': 0x48, 'bas': 0x50,
           'gauche': 0x4B, 'droite': 0x4D, 'tab': 0x0F, 'retour': 0x0E, 'ctrl': 0x1D, 'alt': 0x38,
           'maj': 0x2A, 'f1': 0x3B, 'f2': 0x3C, 'f3': 0x3D, 'f4': 0x3E, 'f5': 0x3F, '+': 0x0D,
           '-': 0x0C, '.': 0x34, ',': 0x33, 'inser': 0x52, 'suppr': 0x53, 'pave5': 0x4C,
           'pave7': 0x47, 'pave9': 0x49, 'pave1': 0x4F, 'pave3': 0x51}
for _i, _c in enumerate("1234567890"):
    TOUCHES[_c] = 0x02 + _i
for _ligne, _debut in (("qwertyuiop", 0x10), ("asdfghjkl", 0x1E), ("zxcvbnm", 0x2C)):
    for _i, _c in enumerate(_ligne):
        TOUCHES[_c] = _debut + _i


ASCII = {0x01: 0x1B, 0x1C: 0x0D, 0x39: 0x20, 0x0F: 0x09, 0x0E: 0x08, 0x0D: ord('='),
         0x0C: ord('-')}
for _n, _c in TOUCHES.items():
    if len(_n) == 1 and _n.isalnum():
        ASCII[_c] = ord(_n)


class Arret(Exception):
    pass


class Banc:
    def __init__(self, exe="WC.EXE", disque=None, trace=False):
        self.trace = trace
        # disque C: : copie neuve de orig/gog a chaque banc (le jeu y ecrit scores et sauvegardes :
        # un passage ne depend jamais du precedent), sauf disque donne
        if disque is None:
            # (un dossier par processus : plusieurs bancs peuvent tourner ensemble)
            self.disque = RACINE / f"emu/banc/c{os.getpid()}"
            shutil.rmtree(self.disque, ignore_errors=True)
            self.disque.mkdir(parents=True)
            atexit.register(shutil.rmtree, self.disque, True)
            src = RACINE / "orig/gog"
            shutil.copytree(src / "GAMEDAT", self.disque / "GAMEDAT")
            for f in list(src.glob("*.EXE")) + list(src.glob("*.CFG")):
                shutil.copy(f, self.disque)
            for f in os.environ.get("BANC_SANS", "").split(","):   # BANC_SANS=F1,F2 : fichiers de
                if f:                                              #  GAMEDAT retires (SAVEGAME.WLD)
                    (self.disque / "GAMEDAT" / f).unlink()
            if "BANC_CFG" in os.environ:                           # BANC_CFG="v a904" : WINGCMDR.CFG
                (self.disque / "WINGCMDR.CFG").write_text(os.environ["BANC_CFG"])   # (sans z : pas de
                                                                                    #  Secret Missions)
        else:
            self.disque = Path(disque)
        mu = self.mu = Uc(UC_ARCH_X86, UC_MODE_16)
        mu.mem_map(0, 0x110000)
        # vecteurs -> F000:4n (iret) ; BIOS data area
        for n in range(256):
            mu.mem_write(4 * n, struct.pack("<HH", 4 * n, SEG_BIOS))
            mu.mem_write(SEG_BIOS * 16 + 4 * n, b"\xcf")
        mu.mem_write(0x410, struct.pack("<H", 0x0021))         # equipement (VGA couleur)
        mu.mem_write(0x413, struct.pack("<H", 640))
        mu.mem_write(0x449, b"\x03")                           # mode texte 3
        mu.mem_write(0x463, struct.pack("<H", 0x3D4))         # base du CRTC (couleur)
        mu.mem_write(0x44A, struct.pack("<H", 80))
        self.ticks = 0              # ticks de 60 Hz injectes
        self.instr = 0
        self.dac = bytearray(768)
        self.dac_i = 0              # index d'ecriture (3C8), de lecture (3C7) : x 3 + composante
        self.dac_l = 0
        self.dac_r = 0
        self.port60 = 0
        self.p64 = 0x1C             # etat du controleur clavier (bit 0 : octet a lire)
        self.pit = 0xFFFF           # compteur du canal 0 : descend a chaque lecture (attentes)
        self.pit_octet = 0
        self.touches = []           # file int 16h : (scan << 8) | ascii
        self.fichiers = {}          # handle -> [chemin, contenu (bytearray), position, ecrit]
        self.dta = (0, 0x80)
        self.cwd = ""               # dossier courant (relatif au disque, sans C:)
        self.blocs = {}             # segment -> paragraphes (allocations DOS)
        self.fini = None
        self.prevues = []           # (tick, code de touche) : appuis et relachements a injecter
        self.souris = [160, 100, 0]  # x, y, boutons
        self.souris_n = [[0, 0], [0, 0]]
        self.souris_appels = {}
        self.en_attente = {}        # interruptions materielles en attente : n -> code (clavier)
        self.inconnus = set()
        self.journal = []
        self.charger(exe)
        mu.hook_add(UC_HOOK_INTR, self._int)
        mu.hook_add(UC_HOOK_CODE, self._bios, None, SEG_BIOS * 16, SEG_BIOS * 16 + 0x3FF)
        self.pas = 0                # pas du vol (appels de la mise a jour)
        self.au_pas = []            # fonctions appelees a chaque pas (banc) avant la mise a jour
        self.au_tick = []           # fonctions appelees a la fin de chaque tick (banc)
        self.apres_lecture = []     # f(banc, chemin, position, adresse lineaire, taille) apres
                                    # chaque lecture DOS (overlays charges : verif_ia.py)
        a = self.base * 16 + MAJ_VOL
        mu.hook_add(UC_HOOK_CODE, self._pas, None, a, a)
        mu.hook_add(UC_HOOK_INSN, self._in, None, 1, 0, UC_X86_INS_IN)
        mu.hook_add(UC_HOOK_INSN, self._out, None, 1, 0, UC_X86_INS_OUT)

    # --- registres -----------------------------------------------------------------------------
    def r(self, n):
        return self.mu.reg_read(R16[n]) & 0xFFFF

    def w(self, n, v):
        self.mu.reg_write(R16[n], v & 0xFFFF)

    def lin(self, seg, off):
        return ((seg << 4) + off) & 0xFFFFF

    def lit(self, seg, off, n):
        return bytes(self.mu.mem_read(self.lin(seg, off), n))

    def chaine(self, seg, off, fin=0):
        a, s = self.lin(seg, off), b""
        while True:
            c = self.mu.mem_read(a, 1)[0]
            if c == fin:
                return s.decode("latin-1")
            s += bytes([c])
            a += 1

    def carry(self, v):
        fl = self.mu.reg_read(UC_X86_REG_EFLAGS)
        self.mu.reg_write(UC_X86_REG_EFLAGS, (fl | 1) if v else (fl & ~1))

    def zf(self, v):
        fl = self.mu.reg_read(UC_X86_REG_EFLAGS)
        self.mu.reg_write(UC_X86_REG_EFLAGS, (fl | 0x40) if v else (fl & ~0x40))

    # --- chargement MZ -------------------------------------------------------------------------
    def charger(self, exe):
        d = (self.disque / exe).read_bytes()
        (sig, dern, pages, nrel, entete, minalloc, maxalloc, ss, sp, _, ip, cs, trel) = \
            struct.unpack("<13H", d[:26])
        assert sig == 0x5A4D
        taille = pages * 512 - (512 - dern if dern else 0) - entete * 16
        image = d[entete * 16: entete * 16 + taille]
        base = SEG_PSP + 0x10
        self.mu.mem_write(base * 16, image)
        for k in range(nrel):
            o, s = struct.unpack("<HH", d[trel + 4 * k: trel + 4 * k + 4])
            a = (base + s) * 16 + o
            v = struct.unpack("<H", self.mu.mem_read(a, 2))[0]
            self.mu.mem_write(a, struct.pack("<H", (v + base) & 0xFFFF))
        # PSP : int 20h, fin de la memoire, environnement (COMSPEC + chemin du programme)
        env = SEG_PSP - 0x10
        e = b"COMSPEC=C:\\COMMAND.COM\0PATH=C:\\\0\0\x01\0C:\\" + exe.encode() + b"\0"
        self.mu.mem_write(env * 16, e)
        psp = bytearray(256)
        psp[0:2] = b"\xcd\x20"
        struct.pack_into("<H", psp, 2, FIN_MEM)
        struct.pack_into("<H", psp, 0x2C, env)
        psp[0x80] = 0
        psp[0x81] = 0x0D
        self.mu.mem_write(SEG_PSP * 16, bytes(psp))
        self.blocs[SEG_PSP] = FIN_MEM - SEG_PSP      # le programme a toute la memoire (DOS)
        self.dta = (SEG_PSP, 0x80)
        for n, v in (('ds', SEG_PSP), ('es', SEG_PSP), ('ss', base + ss), ('sp', sp),
                     ('cs', base + cs), ('ip', ip)):
            self.w(n, v)
        self.mu.reg_write(UC_X86_REG_EFLAGS, 0x0202)
        self.base = base

    # --- interruptions -------------------------------------------------------------------------
    def vecteur(self, n):
        return struct.unpack("<HH", self.mu.mem_read(4 * n, 4))

    def vers(self, n, ip_retour):
        """Interruption n vers le gestionnaire du programme (pile : flags, cs, ip)."""
        off, seg = self.vecteur(n)
        sp = (self.r('sp') - 6) & 0xFFFF
        fl = self.mu.reg_read(UC_X86_REG_EFLAGS) & 0xFFFF
        self.mu.mem_write(self.lin(self.r('ss'), sp), struct.pack("<HHH", ip_retour, self.r('cs'), fl))
        self.w('sp', sp)
        self.mu.reg_write(UC_X86_REG_EFLAGS, fl & ~0x0300)
        self.w('cs', seg)
        self.w('ip', off)

    def _int(self, mu, n, _):
        """Instruction int n : toujours par la table des vecteurs (comme le processeur)."""
        self.vers(n, self.r('ip'))

    def _bios(self, mu, adresse, taille, _):
        """Execution arrivee en F000:4n (vecteur initial, appele par int ou par un gestionnaire
        du programme qui chaine l'ancien vecteur) : service n en Python, puis retour comme DOS /
        BIOS (ip, cs depiles, drapeaux courants gardes sauf IF repris de l'appelant)."""
        n = (adresse - SEG_BIOS * 16) >> 2
        self.attente = False
        f = getattr(self, f"int{n:02x}", None)
        if f is None:
            self.inconnu(f"int {n:02x}h ax={self.r('ax'):04x}")
        else:
            f()
        if self.attente:                     # service bloquant : on reste ici, interruptions permises
            self.mu.reg_write(UC_X86_REG_EFLAGS, self.mu.reg_read(UC_X86_REG_EFLAGS) | 0x200)
            self.w('ip', adresse - SEG_BIOS * 16)
            self.mu.emu_stop()
            return
        sp = self.r('sp')
        ip, cs, fl = struct.unpack("<HHH", self.mu.mem_read(self.lin(self.r('ss'), sp), 6))
        self.w('sp', sp + 6)
        cur = self.mu.reg_read(UC_X86_REG_EFLAGS)
        self.mu.reg_write(UC_X86_REG_EFLAGS, (cur & ~0x200) | (fl & 0x200))
        self.w('cs', cs)
        self.w('ip', ip)

    def inconnu(self, quoi):
        if quoi not in self.inconnus:
            self.inconnus.add(quoi)
            print(f"[banc] non gere : {quoi} a {self.r('cs'):04x}:{self.r('ip'):04x}", file=sys.stderr)

    def hw(self, n):
        """Interruption materielle (si IF)."""
        if not (self.mu.reg_read(UC_X86_REG_EFLAGS) & 0x200):
            return False
        self.vers(n, self.r('ip'))
        return True

    def int08(self):
        self.bios_tick()

    def int09(self):
        """Clavier du BIOS (appele par le gestionnaire du jeu qui chaine l'ancien vecteur) :
        appui -> tampon de l'int 16h (code << 8 | ascii)."""
        self.int09_vus = getattr(self, 'int09_vus', 0) + 1
        c = self.port60
        if c & 0x80:
            return
        self.touches.append((c << 8) | ASCII.get(c, 0))

    def bios_tick(self):
        t = struct.unpack("<I", self.mu.mem_read(0x46C, 4))[0] + 1
        self.mu.mem_write(0x46C, struct.pack("<I", t))

    # --- ports ---------------------------------------------------------------------------------
    def _in(self, mu, port, taille, _):
        if port == 0x3DA:                       # retour de balayage : alterne
            self.dac_r ^= 0x09
            return self.dac_r
        if port == 0x60:
            self.p64 = 0x1C
            return self.port60
        if port == 0x64:
            return self.p64
        if port == 0x40:                        # canal 0 du PIT : octet bas puis haut
            if self.pit_octet == 0:
                self.pit = (self.pit - 12) & 0xFFFF
                v = self.pit & 0xFF
            else:
                v = self.pit >> 8
            self.pit_octet ^= 1
            return v
        if port == 0x201:                       # joystick absent
            return 0xFF
        if port == 0x3C9:
            v = self.dac[self.dac_l % 768]
            self.dac_l += 1
            return v
        if port in (0x42, 0x61, 0x21, 0xA1, 0x3C7, 0x3C8, 0x3C4, 0x3C5, 0x3CE, 0x3CF):
            return 0
        self.inconnu(f"in {port:x}")
        return 0xFF

    def _out(self, mu, port, taille, valeur, _):
        if port == 0x3C8:
            self.dac_i = (valeur & 0xFF) * 3
        elif port == 0x3C7:
            self.dac_l = (valeur & 0xFF) * 3
        elif port == 0x3C9:
            self.dac[self.dac_i % 768] = valeur & 0x3F
            self.dac_i += 1
        elif port == 0x43:
            self.pit_octet = 0
        elif port in (0x388, 0x389, 0x20, 0x21, 0xA0, 0xA1, 0x40, 0x41, 0x42, 0x61, 0x3C4, 0x3C5,
                      0x3CE, 0x3CF, 0x3D4, 0x3D5, 0x3C2, 0x3C0, 0x201):
            pass
        else:
            self.inconnu(f"out {port:x}")

    # --- BIOS ----------------------------------------------------------------------------------
    def int10(self):
        ah = self.r('ax') >> 8
        if ah == 0x00:
            self.mu.mem_write(0x449, bytes([self.r('ax') & 0x7F]))
        elif ah == 0x0F:
            self.w('ax', 0x2800 | self.mu.mem_read(0x449, 1)[0])
            self.w('bx', self.r('bx') & 0xFF)
        elif ah == 0x1A:                        # VGA couleur
            self.w('ax', 0x001A)
            self.w('bx', 0x0008)
        elif ah == 0x12:
            self.w('bx', 0x0003)
            self.w('cx', 0x0009)
        elif ah == 0x10:
            al = self.r('ax') & 0xFF
            if al == 0x12:                       # bloc de couleurs du DAC
                a = self.lin(self.r('es'), self.r('dx'))
                i, n = self.r('bx'), self.r('cx')
                self.dac[3 * i: 3 * (i + n)] = self.mu.mem_read(a, 3 * n)
            elif al == 0x10:
                i = self.r('bx')
                self.dac[3 * i: 3 * i + 3] = bytes([self.r('dx') >> 8, self.r('cx') >> 8, self.r('cx') & 0xFF])
        elif ah in (0x01, 0x02, 0x03, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0B, 0x0E, 0x11):
            pass
        else:
            self.inconnu(f"int 10h ah={ah:02x}")

    def int11(self):
        self.w('ax', 0x0021)

    def int12(self):
        self.w('ax', 640)

    def int15(self):
        self.carry(True)
        self.w('ax', (self.r('ax') & 0xFF) | 0x8600)

    def int16(self):
        ah = self.r('ax') >> 8
        if ah in (0x00, 0x10):
            if not self.touches:                 # attente : on rend la main a l'horloge
                self.attente = True
                return
            self.w('ax', self.touches.pop(0))
        elif ah in (0x01, 0x11):
            self.zf(not self.touches)
            if self.touches:
                self.w('ax', self.touches[0])
        elif ah in (0x02, 0x12):
            self.w('ax', 0)
        else:
            self.inconnu(f"int 16h ah={ah:02x}")

    def int1a(self):
        ah = self.r('ax') >> 8
        if ah == 0:
            t = struct.unpack("<I", self.mu.mem_read(0x46C, 4))[0]
            self.w('cx', t >> 16)
            self.w('dx', t)
            self.w('ax', 0)
        else:
            self.inconnu(f"int 1ah ah={ah:02x}")

    def int2f(self):
        self.w('ax', self.r('ax') & 0xFF00)       # rien d'installe (XMS, ...)

    def int33(self):
        """Souris : position en pixels (x de 0 a 639 comme le pilote en mode 13h), boutons
        (bit 0 gauche, bit 1 droit) poses par le script."""
        ax = self.r('ax')
        self.souris_appels[ax] = self.souris_appels.get(ax, 0) + 1
        if ax == 0:
            self.w('ax', 0xFFFF)
            self.w('bx', 2)
        elif ax == 3:
            self.w('bx', self.souris[2])
            self.w('cx', self.souris[0] * 2)
            self.w('dx', self.souris[1])
        elif ax == 4:
            self.souris[0] = self.r('cx') // 2
            self.souris[1] = self.r('dx')
        elif ax == 5 or ax == 6:                  # compteurs d'appuis / relachements
            bouton = self.r('bx')
            n = self.souris_n[ax - 5][bouton] if bouton < 2 else 0
            self.souris_n[ax - 5][bouton & 1] = 0
            self.w('ax', self.souris[2])
            self.w('bx', n)
            self.w('cx', self.souris[0] * 2)
            self.w('dx', self.souris[1])
        elif ax == 0x0B:                          # deplacement depuis le dernier appel
            self.w('cx', 0)
            self.w('dx', 0)
        elif ax in (1, 2, 7, 8, 0x0A, 0x0F, 0x10, 0x13, 0x1A, 0x1D):
            pass
        else:
            self.inconnu(f"int 33h ax={ax:04x}")

    def cliquer(self, x, y, bouton=1):
        self.souris[0], self.souris[1] = x, y
        self.souris[2] = bouton
        self.souris_n[0][bouton - 1] += 1

    def _pas(self, mu, adresse, taille, _):
        self.pas += 1
        for f in self.au_pas:
            f(self)

    def dgroup(self):
        """Segment des donnees du jeu (64 Ko)."""
        return bytes(self.mu.mem_read((self.base + DGROUP) * 16, 0x10000))

    def curseur(self):
        return struct.unpack("<hh", self.mu.mem_read((self.base + DGROUP) * 16 + CURSEUR, 4))

    def viser(self, x, y, max_ticks=120):
        """Amene le curseur du jeu en (x, y) : le jeu replace la souris a chaque image ; on
        redonne la position jusqu'a ce que son curseur y soit."""
        for _ in range(max_ticks):
            if self.curseur() == (x, y):
                return True
            self.souris[0], self.souris[1] = x, y
            self.tick()
        return False

    def clic(self, x, y, duree=6):
        self.viser(x, y)
        self.cliquer(x, y)
        for _ in range(duree):
            self.souris[0], self.souris[1] = x, y
            self.tick()
        self.relacher()

    def relacher(self):
        if self.souris[2]:
            self.souris_n[1][self.souris[2] - 1] += 1
        self.souris[2] = 0

    def int67(self):
        self.w('ax', 0x8400)                      # pas d'EMS

    # --- DOS -----------------------------------------------------------------------------------
    def chemin(self, nom):
        nom = nom.replace("\\", "/")
        if len(nom) > 1 and nom[1] == ":":
            nom = nom[2:]
        if not nom.startswith("/"):
            nom = self.cwd + "/" + nom
        p = self.disque
        for partie in [x for x in nom.split("/") if x and x != "."]:
            trouve = None
            if p.is_dir():
                for e in p.iterdir():
                    if e.name.upper() == partie.upper():
                        trouve = e
                        break
            p = trouve if trouve is not None else p / partie.upper()
        return p

    def handle_libre(self):
        h = 5
        while h in self.fichiers:
            h += 1
        return h

    def int21(self):
        ax = self.r('ax')
        ah, al = ax >> 8, ax & 0xFF
        ok = lambda: self.carry(False)
        err = lambda e: (self.carry(True), self.w('ax', e))
        if self.trace:
            print(f"[dos] {ah:02x} al={al:02x} bx={self.r('bx'):04x} cx={self.r('cx'):04x} "
                  f"dx={self.r('dx'):04x}", file=sys.stderr)
        if ah == 0x30:
            self.w('ax', 0x0005)                  # DOS 5.0
            self.w('bx', 0)
            self.w('cx', 0)
        elif ah == 0x25:
            self.mu.mem_write(4 * al, struct.pack("<HH", self.r('dx'), self.r('ds')))
        elif ah == 0x35:
            off, seg = self.vecteur(al)
            self.w('bx', off)
            self.w('es', seg)
        elif ah == 0x4A:
            seg, n = self.r('es'), self.r('bx')
            libre = self.max_libre(seg)
            if n <= libre:
                self.blocs[seg] = n
                ok()
            else:
                err(8)
                self.w('bx', libre)
        elif ah == 0x48:
            n = self.r('bx')
            seg = self.allouer(n)
            if seg is None:
                err(8)
                self.w('bx', self.plus_grand())
            else:
                ok()
                self.w('ax', seg)
        elif ah == 0x49:
            self.blocs.pop(self.r('es'), None)
            ok()
        elif ah == 0x3D:
            nom = self.chaine(self.r('ds'), self.r('dx'))
            p = self.chemin(nom)
            if self.trace:
                print(f"[dos] ouvrir {nom} (tick {self.ticks})", file=sys.stderr)
            if not p.is_file():
                self.journal.append(("ouvrir?", nom))
                err(2)
                return
            h = self.handle_libre()
            self.fichiers[h] = [p, bytearray(p.read_bytes()), 0, False]
            self.journal.append(("ouvrir", nom))
            ok()
            self.w('ax', h)
        elif ah == 0x3C:
            nom = self.chaine(self.r('ds'), self.r('dx'))
            p = self.chemin(nom)
            h = self.handle_libre()
            self.fichiers[h] = [p, bytearray(), 0, True]
            self.journal.append(("creer", nom))
            ok()
            self.w('ax', h)
        elif ah == 0x3E:
            f = self.fichiers.pop(self.r('bx'), None)
            if f and f[3]:
                f[0].write_bytes(bytes(f[1]))
            ok()
        elif ah == 0x3F:
            h, n = self.r('bx'), self.r('cx')
            if h == 0:
                ok()
                self.w('ax', 0)
                return
            f = self.fichiers[h]
            data = f[1][f[2]: f[2] + n]
            lin = self.lin(self.r('ds'), self.r('dx'))
            self.mu.mem_write(lin, bytes(data))
            if data:                         # (overlays lus sur du code deja traduit par Unicorn)
                self.mu.ctl_remove_cache(lin, lin + len(data))
            for g in self.apres_lecture:
                g(self, f[0], f[2], lin, len(data))
            f[2] += len(data)
            ok()
            self.w('ax', len(data))
        elif ah == 0x40:
            h, n = self.r('bx'), self.r('cx')
            data = self.lit(self.r('ds'), self.r('dx'), n)
            if h in (1, 2):
                sys.stderr.write(data.decode("latin-1"))
            else:
                f = self.fichiers[h]
                f[1][f[2]: f[2] + n] = data
                f[2] += n
                f[3] = True
            ok()
            self.w('ax', n)
        elif ah == 0x42:
            f = self.fichiers[self.r('bx')]
            d = (self.r('cx') << 16) | self.r('dx')
            if d & 0x80000000:
                d -= 1 << 32
            f[2] = (0, f[2], len(f[1]))[al] + d
            ok()
            self.w('ax', f[2] & 0xFFFF)
            self.w('dx', f[2] >> 16)
        elif ah == 0x44:
            if al == 0:
                h = self.r('bx')
                self.w('dx', 0x80D3 if h < 5 else 0x0002)
                ok()
            else:
                self.w('ax', 0)
                ok()
        elif ah == 0x19:
            self.w('ax', (ax & 0xFF00) | 2)        # C:
        elif ah == 0x0E:
            self.w('ax', (ax & 0xFF00) | 3)
        elif ah == 0x47:
            self.mu.mem_write(self.lin(self.r('ds'), self.r('si')),
                              self.cwd.strip("/").replace("/", "\\").upper().encode() + b"\0")
            ok()
        elif ah == 0x3B:
            nom = self.chaine(self.r('ds'), self.r('dx'))
            p = self.chemin(nom)
            if p.is_dir():
                self.cwd = "/" + str(p.relative_to(self.disque)).replace(".", "")
                self.journal.append(("cd", nom))
                ok()
            else:
                err(3)
        elif ah in (0x07, 0x08, 0x01):          # lecture d'une touche (DOS)
            if not self.touches:
                self.attente = True
                return
            k = self.touches.pop(0)
            self.w('ax', (ax & 0xFF00) | (k & 0xFF))
        elif ah == 0x1A:
            self.dta = (self.r('ds'), self.r('dx'))
        elif ah == 0x2F:
            self.w('es', self.dta[0])
            self.w('bx', self.dta[1])
        elif ah == 0x2A:
            self.w('cx', 1990)
            self.w('dx', 0x0901)
            self.w('ax', (ax & 0xFF00) | 6)
        elif ah == 0x2C:
            c = self.ticks // 60
            self.w('cx', ((c // 3600 % 24) << 8) | (c // 60 % 60))
            self.w('dx', ((c % 60) << 8) | (self.ticks % 60 * 100 // 60))
        elif ah == 0x33:
            self.w('dx', self.r('dx') & 0xFF00)
        elif ah == 0x4E:
            nom = self.chaine(self.r('ds'), self.r('dx'))
            p = self.chemin(nom)
            if "*" in nom or "?" in nom or not p.exists():
                self.journal.append(("chercher?", nom))
                err(18)
                return
            dta = bytearray(43)
            dta[21] = 0x20
            struct.pack_into("<I", dta, 26, p.stat().st_size)
            dta[30:30 + len(p.name)] = p.name.upper().encode()
            self.mu.mem_write(self.lin(*self.dta), bytes(dta))
            ok()
        elif ah == 0x4F:
            err(18)
        elif ah == 0x09:
            sys.stderr.write(self.chaine(self.r('ds'), self.r('dx'), ord('$')))
        elif ah in (0x02, 0x06):
            sys.stderr.write(chr(self.r('dx') & 0xFF))
        elif ah == 0x4C or ah == 0x00:
            self.fini = al
            self.attente = True
        elif ah == 0x0B:
            self.w('ax', ax & 0xFF00)
        elif ah == 0x29:
            self.w('ax', ax & 0xFF00)
        elif ah == 0x58:
            ok()
            self.w('ax', 0)
        else:
            self.inconnu(f"int 21h ah={ah:02x}")
            err(1)

    def max_libre(self, seg):
        fin = FIN_MEM
        for s in self.blocs:
            if s > seg:
                fin = min(fin, s)
        return fin - seg

    def plus_grand(self):
        occ = sorted(self.blocs.items())
        best, cur = 0, None
        for i, (s, n) in enumerate(occ):
            debut = s + n + 1
            fin = occ[i + 1][0] if i + 1 < len(occ) else FIN_MEM
            best = max(best, fin - debut - 1)
        return max(best, 0)

    def allouer(self, n):
        occ = sorted(self.blocs.items())
        for i, (s, m) in enumerate(occ):
            debut = s + m + 1                     # (un paragraphe de MCB)
            fin = occ[i + 1][0] - 1 if i + 1 < len(occ) else FIN_MEM
            if fin - debut >= n:
                self.blocs[debut] = n
                return debut
        return None

    # --- marche --------------------------------------------------------------------------------
    def tranche(self, n=INSTR_TICK):
        a = self.lin(self.r('cs'), self.r('ip'))
        try:
            self.mu.emu_start(a, 0xFFFFFFFF, count=n)
        except UcError as e:
            raise Arret(f"{e} a {self.r('cs'):04x}:{self.r('ip'):04x}")

    def tick(self):
        """Une periode de 60 Hz, par tranches de 2 000 instructions ; les interruptions en
        attente (comme le PIC : une par ligne) sont livrees des que IF = 1 (horloge d'abord)."""
        if self.prevues and self.prevues[0][0] <= self.ticks and 9 not in self.en_attente:
            t, code = self.prevues.pop(0)
            self.en_attente[9] = code
        for _ in range(INSTR_TICK // 2000):
            self.livrer()
            self.tranche(2000)
            if self.fini is not None:
                return
        self.ticks += 1
        self.en_attente[8] = None
        self.livrer()
        for f in self.au_tick:
            f(self)

    def livrer(self):
        if not self.en_attente or not (self.mu.reg_read(UC_X86_REG_EFLAGS) & 0x200):
            return
        n = min(self.en_attente)
        code = self.en_attente.pop(n)
        if code is not None:
            self.port60 = code
            self.p64 = 0x1D
        self.hw(n)

    def appuyer(self, nom, duree=4, quand=None):
        """Touche nom (TOUCHES) appuyee au tick quand (defaut : maintenant), relachee duree
        ticks plus tard."""
        code = TOUCHES[nom.lower()]
        t = self.ticks if quand is None else quand
        self.prevues += [(t, code), (t + duree, code | 0x80)]
        self.prevues.sort()

    def jouer(self, script):
        """Script : lignes 'TICK touche NOM [DUREE]', 'TICK texte MOT', 'TICK clic X Y',
        'TICK souris X Y', 'TICK image FICHIER' (tick absolu ; '+N' : relatif a la ligne
        precedente ; une commande longue decale les suivantes), '#' : commentaire."""
        t = 0
        for ligne in script.splitlines():
            ligne = ligne.split("#")[0].split()
            if not ligne:
                continue
            t = self.ticks + int(ligne[0][1:]) if ligne[0].startswith("+") else int(ligne[0])
            while self.ticks < t and self.fini is None:
                self.tick()
            if len(ligne) < 2:
                continue
            if ligne[1] == "touche":
                self.appuyer(ligne[2], int(ligne[3]) if len(ligne) > 3 else 4)
            elif ligne[1] == "texte":               # lettres et chiffres, 8 ticks chacune
                for c in ligne[2]:
                    self.appuyer(c)
                    for _ in range(8):
                        self.tick()
            elif ligne[1] == "clic":
                self.clic(int(ligne[2]), int(ligne[3]))
            elif ligne[1] == "souris":
                self.viser(int(ligne[2]), int(ligne[3]))
            elif ligne[1] == "image":
                self.ecran()[0].save(ligne[2])

    def ecran(self):
        from PIL import Image
        mode = self.mu.mem_read(0x449, 1)[0]
        pix = bytes(self.mu.mem_read(0xA0000, 64000))
        im = Image.frombytes("P", (320, 200), pix)
        im.putpalette(bytes(min(255, v * 4 + v // 16) for v in self.dac))
        return im, mode


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("ticks", type=int, nargs="?", default=600)
    ap.add_argument("-i", "--images", help="dossier : une image toutes les 60 ticks")
    ap.add_argument("-t", "--trace", action="store_true")
    ap.add_argument("-s", "--script", help="fichier d'entrees (voir Banc.jouer)")
    ap.add_argument("-p", "--pas", help="fichier .npz : DGROUP a l'entree de chaque pas du vol")
    a = ap.parse_args()
    import time
    t0 = time.time()
    b = Banc(trace=a.trace)
    etats = []
    if a.pas:
        b.au_pas.append(lambda b: etats.append((b.pas, b.ticks, b.dgroup())))
    if a.images:
        Path(a.images).mkdir(parents=True, exist_ok=True)
        b.au_tick.append(lambda b: b.ticks % 60 or b.ecran()[0].save(f"{a.images}/t{b.ticks:05d}.png"))
    if a.script:
        b.jouer(Path(a.script).read_text())
    for t in range(a.ticks):
        if b.fini is not None:
            print(f"fin du programme ({b.fini}) au tick {b.ticks}")
            break
        b.tick()
    print(f"{b.ticks} ticks en {time.time() - t0:.1f} s ; {b.pas} pas du vol ; "
          f"cs:ip {b.r('cs'):04x}:{b.r('ip'):04x}")
    if a.pas:
        import numpy as np
        np.savez_compressed(a.pas, pas=np.array([e[0] for e in etats]),
                            ticks=np.array([e[1] for e in etats]),
                            dgroup=np.frombuffer(b"".join(e[2] for e in etats), np.uint8)
                            .reshape(len(etats), 0x10000))
        print(f"{len(etats)} etats -> {a.pas}")
    if a.trace:
        for j in b.journal:
            print(j)


if __name__ == "__main__":
    main()
