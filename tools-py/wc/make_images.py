#!/usr/bin/env python3
# Images, polices et tables de l'affichage du vol pour le 68030, tirees de la copie du joueur (jamais
# diffusees) : build/data/images.bin.
#   +0 : nombre d'entrees (mot), puis par entree : fichier, bloc, genre (mots), 0 (mot), decalage
#        depuis le debut du fichier (mot long), taille (mot long) ;
#   genre 0 : bloc d'images au format prepare d'echelle.i (mot long : nombre d'images, puis leurs
#        decalages depuis le debut du bloc (mots longs), puis les images : mots etendues droite,
#        gauche, haut, bas, segments (n, x, y, n pixels arrondis a pair), n = 0 : fin) ;
#   genre 1 : bloc tel quel (polices : octets du PC) ;
#   fichier 0xFFFF : bloc 0 = table de recoloriage des caracteres de TM.DRV (256 octets, cs:0x4819),
#        bloc 1 = palette de depart (GAME.PAL, 768 octets de 6 bits), bloc 2 = carte de l'etat 68000
#        (etat68.carte : adresse, nombre, taille en mots ; fin 0), bloc 3 = |cos| puis |sin| de
#        SUPERTM.DRV (2 x 360 octets, 255 = 1).
# Blocs : ceux dont l'affichage du TrainSim et de la mission 1 de la campagne se sert (releves sur le monde du Falcon, monde.py) ;
# une poignee absente est une branche non modelisee pour le 68030.
# Usage : make_images.py [SORTIE]
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import conteneur  # noqa: E402
import echelle  # noqa: E402
import etat_depart  # noqa: E402
import mission  # noqa: E402
from images import collection, mot  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]

# fichiers (numeros de la table des fichiers) : blocs (None : tous)
BLOCS = {
    0: None,             # FONTS.FNT
    3: None,             # OBJECTS.VGA (decor, eclats)
    8: None,             # COCKPIT.VGA
    9: [1, 4, 0x11],     # TITLE.VGA : lettres de "Get Ready", boutons du menu (title_menu.py), feu
                         #  d'artifice de "Victory" (trainsim.py)
    12: None,            # PLANETS.VGA
    14: [0],             # ARROW.VGA : curseur
    21: None,            # PCSHIP.V04 : cockpit du TrainSim
    31: [0, 1, 2], 32: [0, 1, 2], 33: [0, 1, 2], 34: [0, 1, 2],   # SHIPTYPE.V09 a V12
    51: None,            # SHIPTYPE.V29
    # campagne (mission 1 : releves sur le monde du Falcon, monde.py c)
    1: [1, 3, 4, 5, 6, 7, 8, 9],   # SCRAMBLE.VGA : hangar, support, lutins, mecanicien, bouche, tube,
                                   #  pont, degats (appontage, debriefing, lancement)
    17: None,            # PCSHIP.V00 : cockpit du Hornet
    22: [0, 1, 2], 23: [0, 1, 2], 24: [0, 1, 2], 25: [0, 1, 2],   # SHIPTYPE.V00 a V03
    30: None,            # SHIP.V08 : Tiger's Claw
    # briefing (scenes : briefing.py)
    4: [0, 1, 2, 3, 4, 5, 6, 9],   # BRIEFING.VGA : fonds, ecran mural, commandant, gestes, public
                         #  (corps, tetes), salle du debriefing, funerailles (funerailles.py)
    6: None,             # TALKING.VGA : visages (commandant, pilotes, joueur, Shotglass ; bloc 0xB :
                         #  accessoires)
    5: list(range(0, 13)),         # RECROOM.VGA : bar (decor ; fonds des gros plans 1 ; tableau 2 ; pilotes
                                      #  0-7 : blocs 3-10 ; Shotglass 0xB), chambree 0xC
    # mort du joueur (0x3b300 : mission.F_3b300), ejection (0x3b960 : mission.F_3b960)
    2: [0, 1, 2],        # PILOTANM.VGA : explosion du cockpit, pilote qui s'ejecte, capsule
}


def mots(*v):
    return struct.pack(f">{len(v)}h", *v)


def image_preparee(bloc, o):
    """Format prepare (echelle.i) : segments dans l'ordre des lignes, sans RLE."""
    segs = echelle.lignes(bloc, o)
    ext = [mot(bloc, o + 2 * j, True) for j in range(4)]
    out = mots(*ext)
    dr, ga, ha, ba = ext
    # lignes croissantes : tm_image s'arrete au premier segment sous la decoupe
    for y, x, px in sorted(segs, key=lambda s: s[0]):
        if not (px and -ga <= x and x + len(px) - 1 <= dr and -ha <= y <= ba):
            # tm_image (pilotes.i) ne decoupe pas une image dont les etendues sont dans la decoupe
            sys.exit(f"image {o:#x} : segment ({x}, {y}, {len(px)}) hors des etendues {ext}")
        out += mots(len(px), x, y) + px + (b"\0" if len(px) & 1 else b"")
    return out + mots(0)


def prepare(b):
    """Bloc d'images prepare, ou None si ce n'est pas un bloc d'images."""
    offs = collection(b)
    if not offs:
        return None
    try:
        ims = [image_preparee(b, o) for o in offs]
    except Exception:
        return None
    tete = 4 + 4 * len(ims)
    out, pos = struct.pack(">I", len(ims)), tete
    for im in ims:
        out += struct.pack(">I", pos)
        pos += len(im)
    return out + b"".join(ims)


def main():
    sortie = Path(sys.argv[1]) if len(sys.argv) > 1 else RACINE / "build/data/images.bin"
    noms = {n: r[:13].split(b"\0")[0].decode() for n, r in etat_depart.table_fichiers().items()}
    entrees = []
    for f, liste in BLOCS.items():
        tous = conteneur.blocs((mission.GAMEDAT / noms[f].upper()).read_bytes())
        for k in (range(len(tous)) if liste is None else liste):
            b = mission.bloc(noms[f], k)
            if not b:
                continue
            p = prepare(b) if f != 0 else None
            entrees.append((f, k, 0 if p else 1, p or b))
    tm = conteneur.blocs((mission.GAMEDAT / "TM.DRV").read_bytes())[0][3]
    d = (mission.GAMEDAT / "GAME.PAL").read_bytes()
    k = d.index(b"CMAP") + 8
    entrees.append((0xFFFF, 0, 1, tm[0x4819:0x4819 + 256]))
    entrees.append((0xFFFF, 1, 1, bytes(v >> 2 for v in d[k:k + 768])))
    import etat68
    entrees.append((0xFFFF, 2, 1, b"".join(struct.pack(">3H", a, n, t) for a, n, t in etat68.carte())
                    + struct.pack(">H", 0)))
    cos, sin = echelle.tables_trigo()
    entrees.append((0xFFFF, 3, 1, bytes(cos) + bytes(sin)))
    tete = 2 + 16 * len(entrees)
    out, data = struct.pack(">H", len(entrees)), b""
    for f, b, g, contenu in entrees:
        out += struct.pack(">HHHHII", f, b, g, 0, tete + len(data), len(contenu))
        data += contenu + bytes(-len(contenu) % 4)
    sortie.write_bytes(out + data)
    print(f"{sortie.relative_to(RACINE)} : {len(entrees)} blocs, {len(out + data)} octets")


if __name__ == "__main__":
    main()
