#!/usr/bin/env python3
# Data of the Secret Missions 2 taken from the player's SM2.EXE (never distributed) : build/data/sm2.bin, read at
# the start from WCDATA\SM2.DAT (src/datafiles.i : sm2_data ; convert.i : cv_sm2, the same bytes).
#   +0 : the records of Doomsday then Jazz (2 x 0x26 bytes, SM2.EXE's DGROUP 0x18B6), as in 9912 : name, callsign
#        (+ 0xE), the words at + 0x1C and + 0x24 in the file's order, rank, missions, kills (+ 0x1E : 3 words) in 68000
#        order (state68 : 9912 + 0x26 k + 0x1E). Copied over pilots 5 and 2 between missions (mission_end.i).
# Usage : make_sm2.py [OUTPUT]
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SM2_EXE = ROOT / "orig/gog/SM2.EXE"
RECORDS = 0x14936                        # file offset : 0x1200 + 16 x 0x11E8 (its DGROUP) + 0x18B6
RECORD, N_RECORDS, SWAP = 0x26, 2, 0x1E  # (3 words from + 0x1E)


def sm2_data(exe):
    out = b""
    for k in range(N_RECORDS):
        r = exe[RECORDS + RECORD * k:RECORDS + RECORD * (k + 1)]
        w = struct.unpack_from("<3H", r, SWAP)
        out += r[:SWAP] + struct.pack(">3H", *w) + r[SWAP + 6:]
    return out


def main():
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/data/sm2.bin"
    d = sm2_data(SM2_EXE.read_bytes())
    output.write_bytes(d)
    print(f"{output.relative_to(ROOT)} : {len(d)} bytes")


if __name__ == "__main__":
    main()
