#!/usr/bin/env python3
# Verifie les modeles de l'display du flight (cockpit, textes, instruments : cockpit.py) contre
# l'original execute inside le bench (bench.py). Un "site" = un morceau de code de l'original, de sound
# entree a sa output (call d'une function : de l'instruction d'call a celle qui follow ; ou function
# entiere, de sound entree a sound retour). A l'entree, le first Mo entier est copy inside une memoire
# du model (pc.MemPC) et le model du site l'execute ; a la output, la memoire de l'original doit
# etre la meme : le DGROUP (outside stack et outside state du pilote du sound, change par les interruptions),
# l'scrn VGA, et whole octet que le model a written. Etat de la rotation de SUPERTM : cs:[0x4aa].
# Usage : check_pc.py [-p] [-t] [-w] [-n] [-r] [-s SCRIPT] [-i FOLDER] [ADVERSAIRE] [STEP [GRAINE]] [SITE...]
# (-s tools-py/wc/scripts/campaign.txt : premiere mission de la campagne ; -n : every les 100 step,
# player place near du point de navigation choisi (660D) : arrivee 0x22bb7 ; -r : every les 60 step,
# message radio en waiting (D236 + k, 0 a 10) pour un ship k au random : 0x26230)
import random
import struct
import sys
from pathlib import Path

import numpy as np
from unicorn import UC_HOOK_CODE

sys.path.insert(0, str(Path(__file__).parent))
import bench  # noqa: E402
import cockpit  # noqa: E402
import ia  # noqa: E402
import pc  # noqa: E402
import check_ia  # noqa: E402

ENEMIES = {"salthi": (72, 45), "dralthi": (72, 150), "krant": (250, 45), "gratha": (250, 150)}
VGA = (0xA0000, 0xA0000 + 64000)
# raw du DGROUP changes par les interruptions (horloge, music, souris) pendant un site
NOISE = set(range(0x7700, 0x7A39)) | set(range(0x84B0, 0x84BC)) | set(range(0xD400, 0xD580))   # (D500..D57F :
# music, interpretee par l'interruption de l'horloge : 0xc04f ; 79B9..7A38 : touches enfoncees, par code
# de touche, ecrites par l'interruption du keyboard)


