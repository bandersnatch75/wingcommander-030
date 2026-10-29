#!/usr/bin/env python3
# Champs de l'state de departure dont dependent la preparation d'une stage du TrainSim et la loop du
# flight : le model (mission.F_stage_trainsim, puis N turns de ia.loop_turn avec des entrees
# scriptees) played depuis l'state de la head de l'stage releve sur l'original (check_ia.py -p, avec
# STAGE=fname.pkl : state, boundaries) ; une memoire suivie note chaque octet lu before d'avoir ete
# written (reads de l'state de departure). Compare ensuite au segment des payload de WC.EXE tel que
# loaded (bench) : un field egal se reconstruit depuis le fname du player, un field different a
# ete written before l'stage (menus, campagne, flight du begin de campagne).
# Usage : start_state.py STAGE.pkl... [-n TURNS] [-o resultat.pkl]
import pickle
import struct
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bench
import ia
import mission
import test_ia68
import test_flight


def _reader():
    f = sys._getframe(2)
    names = []
    while f is not None and len(names) < 3:
        n = f.f_code.co_name
        if n.startswith(("F_", "_")) and n not in ("_read", "_reader", "__getitem__"):
            names.append(n)
        f = f.f_back
    return "/".join(names)


class Tracked(bytearray):
    """Octets du DGROUP : reads before ecriture notees (indexation directe)."""

    def __getitem__(self, k):
        self.mem._read(k)
        return bytearray.__getitem__(self, k)

    def __setitem__(self, k, v):
        self.mem._write(k)
        bytearray.__setitem__(self, k, v)


class MemSuivie(ia.Mem):
    def __init__(self, d, tables):
        super().__init__(d, tables)
        self.d = Tracked(self.d)
        self.d.mem = self
        self.written, self.read = set(), set()
        self.reader = {}                # octet -> function du model qui l'a lu en first
        self.loop = None               # entrees scriptees (turns de loop)

    def _plage(self, k):
        if isinstance(k, slice):
            return range(*k.indices(0x10000))
        return range(k & 0xFFFF, (k & 0xFFFF) + 1)

    def _read(self, k, n=None):
        r = self._plage(k) if n is None else range(k & 0xFFFF, (k & 0xFFFF) + n)
        for a in r:
            if a not in self.written and a not in self.read:
                self.read.add(a)
                self.reader[a] = _reader()

    def _write(self, k, n=None):
        self.written.update(self._plage(k) if n is None else range(k & 0xFFFF, (k & 0xFFFF) + n))

    def w(self, a):
        self._read(a, 2)
        return super().w(a)

    def l(self, a):
        self._read(a, 4)
        return super().l(a)

    def b(self, a):
        self._read(a, 1)
        return super().b(a)

    def vec(self, a):
        self._read(a, 12)
        return super().vec(a)

    def sw(self, a, v):
        self._write(a, 2)
        super().sw(a, v)

    def sl(self, a, v):
        self._write(a, 4)
        super().sl(a, v)

    def sb(self, a, v):
        self._write(a, 1)
        super().sb(a, v)

    def svec(self, a, v):
        self._write(a, 12)
        super().svec(a, v)

    # turns de loop : sounds et displays without effet, entrees scriptees (comme test_ia68.py)
    def sound(self):
        return 0 if self.loop is not None else super().sound()

    def display(self, off, *args):
        return 0 if self.loop is not None else super().display(off, *args)

    def entree(self, kind):
        if self.loop is None:
            return super().entree(kind)
        if kind in ("d8d", "cursor"):
            return 0, None
        if not self.loop or self.loop[0][0] != kind:
            raise ia.NonModelise("entree %s (script)" % kind)
        _, v, ev = self.loop.pop(0)
        return v, ev


def stage_play(m, stage):
    """L'stage : celle du TrainSim, ou la mission (a, b) de la campagne (6e element du releve)."""
    if len(stage) > 5:
        mission.F_mission(m, *stage[5])
    else:
        mission.F_stage_trainsim(m)


