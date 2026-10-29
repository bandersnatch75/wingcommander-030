#!/usr/bin/env python3
# Verifie les fonctions de l'IA modelisees (ia.py) contre l'original, sur des pas reels du combat
# du TrainSim (banc.py) : a l'entree de chaque fonction, DGROUP et les arguments ; au retour,
# DGROUP et la valeur rendue ; le modele rejoue l'appel sur la copie : DGROUP entier (hors pile)
# et valeur rendue identiques attendus.
# Usage : verif_ia.py [-t] [-c] [-k] [-m MANOEUVRE] [salthi|dralthi|krant|gratha] [PAS [GRAINE]] [FONCTION...]
# (offsets en hexa ; defaut : toutes). -m : a chaque entree dans 0x477e8, manoeuvre forcee (etape
# 0) si le vaisseau en a une autre : pour verifier celles que le TrainSim ne choisit pas ; -t : le
# joueur vise l'adversaire (souris sur sa position a l'ecran) et tire (bouton tenu) ; -c : tous les
# 60 pas, l'adversaire est place contre le joueur (choc de vaisseaux) ; -a N : touche A (pilote
# automatique) au pas N ; -e N : Ctrl E (ejection) au pas N ; -l N : au pas N, joueur place devant
# le porte-avions (rayon + 400), face a lui, B8 / C9C = 1 (appontage) ; -g : fonctions des overlays
# reconnues a chaque instruction (lent ; overlays deplaces apres leur lecture) ; -q : ni touches ni souris au hasard (le parcours du script) ; -p : crochets poses avant
# le clic sur l'adversaire (preparation de la mission, 0x305c7, puis PAS pas) ; -s SCRIPT : autre
# parcours jusqu'au vol (scripts/campagne.txt : premiere mission de la campagne).
import random
import struct
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import banc
import asteroides as AST
import ia
import mission
import trainsim
import radio
import test_vol
from overlays import overlays
from unicorn import UC_HOOK_CODE

EXE = test_vol.EXE
OVS = overlays(EXE)

