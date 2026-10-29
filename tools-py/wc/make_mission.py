#!/usr/bin/env python3
# Donnees de la preparation d'une mission (TrainSim, campagne) pour le 68030 (src/mission.i), tirees de la
# copie du joueur (jamais diffusees) : build/data/mission.bin.
#   +0 : 12 mots longs, decalages des parties : missions, cockpits, tailles des blocs, decor,
#     textes radio, briefings, debriefings, eloges, pilotes du bar, conversations du bar (3) ;
#   missions : nombre (mot), puis par mission : serie, numero (mots), 6 blocs (destination,
#     taille : mots ; octets, pairs) = ce que 0x3601a copie de MODULE.000 dans le DGROUP ;
#   cockpits : nombre, puis par cockpit : classe, destination (E464), taille (octets), mots :
#     table des vues (fichier classe + 0x11 : PCSHIP.V04, PCSHIP.V00 ; bloc 6) ; puis la capsule
#     d'ejection (classe 0x108 : COCKPIT.VGA, bloc 8) ; la table des series de la campagne (cle 0x200 :
#     CAMP.000 bloc 1, en DFCE, deja dans l'ordre du 68000) ;
#   tailles : nombre, puis (fichier, bloc : mots ; taille : mot long) des images de la liste
#     2D22 (budget de 0x3e96f) ;
#   decor : objets de decor des series (CAMP.000, bloc 0 : 13 x 4 x (image, lacet, tangage, roulis)) ;
#   textes radio : COMMUNIC.DAT tel quel (14 parleurs x 11 textes de 80 octets : 0x3107a) ;
#   briefings (missions de la campagne, briefing.py) : nombre, puis par mission : serie, numero,
#     nombre de repliques, taille des chaines (octets) ; repliques (14 octets : scene, parleur, c, 0,
#     duree en ticks de 60 Hz, decalages du texte, de la phonetique, de l'animation et de la condition
#     : mots) ; chaines (0 a la fin de chacune, taille paire) ;
#   debriefings du commandant : meme format (BRIEFING.000, partie 2 ; conditions : briefing.condition) ;
#   eloges des funerailles (BRIEFING.000 bloc 0, funerailles.listes) : meme format, "serie" 0 et
#   "numero" i : la liste dont l'en-tete du bloc donne les decalages en 8 i et 8 i + 4.
#   pilots of the bar (bar.py): CAMP.000 block 2 as it is (8 bytes a series, 2 a mission) ;
#   conversations of the bar (bar.talk): Shotglass, pilot 1, pilot 2 (BRIEFING.000 parts 4, 8, 6) :
#   the briefings' format.
# Les blocs sont dans l'ordre du 68000 (carte de l'etat, etat68.py), a leur place dans le DGROUP.
# Usage : make_mission.py [SORTIE]
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bar  # noqa: E402
import etat68  # noqa: E402
import etat_depart  # noqa: E402
import frontieres  # noqa: E402
import ia  # noqa: E402
import mission  # noqa: E402
import briefing  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
# missions (serie, numero) : le TrainSim (serie 0 : les 4 adversaires), la campagne (serie 1 : Enyo 1 et 2)
MISSIONS = [(0, b) for b in range(4)] + [(1, 0), (1, 1)]
COCKPITS = (4, 0)                        # classes : TrainSim (PCSHIP.V04), Hornet (PCSHIP.V00)
CAPSULE = 0x108                          # capsule d'ejection : COCKPIT.VGA (fichier 8), bloc 8 (0x3b960)
ELOGES = 7                               # listes des eloges des funerailles (BRIEFING.000 bloc 0)
TABLE_SERIES = 0x200                     # table des series de la campagne : CAMP.000 bloc 1 (en DFCE, 9A88)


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
    missions = struct.pack(">H", len(MISSIONS))
    for a, b in MISSIONS:                # (meme decoupe que 0x3601a)
        missions += struct.pack(">HH", a, b)
        for k, (off, n, dest) in enumerate((
                ((4 * a + b) * 0x18, 0x18, 0x955C), ((64 * a + 16 * b) * 0x4D, 0x4D0, 0x687C),
                ((a << 12) + (b << 10), 0x400, 0x9156), ((128 * a + 32 * b) * 0x2A, 0x540, 0x6E80),
                ((4 * a + b) * 0x28, 0x28, 0x959C), (a * 0x28, 0x28, 0x9574))):
            missions += bloc(dest, mission.bloc(nom, k)[off:off + n])
    cockpit = struct.pack(">H", len(COCKPITS) + 2)
    t = mission.bloc("CAMP.000", 1)      # table des series de la campagne (deja convertie)
    cockpit += struct.pack(">HHH", TABLE_SERIES, mission.TABLE_SERIES, len(t)) + converti(mission.TABLE_SERIES, t)
    for cls in COCKPITS + (CAPSULE,):    # (tables des vues : des mots)
        if cls == CAPSULE:
            vues = mission.bloc(mission.fichier(m, 8), 8)
        else:
            vues = mission.bloc(mission.fichier(m, cls + 0x11), 6)
        mots = struct.unpack(f"<{len(vues) // 2}H", vues)
        cockpit += struct.pack(">HHH", cls, 0xE464, len(vues)) + struct.pack(f">{len(mots)}H", *mots)
    t = mission.bloc("CAMP.000", 0)      # objets de decor des series (f_3eeda : 4 x 4 mots)
    decor = struct.pack(f">{len(t) // 2}h", *struct.unpack(f"<{len(t) // 2}h", t))
    tailles, n = b"", 0
    si = 0x2D22
    while m.w(si):
        f, b = m.w(si + 2), m.w(si + 4)
        tailles += struct.pack(">HHi", f, b, frontieres.taille_bloc(m, f, b))
        n += 1
        si += 6
    tailles = struct.pack(">H", n) + tailles
    radio = (mission.GAMEDAT / "COMMUNIC.DAT").read_bytes()
    camp = [x for x in MISSIONS if x[0] > 0]
    def repliques(partie):
        cles = camp if partie is not None else [(0, i) for i in range(ELOGES)]
        out = struct.pack(">H", len(cles))
        for a, b in cles:
            if partie is None:
                reps = briefing.repliques_bloc(mission.bloc(briefing.FICHIER, 0), 8 * b, 8 * b + 4)
            else:
                reps = briefing.repliques(a, b, partie)
            pool, recs = b"", b""
            for r in reps:
                o = []
                for t in r[4:8]:
                    o.append(len(pool))
                    pool += t + b"\0"
                recs += struct.pack(">BBBBH4H", r[0], r[1], r[2], 0, r[3], *o)
            pool += b"\0" * (len(pool) & 1)
            out += struct.pack(">HHHH", a, b, len(reps), len(pool)) + recs + pool
        return out
    parts = [missions, cockpit, tailles, decor, radio, repliques(briefing.BRIEFING),
             repliques(briefing.DEBRIEFING), repliques(None), mission.bloc("CAMP.000", 2)] + \
        [repliques(p) for p in bar.TALK_PARTS]
    tete = 4 * len(parts)
    offs, o = [], tete
    for x in parts:
        offs.append(o)
        o += len(x) + (len(x) & 1)
    data = struct.pack(f">{len(parts)}I", *offs) + b"".join(x + b"\0" * (len(x) & 1) for x in parts)
    sortie.write_bytes(data)
    print(f"{sortie.relative_to(RACINE)} : {len(data)} octets "
          f"({nom} : {len(MISSIONS)} missions, {len(COCKPITS)} cockpits, {n} tailles)")

if __name__ == "__main__":
    main()
