#!/usr/bin/env python3
# The sound for the 68030 (src/sound.i), taken from the player's copy (never distributed) :
# build/data/music.bin.
#   +0 : number of pieces (long : 41), then their offsets from the start of the file (longs) ;
#   then the offset of the start's messages (long) ;
#   the pieces : the blocks of MUSIC.MID, decompressed (Origin's MIDI files), each at an even offset ;
#   the start's messages (music.start_messages : the Roland driver of STRAX.DRV block 0, the timbres of
#   WINGLDR.TIM block 0) : number (word), then per message : length (word), bytes (even).
# Usage : make_music.py [OUTPUT]
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import mission  # noqa: E402
import music  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def build():
    pieces = []
    n = 0
    while True:
        try:
            pieces.append(mission.block("MUSIC.MID", n))
        except IndexError:
            break
        n += 1
    head = 4 + 4 * len(pieces) + 4
    out = bytearray(head)
    struct.pack_into(">I", out, 0, len(pieces))
    for k, p in enumerate(pieces):
        struct.pack_into(">I", out, 4 + 4 * k, len(out))
        out += p
        if len(out) & 1:
            out.append(0)
    struct.pack_into(">I", out, 4 + 4 * len(pieces), len(out))
    msgs = music.start_messages(mission.block("STRAX.DRV", 0), mission.block("WINGLDR.TIM", 0))
    out += struct.pack(">H", len(msgs))
    for m, _ in msgs:
        out += struct.pack(">H", len(m)) + bytes(m)
        if len(m) & 1:
            out.append(0)
    return bytes(out), len(pieces), len(msgs)


def main():
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/data/music.bin"
    data, n, k = build()
    path.write_bytes(data)
    print(f"{path.name} : {n} pieces, {k} start messages, {len(data)} bytes")


if __name__ == "__main__":
    main()