# offset -> (modele, nombre d'arguments, valeur rendue : 0 aucune, 16 ax, 32 dx:ax)
FONCTIONS = {
    0x27DE1: (ia.F_27de1, 2, 16), 0x27E1D: (ia.F_27e1d, 2, 16), 0x27E41: (ia.F_27e41, 2, 0),
    0x27EAD: (ia.F_27ead, 2, 0), 0x44DF8: (ia.F_44df8, 2, 16), 0x44E25: (ia.F_44e25, 2, 0),
    0x44E3F: (ia.F_44e3f, 1, 0), 0x4588F: (ia.F_4588f, 2, 0), 0x2D1C9: (ia.F_2d1c9, 1, 0),
    0x44E62: (ia.F_44e62, 2, 0), 0x44F12: (ia.F_44f12, 2, 16), 0x450F5: (ia.F_450f5, 2, 16),
    0x45162: (ia.F_45162, 1, 16), 0x45353: (ia.F_45353, 1, 16), 0x2D09B: (ia.F_2d09b, 2, 0),
    0x2D124: (ia.F_2d124, 2, 0), 0x2D1ED: (ia.F_2d1ed, 1, 16),
    0x4596C: (ia.F_4596c, 1, 0), 0x458E1: (ia.F_458e1, 1, 0), 0x44EB2: (ia.F_44eb2, 1, 0),
    0x44EE4: (ia.F_44ee4, 1, 16), 0x45440: (ia.F_45440, 1, 16), 0x43ED8: (ia.F_43ed8, 2, 0),
    0x43BC7: (ia.F_43bc7, 4, 0), 0x43AF5: (ia.F_43af5, 3, 0), 0x2F80D: (ia.F_2f80d, 2, 0),
    0x43CB3: (ia.F_43cb3, 1, 0), 0x43DB7: (ia.F_43db7, 1, 16), 0x43E01: (ia.F_43e01, 1, 16), 0x427BB: (ia.F_427bb, 1, 0), 0x4264A: (ia.F_4264a, 1, 0), 0x4260F: (ia.F_4260f, 3, 16),
    0x425F3: (ia.F_425f3, 1, 16), 0x45821: (ia.F_45821, 2, 0), 0x4567E: (ia.F_4567e, 1, 0), 0x455EF: (ia.F_455ef, 1, 0), 0x421CD: (ia.F_421cd, 1, 0),
    0x4646E: (ia.F_4646e, 1, 16), 0x46435: (ia.F_46435, 5, 16), 0x45841: (ia.F_45841, 2, 0),
    0x457FA: (ia.F_457fa, 2, 0), 0x457A6: (ia.F_457a6, 2, 0), 0x45589: (ia.F_45589, 1, 16),
    0x451DD: (ia.F_451dd, 1, 16), 0x45F97: (ia.F_45f97, 1, 16), 0x2F637: (ia.F_2f637, 2, 16),
    0x45AFA: (ia.F_45afa, 2, 16), 0x45CB9: (ia.F_45cb9, 2, 16), 0x45A56: (ia.F_45a56, 2, 16),
    0x4546B: (ia.F_4546b, 2, 16), 0x45500: (ia.F_45500, 1, 16), 0x46388: (ia.F_46388, 1, 16),
    0x43E60: (ia.F_43e60, 1, 0), 0x42069: (ia.F_42069, 1, 16), 0x420B3: (ia.F_420b3, 1, 16),
    0x44541: (ia.F_44541, 1, 16), 0x44565: (ia.F_44565, 1, 16), 0x44740: (ia.F_44740, 2, 16),
    0x447F2: (ia.F_447f2, 2, 16), 0x44596: (ia.F_44596, 2, 16), 0x44859: (ia.F_44859, 2, 0),
    0x448ED: (ia.F_448ed, 2, 0), 0x444C9: (ia.F_444c9, 1, 0), 0x449D4: (ia.F_449d4, 1, 0),
    # visee
    0x8CD1: (ia.F_8cd1, 2, 32), 0x8BA1: (ia.F_8ba1, 1, 16), 0x8BCB: (ia.F_8bcb, 1, 16),
    0x27262: (ia.F_27262, 2, 0), 0x28026: (ia.F_28026, 6, 16), 0x28149: (ia.F_28149, 3, 0),
    0x28177: (ia.F_28177, 2, 0), 0x281AC: (ia.F_281ac, 2, 0), 0x28205: (ia.F_28205, 2, 0),
    0x28268: (ia.F_28268, 2, 0),
    # manoeuvres
    0x465F0: (ia.F_465f0, 1, 0), 0x465FB: (ia.F_465fb, 1, 0), 0x45865: (ia.F_45865, 2, 0),
    0x46709: (ia.F_46709, 1, 0), 0x4593E: (ia.F_4593e, 1, 0), 0x45A3B: (ia.F_45a3b, 1, 16),
    0x44B9C: (ia.F_44b9c, 2, 0), 0x476B7: (ia.F_476b7, 2, 0), 0x4754C: (ia.F_4754c, 3, 0),
    0x47602: (ia.F_47602, 2, 0), 0x47304: (ia.F_47304, 2, 0), 0x46F4D: (ia.F_46f4d, 2, 0),
    0x470DC: (ia.F_470dc, 2, 0), 0x4712D: (ia.F_4712d, 2, 0), 0x46CA9: (ia.F_46ca9, 2, 0),
    0x46FAB: (ia.F_46fab, 2, 0), 0x4779E: (ia.F_4779e, 2, 0), 0x46902: (ia.F_46902, 2, 0),
    0x46D0A: (ia.F_46d0a, 2, 0), 0x47372: (ia.F_47372, 2, 0), 0x47397: (ia.F_47397, 2, 0),
    0x474D6: (ia.F_474d6, 2, 0), 0x46E03: (ia.F_46e03, 2, 0), 0x473F4: (ia.F_473f4, 2, 0),
    0x47280: (ia.F_47280, 2, 0), 0x46FE6: (ia.F_46fe6, 2, 0), 0x4680A: (ia.F_4680a, 2, 0),
    0x468C3: (ia.F_468c3, 2, 0), 0x47238: (ia.F_47238, 2, 0), 0x46D45: (ia.F_46d45, 2, 0),
    0x46988: (ia.F_46988, 2, 0), 0x46A25: (ia.F_46a25, 2, 0), 0x46BFE: (ia.F_46bfe, 2, 0),
    0x4666F: (ia.F_4666f, 2, 0), 0x46DB4: (ia.F_46db4, 2, 0), 0x46E55: (ia.F_46e55, 2, 0),
    0x477C6: (ia.F_477c6, 2, 0), 0x46884: (ia.F_46884, 2, 0), 0x47021: (ia.F_47021, 2, 0),
    0x471A4: (ia.F_471a4, 2, 0), 0x47420: (ia.F_47420, 2, 0), 0x474AC: (ia.F_474ac, 2, 0),
    0x47617: (ia.F_47617, 2, 0), 0x46722: (ia.F_46722, 2, 0), 0x4762D: (ia.F_4762d, 2, 0),
    0x4661E: (ia.F_4661e, 2, 0), 0x46834: (ia.F_46834, 2, 0),
    0x2F67E: (ia.F_2f67e, 1, 16), 0x24FAD: (ia.F_24fad, 1, 16),
    # preparation de la mission (mission.py, -p)
    0x305C7: (mission.F_305c7, 2, 0), 0x3601A: (mission.F_3601a, 2, 0),
    0x3F51E: (mission.F_3f51e, 1, 0), 0x30627: (mission.F_30627, 0, 0),
    0x31C3E: (mission.F_31c3e, 0, 0), 0x46068: (mission.F_46068, 1, 16),
    0x3F6F7: (mission.F_3f6f7, 0, 0), 0x30E9F: (mission.F_30e9f, 1, 0),
    0x487BE: (AST.F_487be, 0, 0), 0x49196: (AST.F_49196, 0, 0), 0x490B7: (AST.F_490b7, 0, 0),
    0x48ED8: (AST.F_48ed8, 0, 16), 0x49123: (AST.F_49123, 1, 0),
    0x4879A: (lambda m, a: AST.F_4879a(m, ((a & 0xFF) ^ 0x80) - 0x80), 1, 0),
    0x48FCB: (AST.F_48fcb, 2, 0), 0x48F22: (AST.F_48f22, 1, 0), 0x48F3E: (AST.F_48f3e, 1, 0),
    0x48818: (AST.F_48818, 2, 0), 0x48EA0: (AST.F_48ea0, 1, 16), 0x48C7B: (AST.F_48c7b, 2, 16),
    0x48E80: (AST.F_48e80, 0, 16), 0x3E769: (ia.F_3e769, 1, 0), 0x210BE: (ia.F_210be, 0, 0), 0x3B300: (mission.F_3b300, 0, 0),
    0x30CEA: (mission.F_30cea, 0, 0), 0x30D29: (mission.F_30d29, 0, 0), 0x3F459: (mission.F_3f459, 0, 0), 0x31763: (ia.F_31763, 1, 0), 0x2B816: (AST.F_2b816, 2, 0),
    0x4868F: (lambda m, j, x, y, z: AST.F_4868f(m, j, [x, y, z]), 4, 0), 0x22B25: (mission.F_22b25, 1, 16),
    0x460DC: (mission.F_460dc, 2, 16), 0x304A9: (mission.F_304a9, 0, 0),
    0x2A1BD: (mission.F_2a1bd, 2, 0), 0x2A893: (mission.F_2a893, 0, 0),
    0x3B4EE: (mission.F_3b4ee, 0, 0), 0x6D7D: (mission.F_6d7d, 0, 16),
    # TrainSim stages: Victory, fireworks, Game Over (trainsim.py)
    0x3B5C1: (trainsim.victory, 0, 0), 0x3B755: (trainsim.game_over, 0, 0),
    0x3ADE0: (trainsim.F_3ade0, 0, 0), 0x3AE00: (trainsim.F_3ae00, 2, 16),
    # high scores, new campaign reset
    0x37869: (trainsim.F_37869, 0, 0), 0x40BA8: (trainsim.F_40ba8, 0, 0), 0x367A0: (trainsim.F_367a0, 0, 0),
    0x40B42: (trainsim.F_40b42, 1, 16), 0x40B68: (trainsim.F_40b68, 2, 16), 0x40A97: (trainsim.F_40a97, 0, 0),
    0x40A69: (trainsim.F_40a69, 3, 0),
    # radio (VID-COM: radio.py)
    0x25ED8: (radio.F_25ed8, 1, 0), 0x267F7: (radio.F_267f7, 3, 0), 0x25DC4: (radio.F_25dc4, 0, 0),
    0x25DFC: (radio.F_25dfc, 0, 0), 0x42245: (ia.F_42245, 0, 0), 0x457D0: (ia.F_457d0, 2, 0),
    0x4549B: (ia.F_4549b, 1, 16),
    0x2A1A4: (mission.F_2a1a4, 2, 0),
    # ejection (Ctrl E) : cinematique, camera scriptee, pilote perdu
    0x3B960: (mission.F_3b960, 0, 0), 0x249EA: (mission.F_249ea, 0, 0),
    0x4A6E5: (ia.F_4a6e5, 1, 0), 0x4A68D: (ia.F_4a68d, 0, 0), 0x3BE82: (mission.F_3be82, 0, 0),
    # appontage : cinematique, lutins des scenes
    0x3C22E: (mission.F_3c22e, 1, 0), 0x39424: (lambda m, x, y, dx, dy, img, e, a, d, i: mission.F_39424(m, i, x, y, dx, dy, img, e, a, d), 9, 0), 0x392A5: (mission.F_392a5, 1, 0),
    0x30D62: (mission.F_30d62, 0, 0),
    # debriefing : scene du hangar, etat du chasseur, contexte des sous-titres, polices
    0x39C55: (mission.F_39c55, 1, 0), 0x394D3: (mission.F_394d3, 0, 0), 0x6F38: (mission.F_6f38, 0, 16),
    0x54AA: (mission.F_54aa, 0, 0), 0x74E5: (mission.F_74e5, 4, 0),
    # fin de la mission : liberation, fiches, bilan
    0x3F63C: (mission.F_3f63c, 0, 0), 0x3EF82: (mission.F_3ef82, 0, 0), 0x3F66B: (mission.F_3f66b, 0, 0),
    0x40143: (mission.F_40143, 0, 0), 0x40120: (mission.F_40120, 3, 0), 0x40301: (mission.F_40301, 0, 0),
    0x4026E: (mission.F_4026e, 0, 16), 0x402AF: (mission.F_402af, 0, 16),
    0x2A9A6: (ia.F_2a9a6, 0, 0), 0x2F87D: (ia.F_2f87d, 1, 0), 0x44DE3: (ia.F_44de3, 1, 16),
    0x26BDA: (ia.F_26bda, 1, 32), 0x4522E: (ia.F_4522e, 2, 0), 0x27F90: (ia.F_27f90, 2, 16),
    0x44018: (ia.F_44018, 3, 0), 0x440ED: (ia.F_440ed, 3, 0), 0x459AE: (ia.F_459ae, 3, 0),
    0x45299: (ia.F_45299, 1, 16), 0x4573C: (ia.F_4573c, 2, 0), 0x453A9: (ia.F_453a9, 1, 16),
    0x477E8: (ia.F_477e8, 1, 0),
    # tir
    0x2E92D: (ia.F_2e92d, 2, 16), 0x2E960: (ia.F_2e960, 3, 16), 0x27613: (ia.F_27613, 3, 0),
    0x27C33: (ia.F_27c33, 1, 0), 0x27AE2: (ia.F_27ae2, 1, 0), 0x27BC4: (ia.F_27bc4, 2, 0),
    0x284C7: (ia.F_284c7, 3, 0), 0x28668: (ia.F_28668, 3, 0), 0x26AD0: (ia.F_26ad0, 1, 16),
    0x2CACC: (ia.F_2cacc, 3, 0), 0x2C8B0: (ia.F_2c8b0, 3, 16), 0x2C945: (ia.F_2c945, 2, 16),
    0x2C918: (ia.F_2c918, 2, 16), 0x2C9C0: (ia.F_2c9c0, 2, 0), 0x84B2: (ia.F_84b2, 3, 0),
    0x2F228: (ia.F_2f228, 2, 16), 0x2F782: (ia.F_2f782, 4, 16), 0x2B534: (ia.F_2b534, 1, 0),
    0x286E6: (ia.F_286e6, 1, 0),
    0x2EA1D: (ia.F_2ea1d, 2, 0), 0x45C3F: (ia.F_45c3f, 2, 0),
    # racines
    0x42C7C: (ia.F_42c7c, 1, 0), 0x41F68: (ia.F_41f68, 1, 0), 0x421AC: (ia.F_421ac, 2, 0),
    0x42DF7: (ia.F_42df7, 1, 0), 0x4310F: (ia.F_4310f, 1, 0),
    # collisions et degats
    0x8EE0: (ia.F_8ee0, 2, 16), 0x28434: (ia.F_28434, 1, 16),
    # duree de vie, explosions
    0x2ACF9: (ia.F_2acf9, 0, 0), 0x286B8: (ia.F_286b8, 0, 16),
    0x2E647: (ia.F_2e647, 1, 16), 0x2E67F: (ia.F_2e67f, 2, 0), 0x2E449: (ia.F_2e449, 1, 16),
    0x2E7C5: (ia.F_2e7c5, 2, 16), 0x2E03B: (ia.F_2e03b, 1, 0),
    # tir qui touche
    0x2B89D: (ia.F_2b89d, 1, 0), 0x28802: (ia.F_28802, 3, 0), 0x2CFD7: (ia.F_2cfd7, 1, 0),
    0x46036: (ia.F_46036, 2, 16), 0x45FCD: (ia.F_45fcd, 1, 16), 0x2D349: (ia.F_2d349, 4, 0),
    0x5537: (ia.F_5537, 0, 0),
    # degats aux systemes, cockpit
    0x2D78B: (ia.F_2d78b, 4, 0), 0x2DB23: (ia.F_2db23, 3, 0), 0x2238C: (ia.F_2238c, 3, 16),
    0x222C0: (ia.F_222c0, 1, 16), 0x22029: (ia.F_22029, 1, 16), 0x2DAA3: (ia.F_2daa3, 1, 0),
    0x26BA5: (ia.F_26ba5, 3, 0), 0x26B7D: (ia.F_26b7d, 2, 0), 0x26B0D: (ia.F_26b0d, 1, 0),
    0x2DF6D: (ia.F_2df6d, 2, 0), 0x2D2B8: (ia.F_2d2b8, 2, 0), 0x2C972: (ia.F_2c972, 2, 16),
    # destruction, victoire, radio
    0x24410: (ia.F_24410, 2, 0), 0x30447: (ia.F_30447, 1, 0), 0x2E213: (ia.F_2e213, 3, 0),
    0x2E295: (ia.F_2e295, 2, 0), 0x7FFF: (ia.F_7fff, 2, 0), 0x2E30A: (ia.F_2e30a, 2, 0),
    0x2E36E: (ia.F_2e36e, 1, 16), 0x28AE9: (ia.F_28ae9, 3, 0),
    # nouvelle vague, creation d'un vaisseau, ordre 4, modes 1 et 8
    0x2CACC: (ia.F_2cacc, 3, 0), 0x312DD: (ia.F_312dd, 0, 0), 0x3166D: (ia.F_3166d, 2, 16),
    0x314AA: (ia.F_314aa, 3, 0), 0x31763: (ia.F_31763, 1, 0), 0x3160B: (ia.F_3160b, 1, 0),
    0x312A4: (ia.F_312a4, 3, 0), 0x3121B: (ia.F_3121b, 2, 16), 0x6B50: (ia.F_6b50, 0, 0),
    0x6B9B: (ia.F_6b9b, 0, 0), 0x2E008: (ia.F_2e008, 0, 0), 0x425D0: (ia.F_425d0, 1, 0),
    0x424F2: (ia.F_424f2, 1, 0), 0x44473: (ia.F_44473, 1, 0), 0x4432E: (ia.F_4432e, 3, 0),
    0x45F18: (ia.F_45f18, 1, 0), 0x45EAA: (ia.F_45eaa, 1, 0), 0x46337: (ia.F_46337, 3, 0),
    0x42D29: (ia.F_42d29, 2, 0), 0x42CAA: (ia.F_42caa, 3, 0), 0x45779: (ia.F_45779, 2, 0),
    0x313B8: (ia.F_313b8, 2, 0),
    # pas complet
    0x5515: (ia.F_5515, 0, 0), 0x2B06B: (ia.F_2b06b, 0, 0), 0x55BE: (ia.F_55be, 0, 0),
    0x2988D: (ia.F_2988d, 0, 0), 0x2C0D0: (ia.F_2c0d0, 1, 0), 0x2B67B: (ia.F_2b67b, 1, 0),
    0x2FD92: (ia.F_2fd92, 1, 0), 0x2FCBE: (ia.F_2fcbe, 1, 0), 0x2FC93: (ia.F_2fc93, 1, 0),
    # commandes du joueur, rendu minimal (projection), temps du TrainSim
    0x6347: (ia.F_6347, 0, 16), 0x5A2E: (ia.F_5a2e, 0, 0), 0x59EA: (ia.F_59ea, 0, 0),
    0x2F726: (ia.F_2f726, 1, 0), 0x2FE2E: (ia.F_2fe2e, 1, 0), 0x2FE88: (ia.F_2fe88, 0, 0),
    0x28D7B: (ia.F_28d7b, 0, 0), 0x6B06: (ia.F_6b06, 0, 16), 0x6CA0: (ia.F_6ca0, 0, 0),
    0x556C: (ia.F_556c, 0, 0), 0x6BFA: (ia.F_6bfa, 0, 0),
}
# hors modele, ecritures relevees puis rejouees : texte, voyants, voix, selection d'arme du cockpit,
# musique (0x7eeb)
AFFICHAGE = (0x2232D, 0x222FA, 0x247FE, 0x221A9, 0x7EEB, 0x5363, 0x5386, 0x8247,
             0x21AA4, 0x21BAC,    # (radio : a screen's message removed, the menu's prompt)
             # rendu et cockpit (dessin, poussiere 0x2a9a6, flammes des moteurs 0x2f8ea / 0x2fab7)
             0x24C6D, 0x23AA2, 0x2F8EA, 0x2FAB7, 0x8818, 0x8939, 0x23C9E, 0x221E2,
             0x23DCC, 0x53BB, 0x23DE7, 0x8897, 0x24BBA, 0xD820, 0x6BAE, 0x2746, 0xD83E, 0x109B2,
             # preparation de la mission : fichiers, images, cockpit, point de navigation
             0x72DB, 0x10612, 0x3EEDA, 0x3F587, 0x3E96F, 0x3F068, 0x307F9, 0x3EA73,
             0x70C4, 0x5415, 0x3E516, 0x83F6, 0x30AFB,
             # lancement d'une mission de la campagne (tube de lancement)
             0x3C000,
             # mort du joueur : memoire du tas proche, police, tampons, sons, palette
             0x4A10, 0x7550, 0xE101, 0x7F11, 0x7CC4, 0xEE9B, 0xCC00,
             # ejection : sons de la carte (0x3f764 / 0x3f7b4), fichier de la table des vues
             # (0x76e1, taille 0x113e1, malloc 0x4adf, lecture 0x71f0), musique (0xc942, 0x7f2e)
             0x3F764, 0x3F7B4, 0x76E1, 0x113E1, 0x4ADF, 0x71F0, 0xC942, 0x7F2E,
             0x3E665,             # (pilote perdu : texte)
             0xB4CE, 0x8494,      # (appontage : son modifie, arrete)
             # debriefing : tampon de la scene, recopie, rendu ; entrees, attente, musique
             0x542B, 0x54F8, 0x5490, 0xEA79, 0x7ADB, 0x7F4F)
