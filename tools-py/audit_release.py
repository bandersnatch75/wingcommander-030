#!/usr/bin/env python3
# Audit before publishing (docs/diffusion.md, step E2) : every window of 32 bytes of the player's copy (orig/gog :
# the files as they are and the blocks of their containers, decompressed) searched in every object of the git
# history (all the branches) and in the files given (the release archive's contents). Trivial windows (fewer
# than 8 different byte values : zeros, a repeated byte, small tables) are not reported. Exit code 1 if
# anything of the copy is found.
# Usage : audit_release.py [--head | --since REF] [FILE...]   (no FILE : the git history only ; --head : the objects
# of HEAD only, not the whole history ; --since REF : the objects of the commits of HEAD not in REF, the ones a push
# of HEAD over REF publishes ; the default, all the refs, includes a local stash)
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools-py/wc"))
import container  # noqa: E402

W = 32
K = np.array([0x9E3779B97F4A7C15, 0xC2B2AE3D27D4EB4F, 0x165667B19E3779F9, 0x27D4EB2F165667C5], np.uint64)


def hashes(d):
    """Hash of every window of W bytes of d (uint64 array, one per offset)."""
    a = np.frombuffer(d, np.uint8)
    n = len(a) - W + 1
    if n <= 0:
        return np.zeros(0, np.uint64)
    q = np.zeros(len(a) - 7, np.uint64)            # little-endian long long at each offset
    for k in range(8):
        q |= a[k:len(a) - 7 + k].astype(np.uint64) << np.uint64(8 * k)
    with np.errstate(over="ignore"):
        h = q[0:n] * K[0] ^ q[8:n + 8] * K[1] ^ q[16:n + 16] * K[2] ^ q[24:n + 24] * K[3]
    return h


def sources():
    """(name, bytes) : the files of the copy and their decompressed blocks."""
    for f in sorted((ROOT / "orig/gog").rglob("*")):
        if not f.is_file() or f.suffix.lower() == ".pdf":
            continue
        d = f.read_bytes()
        yield str(f.relative_to(ROOT / "orig/gog")), d
        try:
            bl = container.blocks(d)
        except Exception:
            bl = None
        for k, b in enumerate(bl or ()):
            if b[1] == 1 and b[3]:                  # (the LZW blocks : the raw ones are already in the file)
                yield f"{f.relative_to(ROOT / 'orig/gog')} block {k}", b[3]


def trivial(w):
    return len(set(w)) < 8


def targets(files, revs):
    """(name, bytes) : the blobs of the git history (or of the revisions revs), then the files given."""
    objs = subprocess.run(["git", "-C", str(ROOT), "rev-list", "--objects"] + revs,
                          capture_output=True, text=True, check=True).stdout.split("\n")
    seen = {}
    for line in objs:
        if line.strip():
            sha, _, path = line.partition(" ")
            seen.setdefault(sha, path)
    p = subprocess.Popen(["git", "-C", str(ROOT), "cat-file", "--batch"], stdin=subprocess.PIPE,
                         stdout=subprocess.PIPE)
    for sha, path in seen.items():
        p.stdin.write((sha + "\n").encode())
        p.stdin.flush()
        head = p.stdout.readline().split()
        size = int(head[2])
        data = p.stdout.read(size)
        p.stdout.read(1)
        if head[1] == b"blob":
            yield f"git {sha[:10]} {path}", data
    p.stdin.close()
    p.wait()
    for f in files:
        yield f, Path(f).read_bytes()


def main():
    print("hashing the copy...", flush=True)
    names, data, hs, src = [], [], [], []
    for k, (name, d) in enumerate(sources()):
        names.append(name)
        data.append(d)
        h = hashes(d)
        hs.append(h)
        src.append(np.full(len(h), k, np.int32))
    h_all = np.concatenate(hs)
    s_all = np.concatenate(src)
    o_all = np.concatenate([np.arange(len(h), dtype=np.int64) for h in hs])
    order = np.argsort(h_all)
    h_all, s_all, o_all = h_all[order], s_all[order], o_all[order]
    print(f"{len(h_all)} windows from {len(names)} files and blocks", flush=True)
    args = sys.argv[1:]
    revs = ["--all"]
    if "--head" in args:
        args.remove("--head")
        revs = ["--no-walk", "HEAD"]
    if "--since" in args:
        k = args.index("--since")
        revs = ["HEAD", "--not", args[k + 1]]
        del args[k:k + 2]
    found = 0
    for tname, t in targets(args, revs):
        th = hashes(t)
        if not len(th):
            continue
        idx = np.searchsorted(h_all, th)
        idx[idx >= len(h_all)] = 0
        hit = np.nonzero(h_all[idx] == th)[0]
        last = -W
        for off in hit:
            if off < last + W:
                continue
            w = t[off:off + W]
            k = idx[off]
            so, oo = s_all[k], o_all[k]
            if data[so][oo:oo + W] != w or trivial(w):
                continue
            print(f"FOUND {tname} +{off:#x} : {names[so]} +{oo:#x} {bytes(w)!r}")
            found += 1
            last = off
    print(f"audit : {found} window(s) of the copy found")
    sys.exit(1 if found else 0)


if __name__ == "__main__":
    main()
