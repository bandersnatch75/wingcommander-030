#!/usr/bin/env python3
# Decompression LZW d'Origin (hypothese : celle d'Ultima VI) : 4 raw = size decompressee
# (petit-boutiste), puis codes de 9 a 12 bits read bit de weight faible d'abord ; 0x100 = remise a
# zero du dictionnaire, 0x101 = over.
import sys

def lzw(d, begin=0):
    size = int.from_bytes(d[begin:begin + 4], "little")
    pos = (begin + 4) * 8
    span, following = 9, 0x102
    table = {i: bytes([i]) for i in range(256)}
    output = bytearray()
    prev = None
    end_bits = len(d) * 8
    while len(output) < size and pos + span <= end_bits:
        byte_data = d[pos // 8: pos // 8 + 3] + b"\0\0"
        code = (int.from_bytes(byte_data[:3], "little") >> (pos % 8)) & ((1 << span) - 1)
        pos += span
        if code == 0x100:
            span, following, prev = 9, 0x102, None
            table = {i: bytes([i]) for i in range(256)}
            continue
        if code == 0x101:
            break
        if code in table:
            ent = table[code]
        elif code == following and prev is not None:
            ent = prev + prev[:1]
        else:
            raise ValueError(f"code {code:#x} invalide a {len(output)} (following {following:#x})")
        output += ent
        if prev is not None:
            table[following] = prev + ent[:1]
            following += 1
            if following >= (1 << span) and span < 12:
                span += 1
        prev = ent
    return size, bytes(output), pos

if __name__ == "__main__":
    d = open(sys.argv[1], "rb").read()
    t, s, p = lzw(d, int(sys.argv[2], 0))
    print(f"annonce {t}, got {len(s)}, over a l'octet {p // 8:#x}")
    if len(sys.argv) > 3:
        open(sys.argv[3], "wb").write(s)
