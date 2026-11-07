#!/usr/bin/env python3
"""Sums a Hatari DSP profile (debugger "dspprofile save") per routine of an a56 source: a
routine starts at a jsr target (or the entry labels), each address goes to the routine before
it; also the busiest labels of any kind (loops). Hatari's DSP runs twice as fast as the real
one (src/utils/dspspeed.s): its cycles per second are 64 M, the real Falcon's 32 M, so the
times below are given for the real Falcon (cycles / 32 M).
Usage: dspprof.py prof.txt src.a56 [frames rendered while profiling]
(PROTOD under Hatari renders one frame per VBL: frames = VBLs; "rd" is the wait for the host.)
"""
import re
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import dsp  # noqa: E402

prof, src = sys.argv[1], sys.argv[2]
frames = int(sys.argv[3]) if len(sys.argv) > 3 else None
_, syms = dsp.assemble(src)
text = open(src).read()
targets = set(re.findall(r"^\s+jsr\s+(\w+)", text, re.M)) | {"start"}
labels = {m.group(1) for m in re.finditer(r"^([A-Za-z_]\w*)\s+(?!equ\b)\S", text, re.M)}
code = sorted((a, n) for n, a in syms.items() if n in labels)
routines = sorted((a, n) for a, n in code if n in targets)


def owner(addr, table):
    name = "?"
    for a, n in table:
        if a > addr:
            break
        name = n
    return name


per_r, per_l, total = {}, {}, 0
for line in open(prof):
    m = re.match(r"^p:([0-9a-f]+) .*% \((\d+), (\d+), \d+\)", line)
    if not m:
        continue
    addr, cyc = int(m.group(1), 16), int(m.group(3))
    total += cyc
    r, lab = owner(addr, routines), owner(addr, code)
    per_r[r] = per_r.get(r, 0) + cyc
    per_l[lab] = per_l.get(lab, 0) + cyc

ms = (lambda c: f"{c / 32e3 / frames:6.2f} ms per frame (real)") if frames else (lambda c: "")
print(f"DSP cycles {total} ({total / 32e6:.2f} s on a real Falcon"
      + (f", {total / 32e3 / frames:.1f} ms per frame)" if frames else ")"))
idle = per_l.get("rd", 0)
if frames:
    print(f"work without the waits for the host (label rd): {(total - idle) / 32e3 / frames:.1f} ms per frame (real)")
print("per routine (jsr targets):")
for n, c in sorted(per_r.items(), key=lambda x: -x[1])[:20]:
    print(f"  {n:12s} {100 * c / total:5.1f} %  {ms(c)}")
print("busiest labels:")
for n, c in sorted(per_l.items(), key=lambda x: -x[1])[:45]:
    print(f"  {n:12s} {100 * c / total:5.1f} %  p:{syms.get(n, 0):04x}")