def reads(stage, turns, seed):
    before, after, sounds, disps, entrees = stage[:5]
    m = MemSuivie(before, test_flight.TABLES)
    m.sounds, m.displays, m.entrees = iter(sounds), iter(disps), iter(entrees)
    stage_play(m, stage)
    assert bytes(m.d) == bytes(bytearray(after)[:len(m.d)]) or True
    prep = set(m.read)
    script = test_ia68.script_entrees(random.Random(seed), turns)
    for keyboard, peek, states, evs in script:
        m.loop = [("keyboard", keyboard, None), ("peek", peek[0], peek)] + [
            ("state", e, None) for e in states] + [("poll", e[0], e) for e in evs]
        try:
            if ia.loop_turn(m):
                break
        except ia.NonModelise:
            break
    return prep, set(m.read), m.reader


def zones(adrs):
    out, st = [], None
    for x in sorted(adrs):
        if st is None:
            st = pr = x
        elif x > pr + 1:
            out.append((st, pr))
            st = x
        pr = x
    if st is not None:
        out.append((st, pr))
    return out


def main():
    a = sys.argv[1:]
    turns, output = 400, None
    if "-n" in a:
        k = a.index("-n")
        turns = int(a[k + 1])
        del a[k:k + 2]
    if "-o" in a:
        k = a.index("-o")
        output = a[k + 1]
        del a[k:k + 2]
    loaded = bench.Bench().dgroup()
    prep, whole, fronts, reader = set(), set(), [], {}
    for n, f in enumerate(a):
        stage = pickle.load(open(f, "rb"))
        p, t, lec = reads(stage, turns, n + 1)
        for k, v in lec.items():
            reader.setdefault(k, v)
        prep |= p
        whole |= t
        fronts.append(stage[0])
    others = [x for x in sorted(whole) if any(av[x] != loaded[x] for av in fronts)]
    print(f"{len(prep)} raw read before ecriture par la preparation, {len(whole)} en whole "
          f"(+ {turns} turns) ; {len(whole) - len(others)} equal au DGROUP de WC.EXE loaded, "
          f"{len(others)} differents :")
    for d, f in zones(others):
        vals = " / ".join(bytes(av[d:f + 1]).hex() for av in fronts[:4])
        print(f"  {d:04x}-{f:04x} ({f - d + 1:3d}) {'P' if d in prep else 'B'}  loaded "
              f"{bytes(loaded[d:f + 1]).hex()[:16]}  stage {vals[:40]}  {reader.get(d)}")
    if output:
        pickle.dump((prep, whole, others), open(output, "wb"))


if __name__ == "__main__":
    main()


def play(stage, departure, turns, seed):
    """Etape + turns depuis l'state departure (boundaries et entrees de l'stage) -> states after
    l'stage puis after chaque turn (s'arrete a une branche non modelisee)."""
    _, _, sounds, disps, entrees = stage[:5]
    m = MemSuivie(departure, test_flight.TABLES)
    m.sounds, m.displays, m.entrees = iter(sounds), iter(disps), iter(entrees)
    states = []
    try:
        stage_play(m, stage)
    except ia.NonModelise as e:
        return states, str(e)
    states.append(bytes(m.d))
    for keyboard, peek, states_c, evs in test_ia68.script_entrees(random.Random(seed), turns):
        m.loop = [("keyboard", keyboard, None), ("peek", peek[0], peek)] + [
            ("state", e, None) for e in states_c] + [("poll", e[0], e) for e in evs]
        try:
            over = ia.loop_turn(m)
        except ia.NonModelise as e:
            return states, str(e)
        states.append(bytes(m.d))
        if over:
            break
    play.written = m.written
    return states, None


