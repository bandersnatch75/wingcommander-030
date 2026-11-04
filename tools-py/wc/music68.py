#!/usr/bin/env python3
# src/music.i (the sound on a Roland MT-32, 68030) executed in Unicorn, for check_music.py -6 : the PC's
# memory mirrored at BASE (a far pointer seg:off -> BASE + 16 seg + off), a5 = the mirror of DGROUP, whose
# sound fields (772C-7A04, D400-D57F) are the 68030's (words and longs in 68000 order, pointers :
# addresses), the other bytes taken from the original before each call (the game's data : envelopes,
# 7732...). The MIDI bytes : mu_buf (mu_head). Raw binary at $1000 in build/u68/music_u.bin.
import struct
import subprocess
import sys
from pathlib import Path

from unicorn import Uc, UC_ARCH_M68K, UC_MODE_BIG_ENDIAN
from unicorn.m68k_const import (UC_CPU_M68K_M68030, UC_M68K_REG_A0, UC_M68K_REG_A5, UC_M68K_REG_A7,
                                UC_M68K_REG_D0, UC_M68K_REG_D1, UC_M68K_REG_D2, UC_M68K_REG_D3,
                                UC_M68K_REG_D4, UC_M68K_REG_PC)

sys.path.insert(0, str(Path(__file__).parent))
import make_music  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
FOLDER = ROOT / "build/u68"
BASE = 0x400000                 # the PC's first MB
STACK = 0x3F0000
RET = 0xF00                     # return address : the end of a call
SOUND = (range(0x772C, 0x7A05), range(0xD400, 0xD580))
HEAD = """ENTER\tmacro
\tmovem.l\td4-d7/a2-a4,-(sp)
\tendm
LEAVE\tmacro
\tmovem.l\t(sp)+,d4-d7/a2-a4
\trts
\tendm
\torg\t$1000
"""


def fields():
    """The sound's fields : (address, kind) ; kinds b byte, w word, l long, p pointer."""
    f = [(a, "w") for a in range(0x772C, 0x7744, 2)] + [(0x7744, "p"), (0x7748, "p")]
    for k in range(0x20):
        s = 0x774C + 14 * k
        f += [(s + i, "b") for i in range(6)] + [(s + 6, "w"), (s + 8, "w"), (s + 0xA, "p")]
    f += [(a, "b") for a in range(0x790C, 0x795F)] + [(0x795F, "l"), (0x7963, "l")]
    f += [(a, "b") for a in range(0x7967, 0x7A01)] + [(0x7A01, "w"), (0x7A03, "w")]
    f += [(a, "b") for a in range(0xD400, 0xD416)] + [(0xD416 + 4 * k, "p") for k in range(0x20)]
    f += [(a, "b") for a in range(0xD496, 0xD4B6)] + [(0xD4B6 + 4 * k, "l") for k in range(0x20)]
    f += [(0xD536 + 2 * k, "w") for k in range(0x20)] + [(0xD576, "w"), (0xD578, "w"), (0xD57A, "w")]
    return f + [(a, "b") for a in range(0xD57C, 0xD580)]


FIELDS = fields()


def assemble():
    FOLDER.mkdir(parents=True, exist_ok=True)
    text, bss, in_bss = [f"CV_ADLIB\tequ\t${make_music.ADLIB_STATE:x}"], [], False
    for line in ((ROOT / "src/music.i").read_text() + "\n" + (ROOT / "src/adlib.i").read_text()).splitlines():
        s = line.split(";")[0].split()
        if s[:1] == ["section"] or (len(s) > 1 and s[1] == "section"):
            in_bss = s[-1] == "bss"
            continue
        (bss if in_bss else text).append(line)
    src = HEAD + "\n".join(text) + "\n\teven\n" + "\n".join(bss) + "\n\teven\nend_binary:\n"
    (FOLDER / "music_u.s").write_text(src)
    r = subprocess.run([str(ROOT / "tools/bin/vasmm68k_mot"), "-m68030", "-Fbin", "-quiet",
                        "-L", str(FOLDER / "music_u.lst"), "-o", str(FOLDER / "music_u.bin"),
                        str(FOLDER / "music_u.s")], capture_output=True, text=True)
    if r.returncode:
        print(r.stdout[-4000:], r.stderr[-4000:])
        sys.exit(1)
    syms = {}
    inside = False
    for line in (FOLDER / "music_u.lst").read_text(errors="replace").splitlines():
        if line.startswith("Symbols by value:"):
            inside = True
        elif inside and len(line) > 9 and line[8] == " ":
            syms[line[9:].strip()] = int(line[:8], 16)
    return (FOLDER / "music_u.bin").read_bytes(), syms


