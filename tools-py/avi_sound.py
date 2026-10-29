#!/usr/bin/env python3
"""Extrait la piste sound (PCM) d'une video AVI enregistree par Hatari et l'written en WAV ; affiche
la duration et le niveau (crete, RMS) pour check qu'il y a du sound.

Usage : avi_sound.py entree.avi output.wav
"""
import struct
import sys
import wave

import numpy as np


def valid(cid):
    return len(cid) == 4 and all(48 <= c < 123 or c == 32 for c in cid)


def read(avi):
    d = open(avi, "rb").read()
    fmt, sound = None, bytearray()

    def walk(deb, over):
        nonlocal fmt
        i = deb
        while i + 8 <= over:
            cid, size = d[i:i + 4], struct.unpack("<I", d[i + 4:i + 8])[0]
            if cid in (b"RIFF", b"LIST"):
                if size == 0 or i + 8 + size > over:  # AVI non finalise (Hatari arrete net)
                    size = over - i - 8
                walk(i + 12, i + 8 + size)
            elif cid == b"strf" and size in (16, 18, 20):
                tag, can, rate = struct.unpack("<HHI", d[i + 8:i + 16])
                bits = struct.unpack("<H", d[i + 22:i + 24])[0]
                if tag == 1:  # PCM
                    fmt = (can, rate, bits)
            elif cid[2:] == b"wb" and i + 8 + size <= over:
                sound.extend(d[i + 8:i + 8 + size])
            i += 8 + size
            if size & 1 and not valid(d[i:i + 4]):  # (Hatari n'aligne step les blocks impairs)
                i += 1

    walk(0, len(d))
    return fmt, bytes(sound)


def main():
    fmt, sound = read(sys.argv[1])
    if not fmt:
        sys.exit("step de piste sound PCM")
    can, rate, bits = fmt
    with wave.open(sys.argv[2], "wb") as w:
        w.setnchannels(can)
        w.setsampwidth(bits // 8)
        w.setframerate(rate)
        w.writeframes(sound)
    e = np.frombuffer(sound, "<i2").astype(float) / 32768
    print(f"{sys.argv[2]} : {len(e) / can / rate:.2f} s, {rate} Hz, {can} voies, "
          f"crete {np.abs(e).max():.3f}, RMS {np.sqrt((e ** 2).mean()):.3f}")


if __name__ == "__main__":
    main()