# idem, relevees au site d'appel (overlay 10F0 charge a l'appel puis libere) : site -> (fonction,
# instruction suivante)
SITES = {0x2CA96: (0x24F77, 0x2CA9B),
         0x2BAFB: (0x48610, 0x2BB00), 0x2BC14: (0x48610, 0x2BC19),   # (pilote graphique)
         0x561E: (0x7A46, 0x5622),
         0x5599: (0x7A46, 0x559D), 0x55A9: (0x7A5E, 0x55AD), 0x6CED: (0x7A76, 0x6CF1),
         0x6D4F: (0x7A5E, 0x6D53), 0x6D6D: (0x7A5E, 0x6D71)}
# module d'entrees (hors modele : evenements, etats, curseur) : rendus et ecritures releves
ENTREES = {0xE990: ("peek", 1), 0xEAEA: ("poll", 0), 0xE955: ("etat", None),
           0xEAD0: ("d8d", None), 0xCA76: ("curseur", None)}   # (indice de l'argument pointeur)
PILOTE_SON = 0xB343                      # hors modele : ses poignees sont relevees et rejouees
SON_COMMANDES = 0x1B25                   # (sons des commandes du joueur : 0x18:0x7a5)
# ecrits par les interruptions pendant l'appel : pilote de musique, compteurs a 60 Hz
HORS = ((0x7700, 0x7A04), (0x84B0, 0x84D0), (0xD400, 0xD580))   # (+ etat des sons)
# registres de l'appelant lus a l'entree, ajoutes aux arguments (0x3166d rend di pour une zone)
REGISTRES = {0x3166D: ("di",)}
LONGS = {0x4868F: (1, 2, 3), 0x2D09B: (1,), 0x2D124: (1,), 0x8CD1: (0, 1), 0x8BA1: (0,), 0x8BCB: (0,),
         0x44018: (2,), 0x39424: (4,), 0x40B68: (1,), 0x40A69: (2,)}   # arguments 32 bits (indices des arguments longs)