class Music68:
    def __init__(self, ds):
        code, self.syms = assemble()
        u = self.u = Uc(UC_ARCH_M68K, UC_MODE_BIG_ENDIAN)
        u.ctl_set_cpu_model(UC_CPU_M68K_M68030)
        u.mem_map(0, 0x600000)
        u.mem_write(0x1000, code)
        self.ds = ds * 16                    # DGROUP (linear)
        self.a5 = BASE + self.ds

    def ptr68(self, p):
        return 0 if not p else BASE + (((p >> 16) * 16 + (p & 0xFFFF)) & 0xFFFFF)

    def start(self, pc, dgroup):
        """The PC's memory (bytes) and DGROUP : the sound's fields converted."""
        self.u.mem_write(BASE, bytes(pc))
        for a, k in FIELDS:
            if k == "w":
                self.u.mem_write(self.a5 + a, bytes(dgroup[a:a + 2][::-1]))
            elif k == "l":
                self.u.mem_write(self.a5 + a, bytes(dgroup[a:a + 4][::-1]))
            elif k == "p":
                self.u.mem_write(self.a5 + a, struct.pack(">I", self.ptr68(struct.unpack_from("<I", dgroup, a)[0])))

    def sync(self, dgroup):
        """The game's bytes of DGROUP (all but the sound's fields ; 7732 : the branch the game chose)."""
        self.u.mem_write(self.a5, bytes(dgroup[:0x772C]))
        self.u.mem_write(self.a5 + 0x7732, bytes(dgroup[0x7732:0x7734][::-1]))
        self.u.mem_write(self.a5 + 0x7A05, bytes(dgroup[0x7A05:0xD400]))
        self.u.mem_write(self.a5 + 0xD580, bytes(dgroup[0xD580:]))

    def copy(self, pc_read, p, n=0x10000):
        """Data at the far pointer p (a piece) mirrored from the PC's memory."""
        lin = ((p >> 16) * 16 + (p & 0xFFFF)) & 0xFFFFF
        n = min(n, 0x100000 - lin)
        self.u.mem_write(BASE + lin, bytes(pc_read(lin, n)))

    def call(self, name, d=(), a0=None):
        u = self.u
        head = struct.unpack(">H", u.mem_read(self.syms["mu_head"], 2))[0]
        regs = (UC_M68K_REG_D0, UC_M68K_REG_D1, UC_M68K_REG_D2, UC_M68K_REG_D3, UC_M68K_REG_D4)
        for r, v in zip(regs, d):
            u.reg_write(r, v & 0xFFFFFFFF)
        if a0 is not None:
            u.reg_write(UC_M68K_REG_A0, a0)
        u.reg_write(UC_M68K_REG_A5, self.a5)
        u.mem_write(STACK - 4, struct.pack(">I", RET))
        u.reg_write(UC_M68K_REG_A7, STACK - 4)
        u.emu_start(self.syms[name], RET, count=20_000_000)
        if u.reg_read(UC_M68K_REG_PC) != RET:
            raise RuntimeError(f"{name} : not over (pc {u.reg_read(UC_M68K_REG_PC):x})")
        new = struct.unpack(">H", u.mem_read(self.syms["mu_head"], 2))[0]
        buf = self.syms["mu_buf"]
        n = (new - head) & 0xFFF
        out = bytes(u.mem_read(buf + head, n)) if head + n <= 0x1000 else \
            bytes(u.mem_read(buf + head, 0x1000 - head)) + bytes(u.mem_read(buf, new))
        return list(out), u.reg_read(UC_M68K_REG_D0)

    def gaps(self, dgroup):
        """The sound's fields that differ from the original's DGROUP -> [(address, original, 68030)]."""
        r = []
        m = self.u.mem_read(self.a5, 0x10000)
        for a, k in FIELDS:
            if k == "b":
                o, v = dgroup[a], m[a]
            elif k == "w":
                o, v = struct.unpack_from("<H", dgroup, a)[0], struct.unpack_from(">H", m, a)[0]
            elif k == "l":
                o, v = struct.unpack_from("<I", dgroup, a)[0], struct.unpack_from(">I", m, a)[0]
            else:
                o = self.ptr68(struct.unpack_from("<I", dgroup, a)[0])
                v = struct.unpack_from(">I", m, a)[0]
            if o != v:
                r.append((a, o, v))
        return r