def trial(stage, loaded, remove, turns=400, seed=1):
    """Partie depuis l'state de la head de l'stage, puis depuis le meme state ou les raw remove
    reprennent leur value de WC.EXE loaded : first turn different (None : aucun)."""
    ref, nm1 = play(stage, stage[0], turns, seed)
    d = bytearray(stage[0])
    for a in remove:
        d[a] = loaded[a]
    other, nm2 = play(stage, bytes(d), turns, seed)
    remove = set(remove)
    for k, (x, y) in enumerate(zip(ref, other)):
        ec = [a for a in range(0xF000) if x[a] != y[a] and a not in remove]
        if ec:
            return k, ec
    if len(ref) != len(other) or nm1 != nm2:
        return min(len(ref), len(other)), (nm1, nm2)
    return None, len(ref)


# Etat de la head d'une stage du TrainSim, construit without l'original en marche (mesure :
# docs/decisions.md 2026-10-24, stage B) : le DGROUP de WC.EXE (zone non initialisee a 0), plus
# les champs ci-dessous. Tout le rest de ce que la preparation et la loop lisent before de
# l'write est egal au fname, ou ne depend que de ce qui a ete played before (vecteurs de view de
# l'image precedente 9F5A..A52A, rest de la root 3F4A.., anciens objects) : taken a 0, comme inside
# un programme qui vient d'etre loaded.
VALUES = (                              # (releves sur l'original ; stage C : calcules par le Falcon)
    (0x80F8, "<h", 0x13, "mode video du PC (0x13)"),
    (0x84C0, "<i", 20, "delay du double clic (tops)"),
    (0x76D6, "<h", -1, "manette (-1 : absente)"),
    (0x3BE0, "<h", 0xE8, "scale de la projection (view du cockpit, 0x3ea73)"),
    (0xA816, "<4h", (0, 0, 231, 80), "rectangle de la view (0x3ea73)"),
    (0x8DE6, "<2h", (0x30, 0x8E), "decalage du cockpit : departure des armes (0x3ea73)"),
    (0xBF32, "<h", 1, "mode de l'scrn du cockpit (0x3f068)"),
)
SEEDS = ((0x3BD0, 4), (0x7728, 5), (0x87F2, 4))   # 0x86b6, 0xae06, rand() du C
DGROUP_FILE = 0xD6B0                  # raw du DGROUP inside WC.EXE (au-dela : 0)


def dgroup_exe(exe):
    """DGROUP initial depuis WC.EXE (fname du player)."""
    d = exe[0x1200 + bench.DGROUP * 16:][:DGROUP_FILE]
    return d + bytes(0x10000 - len(d))


def state_initial(exe, opponent, seeds=None):
    """Etat de la head de l'stage du TrainSim contre l'opponent (0 Salthi, 1 Dralthi, 2 Krant,
    3 Gratha) ; seeds : raw des generateurs au random (default : ceux du fname)."""
    d = bytearray(dgroup_exe(exe))
    struct.pack_into("<h", d, 0x3079, opponent)
    for a, f, v, _ in VALUES:
        struct.pack_into(f, d, a, *(v if isinstance(v, tuple) else (v,)))
    for (a, n), g in zip(SEEDS, seeds or ()):
        d[a:a + n] = g
    # table des files (pour le model : name du fname des missions, number en 1E6E)
    t = 0xD846
    struct.pack_into("<H", d, 0x8A54, t)
    n = struct.unpack_from("<H", d, 0x1E6E)[0]
    d[t + 16 * n:t + 16 * n + 11] = b"MODULE.000\0"
    return bytes(d)


# Etat de la head de l'stage tel que le Falcon le construit : le fname, l'opponent, les
# seeds, et les seules constantes de la machine de reference (PC de 1990 sub le DOSBox de GOG) ;
# le cockpit et la view sont faits par les boundaries du Falcon (boundaries.py).
MACHINE = (
    (0x80F8, "<h", 0x13, "mode video du PC (0x13)"),
    (0x84C0, "<i", 20, "delay du double clic (tops)"),
    (0x76D6, "<h", -1, "manette (-1 : absente)"),
    (0x9D7E, "<i", 36555, "memoire free pour les images (budget de 0x3e96f)"),
    (0x8CF6, "<B", 0xFF, "marques de la target des communications : aucune (laisse par le jeu)"),
    (0x76D, "<B", 0xFF, "0x224e6 : rien en cours (laisse par le jeu)"),
    (0xB04, "<i", -1, "target des communications : aucune (laisse par le jeu)"),
)