# campagne (scripts/campagne.txt) : tick d'avant la preparation de la mission (apres le briefing)
PREP_CAMPAGNE = 8300

# ecran "SELECT ENEMY" du TrainSim
ENNEMIS = {"salthi": (72, 45), "dralthi": (72, 88), "krant": (248, 45), "gratha": (248, 88)}


_CHARGES = {}                            # overlay -> adresse (vide a chaque pose des crochets)
_LUS = {}                                # overlay -> adresse ou il vient d'etre lu (banc)


def _masque(off, n=24):
    """Octets a comparer dans le code charge : pas le segment d'un appel lointain (9A off seg),
    reloge au chargement."""
    return [not any(EXE[off + k - j] == 0x9A for j in (3, 4) if k >= j) for k in range(n)]


def adresse(b, off):
    if off < 0x20BC0:
        return b.base * 16 + off - 0x1200
    for o in OVS:
        if o["fichier"] <= off < o["fichier"] + o["taille"]:
            if o["fichier"] not in _CHARGES and o["fichier"] in _LUS:
                _CHARGES[o["fichier"]] = _LUS[o["fichier"]]
            if o["fichier"] not in _CHARGES:
                try:
                    _CHARGES[o["fichier"]] = test_vol.charge(b, o["fichier"])
                except AssertionError:
                    _CHARGES[o["fichier"]] = None
            if _CHARGES[o["fichier"]] is None:
                raise AssertionError("overlay absent")
            return _CHARGES[o["fichier"]] + off - o["fichier"]
    raise ValueError(hex(off))


