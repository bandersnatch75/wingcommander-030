#!/usr/bin/env python3
# Images, polices et tables de l'display du flight pour le 68030, tirees de la copy du player (jamais
# diffusees) : build/data/images.bin.
#   +0 : number d'entrees (word), puis par entree : fname, block, kind (words), 0 (word), decalage
#        depuis le begin du fname (word long), size (word long) ;
#   kind 0 : block d'images au format prepare d'scale.i (word long : number d'images, puis leurs
#        decalages depuis le begin du block (words longs), puis les images : words etendues droite,
#        gauche, haut, bas, segments (n, x, y, n pixels arrondis a pair), n = 0 : over) ;
#   kind 1 : block tel quel (polices : raw du PC) ;
#   fname 0xFFFF : block 0 = table de recoloriage des caracteres de TM.DRV (256 raw, cs:0x4819),
#        block 1 = palette de departure (GAME.PAL, 768 raw de 6 bits), block 2 = navmap de l'state 68000
#        (state68.navmap : address, number, size en words ; over 0), block 3 = |cos| puis |sin| de
#        SUPERTM.DRV (2 x 360 raw, 255 = 1).
# Blocs : ceux dont l'display du TrainSim et de la mission 1 de la campagne se sert (releves sur le world du Falcon, world.py) ;
# une handle absente est une branche non modelisee pour le 68030.
# Usage : make_images.py [LEAVE]
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import container  # noqa: E402
import scale  # noqa: E402
import start_state  # noqa: E402
import mission  # noqa: E402
from images import collection, word  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

# files (numeros de la table des files) : blocks (None : every)
BLOCKS = {
    0: None,             # FONTS.FNT
    3: None,             # OBJECTS.VGA (scenery, eclats)
    8: None,             # COCKPIT.VGA
    9: [1, 4, 0x11],     # TITLE.VGA : lettres de "Get Ready", buttons du menu (title_menu.py), fire
                         #  d'artifice de "Victory" (trainsim.py)
    12: None,            # PLANETS.VGA
    14: [0],             # ARROW.VGA : cursor
    21: None,            # PCSHIP.V04 : cockpit du TrainSim
    31: [0, 1, 2], 32: [0, 1, 2], 33: [0, 1, 2], 34: [0, 1, 2],   # SHIPTYPE.V09 a V12
    51: None,            # SHIPTYPE.V29
    # campagne (mission 1 : releves sur le world du Falcon, world.py c)
    1: [1, 3, 4, 5, 6, 7, 8, 9],   # SCRAMBLE.VGA : hangar, support, lutins, mecanicien, mouth, tube,
                                   #  deck, degats (landing, debriefing, lancement)
    17: None,            # PCSHIP.V00 : cockpit du Hornet
    22: [0, 1, 2], 23: [0, 1, 2], 24: [0, 1, 2], 25: [0, 1, 2],   # SHIPTYPE.V00 a V03
    30: None,            # SHIP.V08 : Tiger's Claw
    # briefing (scenes : briefing.py)
    4: [0, 1, 2, 3, 4, 5, 6, 9],   # BRIEFING.VGA : bgs, scrn wall, commandant, gestes, public
                         #  (body, tetes), salle du debriefing, funeral (funeral.py)
    6: None,             # TALKING.VGA : visages (commandant, pilots, player, Shotglass ; block 0xB :
                         #  accessoires)
    5: list(range(0, 13)),         # RECROOM.VGA : bar (scenery ; bgs des gros plans 1 ; tableau 2 ; pilots
                                      #  0-7 : blocks 3-10 ; Shotglass 0xB), chambree 0xC
    # mort du player (0x3b300 : mission.F_3b300), ejection (0x3b960 : mission.F_3b960)
    2: [0, 1, 2],        # PILOTANM.VGA : explosion du cockpit, pilote qui s'ejecte, capsule
}


def words(*v):
    return struct.pack(f">{len(v)}h", *v)


def image_preparee(block, o):
    """Format prepare (scale.i) : segments inside l'order des lines, without RLE."""
    segs = scale.lines(block, o)
    ext = [word(block, o + 2 * j, True) for j in range(4)]
    out = words(*ext)
    dr, ga, ha, ba = ext
    # lines croissantes : tm_image s'arrete au first segment sub la cut
    for y, x, px in sorted(segs, key=lambda s: s[0]):
        if not (px and -ga <= x and x + len(px) - 1 <= dr and -ha <= y <= ba):
            # tm_image (pilots.i) ne cut step une image dont les etendues sont inside la cut
            sys.exit(f"image {o:#x} : segment ({x}, {y}, {len(px)}) outside des etendues {ext}")
        out += words(len(px), x, y) + px + (b"\0" if len(px) & 1 else b"")
    return out + words(0)


def prepare(b):
    """Bloc d'images prepare, ou None si ce n'est step un block d'images."""
    offs = collection(b)
    if not offs:
        return None
    try:
        ims = [image_preparee(b, o) for o in offs]
    except Exception:
        return None
    head = 4 + 4 * len(ims)
    out, pos = struct.pack(">I", len(ims)), head
    for im in ims:
        out += struct.pack(">I", pos)
        pos += len(im)
    return out + b"".join(ims)


def main():
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/data/images.bin"
    names = {n: r[:13].split(b"\0")[0].decode() for n, r in start_state.table_files().items()}
    entrees = []
    for f, lst in BLOCKS.items():
        every = container.blocks((mission.GAMEDAT / names[f].upper()).read_bytes())
        for k in (range(len(every)) if lst is None else lst):
            b = mission.block(names[f], k)
            if not b:
                continue
            p = prepare(b) if f != 0 else None
            entrees.append((f, k, 0 if p else 1, p or b))
    tm = container.blocks((mission.GAMEDAT / "TM.DRV").read_bytes())[0][3]
    d = (mission.GAMEDAT / "GAME.PAL").read_bytes()
    k = d.index(b"CMAP") + 8
    entrees.append((0xFFFF, 0, 1, tm[0x4819:0x4819 + 256]))
    entrees.append((0xFFFF, 1, 1, bytes(v >> 2 for v in d[k:k + 768])))
    import state68
    entrees.append((0xFFFF, 2, 1, b"".join(struct.pack(">3H", a, n, t) for a, n, t in state68.navmap())
                    + struct.pack(">H", 0)))
    cos, sin = scale.tables_trigo()
    entrees.append((0xFFFF, 3, 1, bytes(cos) + bytes(sin)))
    head = 2 + 16 * len(entrees)
    out, data = struct.pack(">H", len(entrees)), b""
    for f, b, g, content in entrees:
        out += struct.pack(">HHHHII", f, b, g, 0, head + len(data), len(content))
        data += content + bytes(-len(content) % 4)
    output.write_bytes(out + data)
    print(f"{output.relative_to(ROOT)} : {len(entrees)} blocks, {len(out + data)} raw")


if __name__ == "__main__":
    main()