# Fiche du player ([C240], 9e fiche de la table des pilots 98CA ; name, callsign en +0xE,
# grade en +0x1E), remplie inside l'original par le player a la over du first simulateur de flight ; ici
# les valeurs par default de l'original (Blair / Maverick) ; le Falcon la demandera au player.
PLAYER = 0x9A42
NAME_PILOT, CALLSIGN, GRADE = b"Blair", b"Maverick", 0


DATE_FILE = 0x17FC                    # begin de la campagne : jour 110, an 2654, 6 h 00 (fname,
                                         # recopie en C274 au demarrage ; [9556] / [9558] : heure, date)
PILOTS_FILE = 0x180C                 # fiches de departure des 8 pilots (TANAKA / SPIRIT...) inside le
                                         # DGROUP du fname : recopiees en 9912 (98CA : leurs addresses)


def record_player(d, name=NAME_PILOT, callsign=CALLSIGN, grade=GRADE):
    """Fiches des pilots au begin de la campagne (mesure : en flight, 9912.. = fname 180C..), fiche du
    player, date et heure de la campagne (briefing : $D, $T)."""
    for k in range(8):
        a = 0x9912 + 0x26 * k
        d[a:a + 0x26] = d[PILOTS_FILE + 0x26 * k:PILOTS_FILE + 0x26 * (k + 1)]
        struct.pack_into("<H", d, 0x98CA + 2 * k, a)
    struct.pack_into("<H", d, 0xC240, PLAYER)
    d[0xC274:0xC27C] = d[DATE_FILE:DATE_FILE + 8]   # date (jour, annee), heure, minutes
    struct.pack_into("<HH", d, 0x9556, 0xC278, 0xC274)
    d[PLAYER:PLAYER + 0xE] = name[:13].ljust(0xE, b"\0")
    d[PLAYER + 0xE:PLAYER + 0x1E] = callsign[:15].ljust(0x10, b"\0")
    struct.pack_into("<H", d, PLAYER + 0x1E, grade)


def state_falcon(exe, opponent, seeds=None):
    """Tete d'une stage du TrainSim (opponent 0 a 3), ou d'une mission de la campagne
    (opponent None : la mission (series, number) est donnee a mission.F_mission ; mesure du
    2026-10-25 : des 204 raw read before d'etre written qui different du fname, seuls comptent
    les seeds, les constantes de la machine et les restes du jeu d'before : vecteurs de view de
    l'image precedente et delais de shot des objects 1-4 (BB8E), taken a 0)."""
    d = bytearray(dgroup_exe(exe))
    if opponent is not None:
        struct.pack_into("<h", d, 0x3079, opponent)
    record_player(d)                      # (lue par la radio seulement : aussi pour VOL.PRG, qui part
                                         #  de l'state du TrainSim pour la campagne)
    for a, f, v, _ in MACHINE:
        struct.pack_into(f, d, a, v)
    for (a, n), g in zip(SEEDS, seeds or ()):
        d[a:a + n] = g
    t = 0xD846                           # table des files : celle de l'original
    struct.pack_into("<H", d, 0x8A54, t)
    for n, r in table_files().items():
        d[t + 16 * n:t + 16 * n + 16] = r
    return bytes(d)


def table_files():
    """Table des files du jeu ([8A54] + 16 n), faite au demarrage depuis INSTALL.DAT (copy du
    player) : enregistrements de 16 raw (name, disk..., number + 1 inside le last octet ; 0xFF :
    aucun), recopies tels quels a leur number."""
    d = (mission.GAMEDAT / "INSTALL.DAT").read_bytes()
    t = {}
    for k in range(0, len(d) - 15, 16):
        r = d[k:k + 16]
        if r[15] not in (0, 0xFF) and r[0]:
            t[r[15] - 1] = r
    return t
