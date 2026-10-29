#!/usr/bin/env python3
# Conteneur des fichiers de Wing Commander (hypothese verifiee sur GAMEDAT, voir docs/analysis.md) :
#   +0 : taille du fichier (32 bits petit-boutiste)
#   +4 : table d'entrees de 32 bits : offset sur 24 bits + octet d'indicateurs ; la table s'arrete
#        a l'offset de la premiere entree ; indicateurs 01 = bloc LZW (lzw.py), 02 = brut, FF = entree vide (meme offset que la
#        suivante).
# Usage : conteneur.py FICHIER... (resume) ; -x DOSSIER : extrait les blocs (decompresses).
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from lzw import lzw

def lire(d):
    taille = int.from_bytes(d[:4], "little")
    if taille != len(d):
        return None
    ent, i = [], 4
    while True:
        v = int.from_bytes(d[i:i + 4], "little")
        off, ind = v & 0xFFFFFF, v >> 24
        if off < 4 or off > len(d):
            return None
        ent.append((off, ind))
        i += 4
        if i >= ent[0][0]:
            break
    return ent

def blocs(d):
    ent = lire(d)
    if ent is None:
        return None
    res = []
    fins = sorted({o for o, _ in ent} | {len(d)})
    for off, ind in ent:
        fin = fins[fins.index(off) + 1] if off < len(d) else off
        brut = d[off:fin]
        if ind == 0xFF:
            res.append((off, ind, 0, b"", True))
        elif ind == 0x01 and brut:
            t, s, _ = lzw(d, off)
            res.append((off, ind, len(brut), s, t == len(s)))
        else:
            res.append((off, ind, len(brut), brut, True))
    return res

if __name__ == "__main__":
    args = sys.argv[1:]
    dest = None
    if args and args[0] == "-x":
        dest = Path(args[1]); args = args[2:]
    for f in args:
        d = Path(f).read_bytes()
        try:
            b = blocs(d)
        except Exception as e:
            print(f"{Path(f).name:14s} ERREUR {e}"); continue
        if b is None:
            print(f"{Path(f).name:14s} pas un conteneur ({len(d)} octets, debut {d[:8].hex()})"); continue
        inds = sorted({x[1] for x in b})
        ok = all(x[4] for x in b)
        tot = sum(len(x[3]) for x in b)
        print(f"{Path(f).name:14s} {len(b):4d} blocs, indicateurs {[hex(i) for i in inds]}, "
              f"{len(d):7d} -> {tot:7d} octets{'' if ok else ' TAILLES FAUSSES'}")
        if dest:
            dd = dest / Path(f).name; dd.mkdir(parents=True, exist_ok=True)
            for n, (off, ind, lb, s, _) in enumerate(b):
                (dd / f"{n:03d}.bin").write_bytes(s)