def placer_appontage(b, ds):
    """Joueur devant le porte-avions (classe 8 parmi 0-9) a son rayon + 400, face a lui, vitesse
    nulle ; B8 / C9C = 1 : l'appontage suit (0x2acf9 : AE = 1)."""
    rw = lambda a: struct.unpack("<h", bytes(b.mu.mem_read(ds + a, 2)))[0]
    rv = lambda a: list(struct.unpack("<3i", bytes(b.mu.mem_read(ds + a, 12))))
    wv = lambda a, v: b.mu.mem_write(ds + a, struct.pack("<3i", *v))
    c = [rw(ia.CLASSE + 2 * s) for s in range(10)].index(8)
    av, r = rv(ia.AVANT + 12 * c), rw(ia.RAYON + 2 * c)
    wv(ia.POS, [p + x * (r + 400) for p, x in zip(rv(ia.pv(c)), av)])
    wv(ia.DROITE, [-x for x in rv(ia.DROITE + 12 * c)])
    wv(ia.HAUT, rv(ia.HAUT + 12 * c))
    wv(ia.AVANT, [-x for x in av])
    wv(ia.VIT, [0, 0, 0])
    b.mu.mem_write(ds + 0xB8, b"\x01\x00")
    b.mu.mem_write(ds + 0xC9C, b"\x01")