def main():
    a = sys.argv[1:]
    folder = None
    shot = prep = pause = nav = radio = False
    fname = None
    while a[:1] in (["-t"], ["-p"], ["-w"], ["-s"], ["-n"], ["-r"]):
        if a[0] == "-s":                 # other parcours (scripts/campaign.txt : flight de la campagne)
            fname = a[1]
            a = a[2:]
            continue
        shot = shot or a[0] == "-t"        # la souris aimed l'objet 1 et tire
        prep = prep or a[0] == "-p"      # depuis la preparation de la mission
        pause = pause or a[0] == "-w"    # pause between les vagues forcee (C4 = 40) every les 150 step
        nav = nav or a[0] == "-n"
        radio = radio or a[0] == "-r"
        a = a[1:]
    if a[:1] == ["-i"]:
        folder = Path(a[1])
        folder.mkdir(parents=True, exist_ok=True)
        a = a[2:]
    enemy = a.pop(0) if a and a[0] in ENEMIES else "salthi"
    nsteps = int(a[0]) if a and a[0].isdigit() else 200
    if a and a[0].isdigit():
        a.pop(0)
    rnd = random.Random(int(a.pop(0)) if a and a[0].isdigit() else 1)
    choice = a or list(cockpit.SITES)
    b = bench.Bench()
    script = (bench.ROOT / "tools-py/wc/scripts/simulator.txt").read_text()
    lines = script.splitlines()
    k_click = [k for k, x in enumerate(lines) if "click 72 45" in x][0]
    if fname:
        lc = Path(fname).read_text().splitlines()
        if prep:                         # (campagne : jusqu'au clic sur "Mission Hangar")
            lc = lc[:[k for k, x in enumerate(lc) if "click 300 50" in x][0]]
        b.play("\n".join(lc))
    elif prep:                           # (hooks placed before le clic sur l'opponent)
        b.play("\n".join(lines[:k_click]))
    else:
        b.play(script.replace("click 72 45", "click %d %d" % ENEMIES[enemy]))
    mu = b.mu
    ds = b.base + bench.DGROUP
    # state du pilote STRAX (sound, music : gestionnaire de l'horloge, int 8), change a chaque tick :
    # outside des releves et des comparaisons
    pil = b.vector(8)[1] * 16
    noise_lin = range(pil, pil + 0x400)
    stats = {name: [0, 0, 0, None, 0] for name in choice}  # calls, gaps, non modelises, exemple, music
    waiting = {}

    def state_addr(ram):
        return struct.unpack_from("<H", ram, ds * 16 + 0x7A8C)[0] * 16 + 0x4AA

    def entree(name, check_code=True):
        off_ = cockpit.SITES[name][0]
        msq = check_ia._mask(off_, 16)
        expected = check_ia.EXE[off_:off_ + 16]

        def f(mu_, addr, size, _):
            if off_ >= 0x20BC0 and check_code:   # (overlay deplace : other code ici ?)
                seen = bytes(mu.mem_read(addr, 16))
                if any(k and seen[j] != expected[j] for j, k in enumerate(msq)):
                    return
            ram = bytearray(mu.mem_read(0, 0x100000))
            sp = b.r('sp')
            if cockpit.SITES[name][0] >= 0x20BC0 or len(cockpit.SITES[name]) > 3:   # function entiere
                ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
                output = cs * 16 + ip
                args = struct.unpack("<8h", mu.mem_read(b.r('ss') * 16 + sp + 4, 16))
            else:
                output = b.base * 16 + cockpit.SITES[name][1] - 0x1200
                args = ()
            waiting[output] = (name, ram, args, sp, b.r('ss'), len(sounds), {r: b.r(r) for r in ('si', 'di', 'bp')}, len(fronts), list(b.dac))
            if ("s", output) not in hooks:
                hooks["s", output] = mu.hook_add(UC_HOOK_CODE, output_, None, output, output)
        return f

    def output_(mu_, addr, size, _):
        if addr not in waiting:
            return
        name, ram0, args, sp, ss, n0, regs, f0, dac0 = waiting[addr]
        if not 0 <= ((b.r('sp') - sp) & 0xFFFF) <= 0x20:
            return
        del waiting[addr]
        compare(name, ram0, args, sp, ss, n0, regs, f0, dac0)

    def compare(name, ram0, args, sp, ss, n0, regs, f0, dac0):
        """Le site rejoue par le model ; l'horloge 84B4 (ticks de 60 Hz, interruption) qui a change
        pendant le site : rejoue avec chacune de ses valeurs (le model la lit a un moment de sound
        choice), le first without gap retenu."""
        ram1 = bytes(mu.mem_read(0, 0x100000))
        h0 = struct.unpack_from("<I", ram0, ds * 16 + 0x84B4)[0]
        h1 = struct.unpack_from("<I", ram1, ds * 16 + 0x84B4)[0]
        hs = range(h0, h1 + 1) if 0 < h1 - h0 < 8 else [h0]
        for k, h in enumerate(hs):
            r0 = bytearray(ram0)
            struct.pack_into("<I", r0, ds * 16 + 0x84B4, h)
            if comparer1(name, r0, ram1, args, sp, ss, n0, regs, f0, dac0, k == len(hs) - 1):
                return

    def comparer1(name, ram0, ram1, args, sp, ss, n0, regs, f0, dac0, last):
        m = pc.MemPC(bytearray(ram0), ds)
        m.state_rot = struct.unpack_from("<H", ram0, state_addr(ram0))[0]
        m.sounds = iter(sounds[n0:])
        m.regs = regs
        m.boundaries = iter(fronts[f0:])
        m.dac = list(dac0)
        m.t = check_ia.test_flight.TABLES
        st = stats[name]
        try:
            cockpit.SITES[name][2](m, *args)
        except ia.NonModelise as e:
            st[0] += 1
            st[2] += 1
            st[3] = st[3] or str(e)
            if "boundary" in str(e):
                print(f"  {name} : boundaries relevees {[(hex(f[0]), len(f[1]), hex(f[2])) for f in fronts[f0:]]}"
                      f" A812 {struct.unpack_from('<6H', ram0, ds * 16 + 0xA812)} -> "
                      f"{struct.unpack_from('<6H', ram1, ds * 16 + 0xA812)} C2 {struct.unpack_from('<h', ram1, ds * 16 + 0xC2)}")
            return True
        r = m.ram
        bas, haut = ss * 16 + ((sp - 0x800) & 0xFFFF), ss * 16 + sp + 0x40
        gaps = [x for x in range(ds * 16, ds * 16 + 0x10000)
                  if r[x] != ram1[x] and x - ds * 16 not in NOISE and not bas <= x < haut]
        # pointeurs to des variables locales (contexte de wctext 80CC, wctext en cours 80E2 : 0x235b0) :
        # stack de l'original, zone LOCALS du model
        for a in (0x80CC, 0x80E2):
            vo = struct.unpack_from("<H", ram1, ds * 16 + a)[0]
            vm = struct.unpack_from("<H", r, ds * 16 + a)[0]
            if vo != vm and bas <= ds * 16 + vo < haut + 0x100 \
                    and cockpit.LOCALS <= vm < cockpit.LOCALS + 0x200:
                gaps = [x for x in gaps if x - ds * 16 not in (a, a + 1)]
        v = np.frombuffer(ram1, np.uint8)
        mo = np.frombuffer(bytes(r), np.uint8)
        av = np.frombuffer(bytes(ram0), np.uint8)
        outside = np.nonzero((mo != av) & (mo != v))[0]
        gaps += [int(x) for x in outside if not ds * 16 <= x < ds * 16 + 0x10000 and not bas <= x < haut
                   and x not in noise_lin]
        gaps += [int(x) for x in np.nonzero(mo[VGA[0]:VGA[1]] != v[VGA[0]:VGA[1]])[0] + VGA[0]
                   if not (mo[x] != av[x])]
        if getattr(m, "musics", None):   # (pilote de la music : boundary ; seules les ecritures
            st[4] += 1                      # du model sont comparees)
            gaps = [x for x in gaps if r[x] != ram0[x]]
        if m.dac != list(b.dac):
            gaps.append("dac")
        if m.state_rot != struct.unpack_from("<H", ram1, state_addr(ram1))[0]:
            gaps.append("state")
        if gaps and not last:
            return False
        st[0] += 1
        if gaps:
            st[1] += 1
            if st[1] <= 3:
                desc = [(hex(x - ds * 16) if isinstance(x, int) and ds * 16 <= x < ds * 16 + 0x10000
                         else (hex(x) if isinstance(x, int) else x),
                         ram1[x] if isinstance(x, int) else "", r[x] if isinstance(x, int) else "")
                        for x in gaps[:10]]
                print(f"  {name} (step {b.step}) : {len(gaps)} raw d'gap (address, original, model) {desc}"
                      f" ; sounds joues par le model : {len(sounds[n0:]) - len(list(m.sounds))}")
                if folder:
                    from PIL import Image
                    pal = bytes(min(255, v_ * 4 + v_ // 16) for v_ in b.dac)
                    for n_, im in (("original", ram1), ("model", bytes(r))):
                        i = Image.frombytes("P", (320, 200), bytes(im[VGA[0]:VGA[1]]))
                        i.putpalette(pal)
                        i.save(folder / f"{name}_{st[1]}_{n_}.png")
        return True

    hooks = {}
    placed = set()
    sounds, att_sound = [], set()               # poignees rendues par le pilote du sound (0xb343)

    def sound_entry(mu_, addr, size, _):
        sp = b.r('sp')
        ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
        ret = cs * 16 + ip
        att_sound.add((ret, (sp + 4) & 0xFFFF))
        if ("sound", ret) not in hooks:
            hooks["sound", ret] = mu.hook_add(UC_HOOK_CODE, sound_return, None, ret, ret)

    def sound_return(mu_, addr, size, _):
        if (addr, b.r('sp')) in att_sound:
            att_sound.discard((addr, b.r('sp')))
            sounds.append(ia.s32((b.r('dx') << 16) | b.r('ax')))
    fronts, att_fr = [], {}                 # boundaries rejouees : (off, ecritures, dx:ax)

    def fr_entry(off):
        def f(mu_, addr, size, _):
            if att_fr:                      # (appelee par une other boundary : inside sound releve)
                return
            sp = b.r('sp')
            ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
            att_fr[cs * 16 + ip] = (off, bytes(mu.mem_read(0, 0x100000)), sp)
            if ("fr", cs * 16 + ip) not in hooks:
                hooks["fr", cs * 16 + ip] = mu.hook_add(UC_HOOK_CODE, fr_return, None, cs * 16 + ip,
                                                           cs * 16 + ip)
        return f

    def fr_return(mu_, addr, size, _):
        if addr not in att_fr or not 4 <= ((b.r('sp') - att_fr[addr][2]) & 0xFFFF) <= 0x20:
            return                          # (retf ou retf n)
        off, before, _ = att_fr.pop(addr)
        after = bytes(mu.mem_read(0, 0x100000))
        a0 = np.frombuffer(before, np.uint8)
        a1 = np.frombuffer(after, np.uint8)
        scr = [(int(x), int(a1[x])) for x in np.nonzero(a0 != a1)[0]
               if x >= ds * 16 and x not in noise_lin]   # (en dessous : code et state des interruptions)
        fronts.append((off, scr, (b.r('dx') << 16) | b.r('ax')))
    for off in cockpit.BOUNDARIES:
        if off < 0x20BC0:
            a_ = b.base * 16 + off - 0x1200
            mu.hook_add(UC_HOOK_CODE, fr_entry(off), None, a_, a_)
    a_sound = check_ia.address(b, check_ia.PILOT_SOUND)
    mu.hook_add(UC_HOOK_CODE, sound_entry, None, a_sound, a_sound)

    def fr_entry_ovl(off):
        g = fr_entry(off)
        expected, msq = check_ia.EXE[off:off + 16], check_ia._mask(off, 16)

        def f(mu_, addr, size, x):
            seen = bytes(mu.mem_read(addr, 16))
            if not any(k and seen[j] != expected[j] for j, k in enumerate(msq)):
                g(mu_, addr, size, x)
        return f
    fr_set = set()

    def stub(off):
        """Adresse lineaire du point d'entree resident (stub de VROOMM) de la function off d'un
        overlay : passage oblige des calls lointains, a une address fixe."""
        for o in check_ia.OVS:
            for k, e in enumerate(o["entrees"]):
                if o["fname"] + e == off:
                    return b.base * 16 + o["seg"] * 16 + 0x20 + 5 * k
        return None
    for off in cockpit.BOUNDARIES:
        if off >= 0x20BC0 and stub(off):
            mu.hook_add(UC_HOOK_CODE, fr_entry(off), None, stub(off), stub(off))
    for name in choice:
        off = cockpit.SITES[name][0]
        if off >= 0x20BC0 and stub(off):
            mu.hook_add(UC_HOOK_CODE, entree(name, check_code=False), None, stub(off), stub(off))

    def hook():
        check_ia._LOADED.clear()
        for off in cockpit.BOUNDARIES:        # (boundaries inside un overlay)
            if off >= 0x20BC0:
                try:
                    addr = check_ia.address(b, off)
                except AssertionError:
                    continue
                if (off, addr) not in fr_set:
                    fr_set.add((off, addr))
                    mu.hook_add(UC_HOOK_CODE, fr_entry_ovl(off), None, addr, addr)
        for name in choice:
            off = cockpit.SITES[name][0]
            try:
                addr = check_ia.address(b, off)
            except AssertionError:
                continue
            if bytes(mu.mem_read(addr, 3)) != check_ia.EXE[off:off + 3]:
                continue
            if (name, addr) not in placed:
                placed.add((name, addr))
                mu.hook_add(UC_HOOK_CODE, entree(name), None, addr, addr)
    hook()
    b.after_read.append(lambda b_, path, *_: hook() if "WC.EXE" in str(path).upper() else None)
    if prep:
        # pendant la preparation, les overlays se chargent et se deplacent : leurs fonctions
        # (sites et boundaries) sont reconnues a chaque instruction, jusqu'au first turn (0x6ec4)
        signes = {}
        functions_ovl = {n for n in choice if cockpit.SITES[n][0] >= 0x20BC0}
        for off, f in ([(cockpit.SITES[n][0], entree(n, check_code=False)) for n in choice]
                       + [(o, fr_entry(o)) for o in cockpit.BOUNDARIES]):
            if off >= 0x20BC0:
                signes.setdefault(check_ia.EXE[off:off + 6], []).append(
                    (check_ia.EXE[off:off + 24], check_ia._mask(off), f))

        def everywhere(mu_, addr, size, x):
            sp_ = b.r('sp')                 # retours (address corrigee si l'overlay a bouge : stack)
            for key, v in list(waiting.items()):
                if v[0] in functions_ovl and 4 <= ((sp_ - v[3]) & 0xFFFF) <= 0x20:
                    del waiting[key]
                    compare(*v)
            for key, (o_, av_, s0) in list(att_fr.items()):
                if 4 <= ((sp_ - s0) & 0xFFFF) <= 0x20:
                    fr_return(mu_, key, size, x)
            if mu_.mem_read(addr, 1)[0] != 0x55:
                return
            for sig, mask, f in signes.get(bytes(mu_.mem_read(addr, 6)), ()):
                lu = mu_.mem_read(addr, 24)
                if all(lu[k] == sig[k] for k in range(24) if mask[k]):
                    f(mu_, addr, size, x)
        if fname:                      # (campagne : hooks everywhere after le briefing)
            b.click(300, 50)
            while b.ticks < check_ia.PREP_CAMPAIGN:
                b.tick()
        h_glob = mu.hook_add(UC_HOOK_CODE, everywhere)
        mu.ctl_flush_tb()
        turn = [False]
        a_turn = b.base * 16 + 0x6EC4 - 0x1200
        h_turn = mu.hook_add(UC_HOOK_CODE, lambda *_: turn.__setitem__(0, True), None, a_turn, a_turn)
        rest = "\n".join(lines[k_click:]).replace("click 72 45", "click %d %d" % ENEMIES[enemy])
        if not fname:
            b.play(rest.splitlines()[0])
        while not turn[0] and b.done is None:
            b.tick()
        mu.hook_del(h_glob)
        mu.hook_del(h_turn)
        if not fname:
            b.play("\n".join(rest.splitlines()[1:]))
    p0, t0 = b.step, b.ticks
    keys = ["up", "down", "left", "right", "+", "-"]
    last = [None]
    last_n, last_r = [None], [None]
    while b.step < p0 + nsteps and b.ticks < t0 + 8 * nsteps and b.done is None:
        if pause and b.step % 150 == 75 and last[0] != b.step and not waiting:
            last[0] = b.step
            d = b.dgroup()
            if struct.unpack_from("<h", d, 0xC4)[0] == 0:
                mu.mem_write(ds * 16 + 0xC4, struct.pack("<h", 40))
        if nav and b.step % 100 == 50 and last_n[0] != b.step and not waiting:
            last_n[0] = b.step
            d = b.dgroup()
            n_ = struct.unpack_from("<b", d, 0x660D)[0]
            if 0 <= n_ < d[0xBD18]:
                x_, y_, z_ = struct.unpack_from("<3i", d, 0xD263 + 0x19 * n_)
                mu.mem_write(ds * 16 + ia.pv(0), struct.pack("<3i", x_, y_, z_ - 800))
                print(f"  (step {b.step} : player au point {n_})")
        if radio and b.step % 60 == 30 and last_r[0] != b.step and not waiting:
            last_r[0] = b.step
            d = b.dgroup()
            ks = [k for k in range(1, 10) if struct.unpack_from("<h", d, ia.TYPE + 2 * k)[0] >= 0xC]
            if ks:
                k = rnd.choice(ks)
                mu.mem_write(ds * 16 + 0xD236 + k, bytes([rnd.randint(0, 10)]))
        if b.ticks % 50 == 0:
            hook()
        if shot:
            d = b.dgroup()
            ex, ey, cx, cy = (struct.unpack_from("<h", d, a_)[0]
                              for a_ in (ia.SCREEN_X + 2, 0xAD44 + 2, 0x3BE4, 0x3BE6))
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
            b.press(rnd.choice(keys), rnd.randint(4, 30))
        b.tick()
    print(f"{enemy} : {b.step - p0} step")
    for name, (n, f, nm, ex, mus) in stats.items():
        print(f"  {name:<14} {n:5d} calls, {f} avec gap" + (f", {nm} non modelises ({ex})" if nm else "")
              + (f", {mus} avec la music" if mus else ""))
    import pilots
    print("  pilots :", dict(pilots.COUNT))


if __name__ == "__main__":
    main()
