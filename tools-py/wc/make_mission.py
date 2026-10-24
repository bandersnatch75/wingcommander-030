#!/usr/bin/env python3
# Donnees de la preparation d'une mission du TrainSim pour le 68030 (src/mission.i), tirees de la
# copie du joueur (jamais diffusees) : build/data/mission.bin.
#   +0 : 3 mots longs, decalages des parties : missions, cockpit, tailles des blocs ;
#   missions : nombre (mot), puis par mission 6 blocs (destination, taille : mots ; octets, pairs)
#     = ce que 0x3601a copie de MODULE.000 dans le DGROUP (serie 0 : TrainSim) ;
#   cockpit : destination (E464), taille, octets : table des vues (PCSHIP.V04, bloc 6) ;
#   tailles : nombre, puis (fichier, bloc : mots ; taille : mot long) des images de la liste
#     2D22 (budget de 0x3e96f).
# Les blocs sont dans l'ordre du 68000 (carte de l'etat, etat68.py), a leur place dans le DGROUP.
# Usage : make_mission.py [SORTIE]
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import etat68  # noqa: E402
import etat_depart  # noqa: E402
import frontieres  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]


def converti(dest, octets):
    """Octets places en dest dans un DGROUP, dans l'ordre du 68000."""
    d = bytearray(0x10000)
    d[dest:dest + len(octets)] = octets
    return etat68.convertir(bytes(d))[dest:dest + len(octets)]


def bloc(dest, octets):
    o = converti(dest, octets)
    return struct.pack(">HH", dest, len(o)) + o + (b"\0" if len(o) & 1 else b"")


def main():
    sortie = Path(sys.argv[1]) if len(sys.argv) > 1 else RACINE / "build/data/mission.bin"
    exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
    m = ia.Mem(etat_depart.etat_falcon(exe, 0), None)
    nom = mission.fichier(m, m.w(0x1E6E + 2 * m.w(0x9D90)))
    missions = struct.pack(">H", 4)
    for b in range(4):                   # (serie a = 0 : les 4 adversaires)
        for k, (off, n, dest) in enumerate((
                (b * 0x18, 0x18, 0x955C), (16 * b * 0x4D, 0x4D0, 0x687C),
                (b << 10, 0x400, 0x9156), (32 * b * 0x2A, 0x540, 0x6E80),
                (b * 0x28, 0x28, 0x959C), (0, 0x28, 0x9574))):
            missions += bloc(dest, mission.bloc(nom, k)[off:off + n])
    vues = mission.bloc(mission.fichier(m, 0x15), 6)
    cockpit = bloc(0xE464, vues)
    tailles, n = b"", 0
    si = 0x2D22
    while m.w(si):
        f, b = m.w(si + 2), m.w(si + 4)
        tailles += struct.pack(">HHi", f, b, frontieres.taille_bloc(m, f, b))
        n += 1
        si += 6
    tailles = struct.pack(">H", n) + tailles
    tete = 12
    data = struct.pack(">3I", tete, tete + len(missions), tete + len(missions) + len(cockpit))
    sortie.write_bytes(data + missions + cockpit + tailles)
    print(f"{sortie.relative_to(RACINE)} : {len(data + missions + cockpit + tailles)} octets "
          f"({nom}, table des vues {len(vues)} octets, {n} tailles)")


if __name__ == "__main__":
    main()