def main():
    a = sys.argv[1:]
    force, tir, choc, cmd, prep, fichier = None, False, False, False, False, None
    auto, partout_g, calme, eject, appontage = None, False, False, None, None
    radio_keys = []                      # (-r "N:key,N:key" : keys pressed at step N of the record)
    while a[:1] in (["-m"], ["-t"], ["-c"], ["-k"], ["-p"], ["-s"], ["-a"], ["-g"], ["-q"], ["-e"], ["-l"],
                    ["-r"]):
        if a[0] == "-r":
            radio_keys = sorted((int(x.split(":")[0]), x.split(":")[1]) for x in a[1].split(","))
            a = a[2:]
        elif a[0] == "-a":                 # pilote automatique : touche A au pas N du releve
            auto = int(a[1])
            a = a[2:]
        elif a[0] == "-e":               # ejection : Ctrl E au pas N du releve
            eject = int(a[1])
            a = a[2:]
        elif a[0] == "-l":               # appontage : joueur devant le porte-avions au pas N
            appontage = int(a[1])
            a = a[2:]
        elif a[0] == "-g":               # fonctions d'overlays reconnues a chaque instruction
            partout_g = True
            a = a[1:]
        elif a[0] == "-q":               # pas de touches au hasard (cinematiques : une touche abrege)
            calme = True
            a = a[1:]
        elif a[0] == "-s":                 # autre parcours (scripts/campagne.txt : vol de la campagne)
            fichier = a[1]
            a = a[2:]
        elif a[0] == "-p":                 # preparation de la mission comprise
            prep = True
            a = a[1:]
        elif a[0] == "-t":               # le joueur vise l'objet 1 et tire
            tir = True
            a = a[1:]
        elif a[0] == "-k":               # le joueur se sert de toutes les commandes
            cmd = True
            a = a[1:]
        elif a[0] == "-c":               # l'objet 1 place contre le joueur tous les 60 pas
            choc = True
            a = a[1:]
        else:
            force = int(a[1])
            a = a[2:]
    ennemi = "salthi"
    if a and a[0] in ENNEMIS:
        ennemi = a.pop(0)
    npas = int(a[0]) if a else 400
    graine = int(a[1]) if len(a) > 1 else 1
    choix = [int(x, 16) for x in a[2:]] or list(FONCTIONS)
    if force is not None and 0x477E8 not in choix:
        choix.append(0x477E8)
    b = banc.Banc()
    script = (banc.RACINE / "tools-py/wc/scripts/simulateur.txt").read_text()
    if fichier and prep:                 # (campagne : jusqu'au clic sur "Mission Hangar")
        lignes = Path(fichier).read_text().splitlines()
        b.jouer("\n".join(lignes[:[k for k, x in enumerate(lignes) if "clic 300 50" in x][0]]))
    elif fichier:
        b.jouer(Path(fichier).read_text())
    elif prep:                           # (jusqu'a l'ecran du choix de l'adversaire)
        lignes = script.splitlines()
        b.jouer("\n".join(lignes[:[k for k, x in enumerate(lignes) if "clic 72 45" in x][0]]))
    else:
        b.jouer(script.replace("clic 72 45", "clic %d %d" % ENNEMIS[ennemi]))
    ds = (b.base + banc.DGROUP) * 16
    stats = {off: [0, 0, None] for off in choix}
    attente = {}
    hooks = {}
    sons, attente_son = [], set()
    entrees, attente_ent = [], {}        # module d'entrees : (genre, ecritures, valeur, evenement)
    clavier = (b.base + 0x8EE) * 16      # table des touches du gestionnaire d'int 9
    forces = [0]                         # nombre de forcages (-m) faits
    affs, attente_aff, avant_site = [], {}, {}

    def purger():
        """Records left open whose call has returned (stack back above their entry: the return was
        missed, e.g. an overlay moved) : dropped, they would hide every later frontier."""
        sp = b.r('sp')
        for d in (attente_aff, avant_site):
            for k, v in list(d.items()):
                if 0 < ((sp - v[-1]) & 0xFFFF) < 0x8000:
                    del d[k]
        for k in list(avant_site):           # (a site, a call to the graphics driver : within a step)
            if site_pas.get(k, b.pas) != b.pas:
                del avant_site[k]

    def aff_entree(off):
        attendu = EXE[off:off + 8]
        if 0x9A in attendu[:5]:
            attendu = attendu[:attendu.index(0x9A) + 3]

        def f(mu, adr, taille, _):
            if bytes(mu.mem_read(adr, len(attendu))) != attendu:
                return
            purger()
            if attente_aff or avant_site:   # (appele par une autre : deja dans son releve)
                return

            sp = b.r('sp')
            ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
            ret = cs * 16 + ip
            attente_aff[ret] = (off, bytes(mu.mem_read(ds, 0x10000)), sp)
            if ("aff", ret) not in hooks:
                hooks["aff", ret] = mu.hook_add(UC_HOOK_CODE, aff_retour, None, ret, ret)
        return f

    def aff_retour(mu, adr, taille, _):       # (retf ou retf n)
        if adr not in attente_aff or not 4 <= ((b.r('sp') - attente_aff[adr][2]) & 0xFFFF) <= 16:
            return
        off, avant, sp = attente_aff.pop(adr)
        apres = bytes(mu.mem_read(ds, 0x10000))
        lim = 0x10000 if glob[0] else (sp - 0x1000) & 0xFFFF   # (etape : tout, pile comprise)
        affs.append((off, [(x, apres[x]) for x in range(lim) if avant[x] != apres[x]], b.r('ax'),
                     b.r('dx')))

    def son_entree(mu, adr, taille, _):
        if attente_aff or avant_site or attente_son:   # (son joue par l'affichage, ou par un
            return                                     # autre son : dans son releve)
        sp = b.r('sp')
        ip, cs = struct.unpack("<HH", mu.mem_read(b.r('ss') * 16 + sp, 4))
        ret = cs * 16 + ip
        attente_son.add((ret, (sp + 4) & 0xFFFF))
        if ("son", ret) not in hooks:
            hooks["son", ret] = mu.hook_add(UC_HOOK_CODE, son_retour, None, ret, ret)

    def son_retour(mu, adr, taille, _):
        cle = (adr, b.r('sp'))
        if cle in attente_son:
            attente_son.discard(cle)
            sons.append(ia.s32((b.r('dx') << 16) | b.r('ax')))

    def ent_entree(off):
        genre, iptr = ENTREES[off]

        def f(mu, adr, taille, _):
            if attente_ent or attente_aff or avant_site:   # (appele par une autre frontiere)
                return
            sp = b.r('sp')
            ip, cs, a0, a1 = struct.unpack("<HHHH", mu.mem_read(b.r('ss') * 16 + sp, 8))
            ret = cs * 16 + ip
            ptr = (a0, a1)[iptr] if iptr is not None else None
            attente_ent[ret] = (genre, bytes(mu.mem_read(ds, 0x10000)), sp, ptr)
            if ("ent", ret) not in hooks:
                hooks["ent", ret] = mu.hook_add(UC_HOOK_CODE, ent_retour, None, ret, ret)
        return f

    def ent_retour(mu, adr, taille, _):
        if adr not in attente_ent or not 4 <= ((b.r('sp') - attente_ent[adr][2]) & 0xFFFF) <= 16:
            return
        genre, avant, sp, ptr = attente_ent.pop(adr)
        apres = bytes(mu.mem_read(ds, 0x10000))
        lim = (sp - 0x1000) & 0xFFFF
        ev = struct.unpack("<8h", apres[ptr:ptr + 16]) if ptr is not None else None
        entrees.append((genre, [(x, apres[x]) for x in range(lim) if avant[x] != apres[x]],
                        struct.unpack("<h", struct.pack("<H", b.r('ax')))[0], ev))
    for off in ENTREES:
        a_ = adresse(b, off)
        b.mu.hook_add(UC_HOOK_CODE, ent_entree(off), None, a_, a_)

    def entree(off):
        modele, nargs, rendu = FONCTIONS[off]
        attendu = EXE[off:off + 8]
        if 0x9A in attendu[:5]:              # (appel lointain : segment reloge en memoire)
            attendu = attendu[:attendu.index(0x9A) + 3]

        def f(mu, adr, taille, _):
            if bytes(mu.mem_read(adr, len(attendu))) != attendu:
                return
            sp = b.r('sp')
            mots = struct.unpack("<HH" + "h" * (nargs + len(LONGS.get(off, ()))),
                                 mu.mem_read(b.r('ss') * 16 + sp, 4 + 2 * (nargs + len(LONGS.get(off, ())))))
            ip, cs, brut = mots[0], mots[1], list(mots[2:])
            if off == 0x477E8 and force is not None:   # (avant la copie de DGROUP)
                i = brut[0]
                if struct.unpack("<h", mu.mem_read(ds + ia.MANOEUVRE + 2 * i, 2))[0] != force:
                    mu.mem_write(ds + ia.MANOEUVRE + 2 * i, struct.pack("<h", force))
                    mu.mem_write(ds + 0xBEA8 + i, b"\0")
                    mu.mem_write(ds + 0xC34E + 2 * i, b"\0\0")
                    forces[0] += 1
            args, k = [], 0
            for n in range(nargs):
                if n in LONGS.get(off, ()):
                    args.append(ia.s32((brut[k] & 0xFFFF) | (brut[k + 1] << 16)))
                    k += 2
                else:
                    args.append(brut[k])
                    k += 1
            for r_ in REGISTRES.get(off, ()):
                args.append(ia.m16(b.r(r_)))
            ret = cs * 16 + ip
            n0e = len(entrees)
            if off == 0x6347:                # (Ctrl, Alt, Maj : lus dans la table des touches)
                t = bytes(mu.mem_read(clavier, 0x200))
                entrees.append(("clavier", [], (t[0x13F], t[0x15A], t[0x14C] | t[0x158]), None))
            attente.setdefault((ret, (sp + 4) & 0xFFFF), []).append(
                (off, args, bytes(mu.mem_read(ds, 0x10000)), sp, len(sons), forces[0], len(affs),
                 n0e))
            if ret not in hooks:
                hooks[ret] = mu.hook_add(UC_HOOK_CODE, retour, None, ret, ret)
        return f

    def retour(mu, adr, taille, _):
        cle = (adr, b.r('sp'))
        if cle not in attente or not attente[cle]:
            return
        off, args, avant, sp, n0, f0, a0, n0e = attente[cle].pop()
        if f0 != forces[0]:                  # forcage pendant l'appel (appelants de 0x477e8)
            stats.setdefault(("forcage pendant l'appel", hex(off)), [0, 0, None])[0] += 1
            return
        apres = bytes(mu.mem_read(ds, 0x10000))
        modele, nargs, rendu = FONCTIONS[off]
        m = ia.Mem(avant, test_vol.TABLES)
        m.sons = iter(sons[n0:])
        m.affichages = iter(affs[a0:])
        m.entrees = iter(entrees[n0e:])
        try:
            r = modele(m, *args)
        except ia.NonModelise as e:
            nm = stats.setdefault(("non modelise", str(e)), [0, 0, None])
            nm[0] += 1
            if nm[0] == 1 and "DEBUG" in __import__("os").environ:
                print("  (", hex(off), "affichages releves :", [hex(x[0]) for x in affs[a0:a0 + 30]], ")")
            return
        limite = (sp - 0x1000) & 0xFFFF
        diff = [x for x in range(limite) if m.d[x] != apres[x] and not any(d <= x < f for d, f in HORS)]
        ok = not diff
        if rendu:
            obtenu = b.r('ax') if rendu == 16 else (b.r('dx') << 16) | b.r('ax')
            ok = ok and ((r or 0) & (0xFFFF if rendu == 16 else 0xFFFFFFFF)) == obtenu
        s = stats[off]
        s[0] += 1
        if not ok:
            s[1] += 1
            if s[2] is None:
                s[2] = (b.pas, args, [hex(x) for x in diff[:12]],
                        [(hex(x), avant[x], apres[x], m.d[x]) for x in diff[:6]],
                        (r, b.r('ax'), b.r('dx')) if rendu else None)
    fonc_adr = set()

    glob = [False]                       # (-p : fonctions des overlays reconnues a chaque instruction)

    def accrocher_fonctions():           # (overlays charges en cours de partie : 114B...)
        _CHARGES.clear()
        for off in choix:
            if glob[0] and off >= 0x20BC0:
                continue
            try:
                adr = adresse(b, off)
            except AssertionError:
                continue
            if (off, adr) not in fonc_adr:
                fonc_adr.add((off, adr))
                b.mu.hook_add(UC_HOOK_CODE, entree(off), None, adr, adr)
    accrocher_fonctions()
    for off in (PILOTE_SON, SON_COMMANDES):
        adr = adresse(b, off)
        b.mu.hook_add(UC_HOOK_CODE, son_entree, None, adr, adr)
    aff_adr = set()

    def accrocher_affichage():           # (overlays charges en cours de partie : 10F0)
        _CHARGES.clear()
        for off in AFFICHAGE:
            if glob[0] and off >= 0x20BC0:
                continue
            try:
                adr = adresse(b, off)
            except AssertionError:
                continue
            if (off, adr) not in aff_adr:
                aff_adr.add((off, adr))
                b.mu.hook_add(UC_HOOK_CODE, aff_entree(off), None, adr, adr)
    accrocher_affichage()

    site_pas = {}

    def site_avant(off, apres):
        def f(mu, adr, taille, _):
            avant_site[apres] = (off, bytes(mu.mem_read(ds, 0x10000)), b.r('sp'))
            site_pas[apres] = b.pas
        return f

    def site_apres(mu, adr, taille, _):
        for cle, (off, avant, sp) in list(avant_site.items()):
            try:
                a_ = adresse(b, cle)
            except AssertionError:       # (overlay sorti du cache : position relue)
                _CHARGES.clear()
                try:
                    a_ = adresse(b, cle)
                except AssertionError:
                    continue
            if a_ == adr:
                del avant_site[cle]
                apres = bytes(mu.mem_read(ds, 0x10000))
                lim = 0x10000 if glob[0] else (sp - 0x1000) & 0xFFFF
                affs.append((off, [(x, apres[x]) for x in range(lim) if avant[x] != apres[x]],
                             b.r('ax')))
    sites_adr = set()

    def accrocher_sites():               # (overlays absents a l'ecran du choix : -p)
        _CHARGES.clear()
        for site, (off, apres) in SITES.items():
            try:
                a1, a2 = adresse(b, site), adresse(b, apres)
            except AssertionError:
                continue
            if (site, a1) not in sites_adr:
                sites_adr.add((site, a1))
                b.mu.hook_add(UC_HOOK_CODE, site_avant(off, apres), None, a1, a1)
                b.mu.hook_add(UC_HOOK_CODE, site_apres, None, a2, a2)
    accrocher_sites()

    def lecture(b_, chemin, pos, lin, n):    # overlay lu dans WC.EXE : crochets a sa place
        if chemin.name.upper() != "WC.EXE":
            return
        lus = [o for o in OVS if pos <= o["fichier"] < pos + n]
        for o in lus:
            _LUS[o["fichier"]] = lin + o["fichier"] - pos
        if lus:
            accrocher_affichage()
            accrocher_fonctions()
            accrocher_sites()
            for o in lus:
                del _LUS[o["fichier"]]
    b.apres_lecture.append(lecture)
    rnd = random.Random(graine)
    if prep:
        # Les overlays se chargent et se deplacent pendant la preparation : leurs fonctions sont
        # reconnues a chaque instruction (debut de 6 octets, puis le controle de chaque crochet).
        glob[0] = True
        signes = {}
        for off, crochet in [(o, entree) for o in choix] + [(o, aff_entree) for o in AFFICHAGE]:
            if off < 0x20BC0:
                continue
            masque = _masque(off)
            signes.setdefault(EXE[off:off + 6], []).append((off, EXE[off:off + 24], masque,
                                                            crochet(off)))

        pile_min = [0x10000]             # (sp le plus bas pendant l'etape : pile exclue)

        def partout(mu, adr, taille, _):
            # retours (adresse de retour corrigee si l'overlay a bouge : pile seule)
            sp = b.r('sp')
            if sp < pile_min[0]:
                pile_min[0] = sp
            for (ret, s), v in list(attente.items()):
                if v and s == sp:
                    retour(mu, ret, taille, _)
            for ret, (o_, av_, s0) in list(attente_aff.items()):
                if 4 <= ((sp - s0) & 0xFFFF) <= 16:
                    aff_retour(mu, ret, taille, _)
            if mu.mem_read(adr, 1)[0] != 0x55:
                return
            for off, sig, masque, f in signes.get(bytes(mu.mem_read(adr, 6)), ()):
                if (off, adr) in fonc_adr or (off, adr) in aff_adr:   # (deja un crochet fixe)
                    continue
                lu = mu.mem_read(adr, 24)
                if all(lu[k] == sig[k] for k in range(24) if masque[k]):
                    f(mu, adr, taille, _)
        h_glob = [None]
        if not fichier:
            h_glob[0] = b.mu.hook_add(UC_HOOK_CODE, partout)
        # Etape entiere (mission.F_etape_trainsim) : DGROUP a la tete de l'etape (0x41adb,
        # overlay 11C4) et au premier tour de la boucle (0x6ec4), frontieres rejouees.
        etape = {}
        sig_e = EXE[0x41ADB:0x41ADB + 24]
        msq_e = _masque(0x41ADB)

        def tete(mu, adr, taille, _):
            if etape or mu.mem_read(adr, 1)[0] != sig_e[0]:
                return
            lu = mu.mem_read(adr, 24)
            if all(lu[k] == sig_e[k] for k in range(24) if msq_e[k]):
                etape["avant"] = (bytes(mu.mem_read(ds, 0x10000)), len(sons), len(affs),
                                  len(entrees), b.r('sp'))
        # Campagne : mission (a, b) de 0x40514, de l'entree de 0x305c7 (overlay 1150, reconnue
        # a sa signature ; arguments sur la pile) au premier tour ; crochets partout des cet appel.
        # (Crochets poses peu avant la preparation, apres le briefing : cache de traduction vide.)
        sig_p = EXE[0x305C7:0x305C7 + 24]
        msq_p = _masque(0x305C7)

        def tete_campagne(mu, adr, taille, _):
            if etape or mu.mem_read(adr, 1)[0] != sig_p[0]:
                return
            lu = mu.mem_read(adr, 24)
            if not all(lu[k] == sig_p[k] for k in range(24) if msq_p[k]):
                return
            attente_aff.clear()
            avant_site.clear()
            attente_ent.clear()
            etape["mission"] = struct.unpack("<hh", mu.mem_read(b.r('ss') * 16 + b.r('sp') + 4, 4))
            etape["avant"] = (bytes(mu.mem_read(ds, 0x10000)), len(sons), len(affs),
                              len(entrees), b.r('sp'))
            h_glob[0] = b.mu.hook_add(UC_HOOK_CODE, partout)
            b.mu.ctl_flush_tb()
        if fichier:
            b.clic(300, 50)
            while b.ticks < PREP_CAMPAGNE:
                b.tick()
            h_tete = b.mu.hook_add(UC_HOOK_CODE, tete_campagne)
            b.mu.ctl_flush_tb()
        else:
            h_tete = b.mu.hook_add(UC_HOOK_CODE, tete)
            b.clic(*ENNEMIS[ennemi])
        tour = [False]                   # (jusqu'au premier tour de la boucle : 0x6ec4)
        a_tour = b.base * 16 + 0x6EC4 - 0x1200
        def au_tour(mu, adr, taille, _):
            if not tour[0]:
                tour[0] = True
                etape["apres"] = bytes(mu.mem_read(ds, 0x10000))
        h_tour = b.mu.hook_add(UC_HOOK_CODE, au_tour, None, a_tour, a_tour)
        while not tour[0] and b.fini is None:
            b.tick()
        b.mu.hook_del(h_tour)
        b.mu.hook_del(h_tete)
        if "avant" in etape:
            avant, n0, a0, e0, sp0 = etape["avant"]
            apres = etape["apres"]
            if __import__("os").environ.get("ETAPE"):    # (etat de tete et frontieres : analyse)
                import pickle
                with open(__import__("os").environ["ETAPE"], "wb") as f:
                    pickle.dump((avant, apres, sons[n0:], affs[a0:], entrees[e0:])
                                + ((etape["mission"],) if fichier else ()), f)
            m = ia.Mem(avant, test_vol.TABLES)
            m.sons, m.affichages, m.entrees = iter(sons[n0:]), iter(affs[a0:]), iter(entrees[e0:])
            try:
                if fichier:
                    nom = "mission %d, %d (0x305c7, 0x6e29 -> premier tour)" % etape["mission"]
                    mission.F_mission(m, *etape["mission"])
                else:
                    nom = "etape du TrainSim (0x41adb -> premier tour)"
                    mission.F_etape_trainsim(m)
                lim = pile_min[0] - 0x20       # (pile reellement utilisee exclue)
                diff = [x for x in range(lim) if m.d[x] != apres[x]
                        and not any(d <= x < f for d, f in HORS)]
                print(f"  {nom} (pile {pile_min[0]:#x}-{sp0:#x}) : {len(diff)} octet(s) d'ecart"
                      + (f" {[(hex(x), avant[x], apres[x], m.d[x]) for x in diff[:8]]}" if diff else ""))
            except ia.NonModelise as e:
                print("  preparation : non modelise :", e)
        if h_glob[0] is not None:
            b.mu.hook_del(h_glob[0])
        attente_aff.clear()               # (appels en cours au premier tour : hors des releves)
        avant_site.clear()
        attente_ent.clear()
        if "DEBUG" in __import__("os").environ:
            print("  attente_aff :", [(hex(k), hex(v[0])) for k, v in attente_aff.items()],
                  "attente :", [(hex(k[0]), [hex(x[0]) for x in v]) for k, v in attente.items() if v])
        glob[0] = False
        accrocher_affichage()
        accrocher_fonctions()
        accrocher_sites()
    if partout_g:                        # (overlays charges puis deplaces : leurs entrees reconnues
        sigs = {}                        #  a chaque instruction, par leurs premiers octets ; aussi
        for off, crochet in [(o, entree) for o in choix] + [(o, aff_entree) for o in AFFICHAGE]:
            if off >= 0x20BC0:           #  les affichages)
                sigs.setdefault(EXE[off:off + 6], []).append((off, EXE[off:off + 24], _masque(off),
                                                              crochet(off)))

        def partout2(mu, adr, taille, _):
            if mu.mem_read(adr, 1)[0] != 0x55:
                return
            for off, sig, masque, f in sigs.get(bytes(mu.mem_read(adr, 6)), ()):
                if (off, adr) in fonc_adr or (off, adr) in aff_adr:
                    continue
                lu = mu.mem_read(adr, 24)
                if all(lu[k] == sig[k] for k in range(24) if masque[k]):
                    f(mu, adr, taille, _)
        b.mu.hook_add(UC_HOOK_CODE, partout2)
    p0, t0 = b.pas, b.ticks
    touches = ["haut", "bas", "gauche", "droite", "+", "-", "tab"]
    def attente_vide():                  # (vrai si un appel verifie est en cours)
        return any(v for v in attente.values()) or attente_aff or avant_site or attente_ent

    dernier_choc = [None]
    while b.pas < p0 + npas and b.ticks < t0 + 8 * npas and b.fini is None:
        if choc and b.pas % 60 == 30 and dernier_choc[0] != b.pas and not attente_vide():
            dernier_choc[0] = b.pas
            d = b.dgroup()
            r = (struct.unpack_from("<h", d, ia.RAYON)[0] + struct.unpack_from("<h", d, ia.RAYON + 2)[0]) >> 2
            p = list(struct.unpack_from("<3i", d, ia.POS))
            p[0] += r << 8
            b.mu.mem_write(ds + ia.POS + 12, struct.pack("<3i", *p))
        if b.ticks % 50 == 0:
            accrocher_affichage()
            accrocher_fonctions()
            accrocher_sites()
        if tir:
            d = b.dgroup()                # (ecran : relatif au centre de la vue, 3BE4 / 3BE6)
            ex, ey, cx, cy = (struct.unpack_from("<h", d, a)[0]
                              for a in (ia.ECRAN_X + 2, 0xAD44 + 2, 0x3BE4, 0x3BE6))
            ex, ey = ex + cx, ey + cy
            if ex != -0x7FFF + cx and 0 <= ex < 320 and 0 <= ey < 200:
                b.souris[0], b.souris[1], b.souris[2] = ex, ey, 1
            else:
                b.souris[2] = 0
                if b.ticks % 20 == 0:
                    b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        elif cmd:                         # souris, boutons (1 gauche, 2 droit), touches, Maj
            if b.ticks % 9 == 0:
                b.souris[0] = max(0, min(319, b.souris[0] + rnd.randint(-40, 40)))
                b.souris[1] = max(0, min(199, b.souris[1] + rnd.randint(-30, 30)))
            if b.ticks % 23 == 0:
                b.souris[2] = rnd.choice([0, 0, 0, 1, 2, 3])
            if b.ticks % 17 == 0:
                if rnd.random() < 0.2:
                    b.appuyer("maj", rnd.randint(4, 20))
                b.appuyer(rnd.choice(touches + ["espace", "retour", "entree", ".", ",", "inser",
                                                "suppr", "pave5", "pave7", "pave3", "w", "t", "g"]),
                          rnd.randint(1, 20))
        elif b.ticks % 20 == 0 and not calme:
            b.souris[0], b.souris[1] = rnd.randint(60, 260), rnd.randint(30, 170)
        if b.ticks % 41 == 0 and not cmd and not calme:
            b.appuyer(rnd.choice(touches), rnd.randint(4, 30))
        if auto is not None and b.pas >= p0 + auto:
            b.appuyer("a")
            auto = None
        while radio_keys and b.pas >= p0 + radio_keys[0][0]:
            b.appuyer(radio_keys.pop(0)[1])
        if appontage is not None and b.pas >= p0 + appontage:
            placer_appontage(b, ds)
            appontage = None
        if eject is not None and b.pas >= p0 + eject:
            b.appuyer("ctrl", 30)
            b.appuyer("e", 4, b.ticks + 3)
            eject = None
        b.tick()
    print(f"{b.pas - p0} pas" + (f" (fin du programme : {b.fini})" if b.fini is not None else "") + f", {b.ticks - t0} ticks")
    if attente_aff or avant_site or attente_ent:
        print("  releves restes ouverts :", [(hex(k), hex(v[0])) for k, v in attente_aff.items()],
              [hex(k) for k in avant_site], [(hex(k), v[0]) for k, v in attente_ent.items()])
    for off, (n, faux, ex) in stats.items():
        if isinstance(off, tuple):
            print(f"  {off[0]} : {off[1]} ({n} appels)")
            continue
        print(f"  {off:06x} {FONCTIONS[off][0].__name__:10s} {n:6d} appels, {faux} ecart(s)"
              + (f"\n     ex. {ex}" if ex else ""))


if __name__ == "__main__":
    main()
