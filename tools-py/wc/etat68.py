#!/usr/bin/env python3
# Etat du vol en ordre 68000 (src/vol.i, ia.i, combat.i) : meme disposition que le segment des
# donnees de l'original (DGROUP), mots et mots longs grand-boutistes. Copie brute du segment, puis
# les mots et mots longs de la carte sont retournes (un champ absent de la carte reste
# petit-boutiste : faux pour le 68030 ; test_ia68.py verifie que la carte couvre chaque mot et mot
# long lu ou ecrit par le modele).
# Tableaux par objet : 64 entrees (objets 0-60, camera 61, 62-63 : la table suivante commence
# juste apres), 10 pour ceux des vaisseaux. Plus : scripts d'animation (mots pointes par le champ
# +0x18 des classes), fiches des classes (0x6F octets), des pilotes de la mission (0x2A) et des
# vagues / points de navigation (0x4D) ; les scripts sont lus dans le segment initial de WC.EXE
# (fixes en cours de partie).
import struct
from pathlib import Path

NOBJ = 64                   # tableaux par objet
NVAIS = 10                  # tableaux des vaisseaux seulement (objets 0-9)
RACINE = Path(__file__).resolve().parents[2]

# (adresse, nombre, taille en octets)
TABLES = (
    (0x3C92, 91, 2),          # cosinus
    (0x3D48, 257, 2),         # arc cosinus
    (0x4008, 0x5A, 2),        # cles de l'arbre des hypotenuses (90 noeuds ; 4060 : noeud 0x2C)
    (0x40BC, 0x5A, 2),        # facteurs (416E : le dernier)
)
VECTEURS = (0xA9C2, 0xCAE2, 0xAEB6, 0xB1B6, 0xB4B6, 0xCE9A)     # position, vitesse, axes, camera
MOTS_OBJ = (0xBD1A, 0xACC4, 0xAD44, 0xC3B0, 0xBFF8, 0xB8E2, 0xBF42, 0xBD9A, 0xD1AC, 0xBB8E,
            0xBB02, 0xB7CA, 0xB862, 0xB976, 0xBEB2, 0xC0BA, 0xC17A, 0xC28E, 0xC6D2, 0xC9BA,
            0xBC0E, 0xBC8E)                                # (place du dernier dessin : vue)
LONGS_OBJ = (0xB9F6, 0xC754, 0x8A8C)                     # consigne, C754, poignees des sons
MOTS_VAIS = (0xCA56, 0xC364, 0xC68A, 0xC6BE, 0xC378, 0xC38C, 0xAE60, 0xC94C, 0xAE4C, 0xB7B6,
             0xBE26, 0xBE3A, 0xBE94, 0xBFC2, 0xC34E, 0xC670, 0xC69E, 0xC960, 0xC974, 0xCDE2,
             0xD3E6, 0x31C4, 0x9E2E, 0x9E18)
OBJETS = (tuple((a, NOBJ * 3, 4) for a in VECTEURS)
          + tuple((a, NVAIS * 3, 4) for a in (0xADC4, 0xCA6A))      # points, places en formation
          + ((0xA9B6, 3, 4), (0xAEAA, 3, 4))                       # position, droite de l'objet -1
          + tuple((a, NOBJ, 2) for a in MOTS_OBJ) + tuple((a, NOBJ, 4) for a in LONGS_OBJ)
          + tuple((a, NVAIS, 2) for a in MOTS_VAIS)
          + ((0xBE6C, NVAIS, 4),                                   # energie
             (0xC430, 2 * NVAIS, 2), (0xC988, 2 * NVAIS, 2),       # boucliers, maximaux
             (0xC85E, 4 * NVAIS, 2),                               # blindage
             (0xC1FA, 3 * NVAIS, 2),                               # decalages en formation
             (0xBF32, 8, 2),                                       # modes de l'ecran (0x22029)
             (0xBE58, NVAIS, 2))                                   # candidats des leurres
          + tuple((0xC473 + 0x33 * i + 5 * k + d, 1, 2)            # armes : type, point de depart
                  for i in range(NVAIS) for k in range(10) for d in (0, 2)))
GLOBALES = (
    (0x3BD0, 2, 2),           # hasard (mot haut, mot bas)
    (0x3F4A, 5, 2),           # racine : somme laissee, compteur
    (0x4170, 2, 2),           # rayon x 256 (0x8ee0)
    (0x9152, 1, 4),           # poignee du son de la postcombustion
    (0xBB82, 3, 4),           # pas d'acceleration du joueur
    (0xBAF6, 3, 4), (0x913E, 3, 4), (0xC6B2, 3, 4),               # vers la cible, direction, choc
    (0x8D98, 1, 4), (0x9D98, 2, 4), (0x5901, 1, 4),
    (0xD1C, 31, 2),           # classes des debris (4 series de 7), des eclats (D54)
    (0xFE4, 5 * 0x18, 2),     # formations predefinies (5 x 0x30 octets)
    (0x3200, 5, 2),           # listes de manoeuvres des pilotes (pointeurs)
    (0x9560, 9, 2), (0xA868, 18, 2), (0xC260, 8, 2),
    (0x87F2, 2, 2), (0x7728, 3, 2),                                # rand() du C, 3e generateur
    (0x6302, 3 * 0x40, 2),    # points de depart des armes (3 mots)
    # boucle du vol (boucle.i) : commandes, vues, rendu minimal
    (0xD1, 6, 2), (0xDD, 6, 2),                    # seuils des crans du manche a la souris (x, y)
    (0xC9, 4, 2), (0xE9, 1, 4), (0xEF, 2, 2),      # manette (axes, boutons), manche a la souris
    (0xB0, 4, 2), (0xC6, 1, 2),                    # decompte du rendu, curseur centre
    (0xC74, 9, 4),                                 # vecteurs de la camera (vues)
    (0x84C0, 1, 4), (0x84DA, 1, 2), (0x84EE, 2, 2), (0x84FB, 1, 2),
    (0x89B6, 3, 2), (0x89BC, 3, 2), (0x89C4, 1, 2), # etats des commandes du pas
    (0x9F5A, 62 * 3, 4), (0xA242, 62 * 3, 4),     # vecteurs des objets dans la vue
    (0xA816, 4, 2),                                # rectangle de la vue
    (0xB8F6, 64, 2), (0xC8C2, 64, 2),
    (0xC3AA, 2, 2), (0xD19A, 3, 2),                # crans du manche (et ceux du pas precedent)
    # poussiere d'espace et decor (0x2a9a6, 0x2a893)
    (0xB856, 3, 4), (0xBE1A, 3, 4), (0x914C, 2, 2), (0xC362, 1, 2), (0xC9F, 3, 4),
    # preparation d'une mission (mission.i) : poignees d'images, cockpit, points de navigation
    (0x2CDA, 34, 2), (0x2D22, 13, 2), (0x2DD0, 22, 2),   # listes d'images (champ, fichier, bloc)
    (0x64CE, 10, 2),   (0xBFE0, 10, 2), (0x1E6E, 2, 2), (0x8A54, 1, 2), (0x9D90, 1, 2),
    (0x470C, 20, 2), (0x4734, 20, 2),             # points d'accroche des cockpits (8 octets)
    (0x9D88, 1, 4), (0x9D60, 1, 4), (0x9F46, 1, 4), (0x75B, 1, 4), (0x9EF8, 1, 4),
    (0xA864, 1, 4), (0x9D66, 4, 4), (0x9D7E, 1, 4), (0x5D57, 1, 4),
    (0x3BE0, 6, 2), (0x3BEC, 1, 2), (0x8DE6, 2, 2), (0x9EB2, 1, 2), (0x9F3A, 4, 2), (0x9F4E, 4, 2),
    (0xE464, 0x118, 2),                            # table des vues du cockpit (PCSHIP.V04, bloc 6 ;
                                                   #  PCSHIP.V00 : VUES_HORNET)
    (0x955C, 1, 2),                                # fiche de la mission
) + tuple((0x9156 + 0x40 * k + o, 1, 2) for k in range(16) for o in (0, 2)   # points de navigation
) + (                                              #  (type, indice ; puis le texte, des octets)
    (0x2E08, 4, 2),                                # objets de decor de la serie (0x3eeda)
    (0xC686, 1, 4), (0x9D58, 1, 4),                # distance au point de navigation ; tube (0x3c0bb)
    (0xC0, 1, 2), (0x7680, 1, 2),                  # vague de la campagne (0x30627) ; memoire paginee
    (0x6645, 1, 2),                                # l'ailier a rompu la formation (0x42250)
    (0x775, 1, 4), (0x25BA, 4, 2),                 # distance affichee ; tube du lancement
) + tuple((0xD94 + 0x94 * k, 0x25, 4) for k in (1, 2, 3)     # cache des images des classes
) + (
    (0x8D2B, 2, 2), (0x8D3A, 2, 2), (0x9D94, 1, 2), (0x9E16, 1, 2), (0x9E12, 1, 2), (0x9E42, 1, 2),
    (0x9E2C, 1, 2), (0xC27E, 1, 2), (0x662C, 1, 2), (0x8CF4, 1, 2), (0x6641, 1, 2), (0x6647, 1, 2),
    (0x2E10, 2, 2), (0x65A, 1, 2), (0x656, 1, 2), (0x658, 1, 2), (0x39A4, 1, 2), (0x39A2, 1, 2), (0x3BEF, 4, 2), (0x3BFF, 4, 2), (0x2E06, 1, 2), (0x9D76, 1, 4), (0x31C2, 1, 2),
    (0xBFF6, 1, 2), (0x8501, 1, 2), (0x1114, 1, 2), (0xC9D, 1, 2), (0xC2, 1, 2), (0x6643, 1, 2),
    (0xCA46, 2, 2), (0x3004, 1, 2), (0x300C, 1, 2), (0xC178, 1, 2), (0x6626, 1, 2), (0x662E, 1, 2),
    # affichage du vol (pilotes.i, texte.i, cockpit.i, instruments.i, depart.i ; monde.py)
    (0xBE, 1, 2), (0xB04, 1, 2), (0x70A, 2, 4), (0x75F, 2, 4), (0x767, 1, 2), (0x77B, 1, 2),
    (0x77D, 1, 2), (0x794, 9, 2),                 # symbole du verrouillage, rectangles des marques
    (0x7B8, 40, 2),                                # voyants fixes (5 cockpits x 4 x (x, y))
    (0x926, 1, 4), (0xA50, 16, 2), (0xAE1, 4, 2),  # parties de la silhouette, noms (types 9-12)
    (0x2DB2, 13, 2), (0x2E00, 3, 2),               # images du cockpit ; couleur des voyants
    (0x3C0F, 65, 2), (0x42E8, 65, 2),              # tri des objets (marques, objet courant ; liste)
    (0x436A, 35, 2), (0x43B0, 35, 2),              # voyants (x, y : 5 cockpits x 7)
    (0x46BC, 40, 2), (0x475C, 30, 2), (0x4798, 20, 2),   # champs, radar, ecran supplementaire
    (0x6482, 0x26, 2),                             # points d'accroche des armes (suite de 6302)
    (0x6634, 4, 2), (0x663F, 1, 2), (0x7A4C, 1, 2),
    (0x80CC, 1, 2), (0x80DE, 1, 2), (0x80E2, 7, 2), (0x80F3, 2, 2),   # textes, paragraphe
    (0x830C, 200, 2), (0xFE70, 200, 2),            # tables des lignes : ecran, vue (200 : plein ecran)
    # ejection (ejection.i) : images du pilote, camera scriptee, capsule, image de la capsule
    (0x2530, 5, 2), (0x253A, 5, 2), (0x2544, 11, 2), (0x255A, 1, 2), (0x9E9E, 1, 2), (0x3BCC, 1, 2),
    (0x6628, 1, 2), (0x9D7A, 1, 4),
    # appontage (appontage.i) : place des scenes, chasseur (25C2 ; 260A et 261C se recouvrent : une
    # seule plage), script de la camera, lutins (0x16 octets : x, y, dx, dy ; +B script ; +D image ;
    # +11 angle, +13 echelle ; les octets restent)
    (0x9AAE, 1, 2), (0x9AE6, 2, 2), (0x25C2, 24, 2), (0x260A, 32, 2), (0x264A, 14, 2),
    # debriefing : descripteur et contexte des sous-titres (A98E, A82A : comme 9EA2, 9EE6), places du
    # chasseur, de sa verriere, du mecanicien, images, tables par etat (2330, 2338, 237B), degats
    # (20B0 : 5 octets par degat, 32 par classe x 4 : image, puis dx, dy en mots)
    (0xA98E, 8, 2), (0xA82A, 3, 2), (0xA830, 1, 4), (0xA836, 2, 2),
    (0x9ADE, 1, 2), (0x9AB8, 2, 2), (0x9ACC, 2, 2), (0x9AE4, 1, 2), (0x9B10, 1, 2), (0x9AEA, 3, 2),
    (0x9AD8, 1, 4), (0x9ABC, 1, 4), (0x9AC4, 1, 4), (0x9B12, 1, 4), (0x9AC0, 1, 4), (0x9AD4, 1, 4),
    (0x2330, 4, 2), (0x2338, 4, 2), (0x237B, 4, 2),
    # funerailles (funerailles.py) : traits des salves (2383 + 4 i, i < 7), eloges selon la serie
    # (239D + 2 serie, sur la meme grille), "THE END" (23B9) ; etoiles : vitesses (24D2), images
    # (24F2), sens (2512), mobiles (9C86), fixes (9D06), nombres, descripteur ; ceremonie : baie,
    # cercueil, garde d'honneur, echelles, traits, images 7 et 6 ; musique (7732, 652) ; parleur (9886)
    (0x2383, 28, 2), (0x24D2, 33, 2), (0x9C86, 16 * 4, 2), (0x9D06, 10 * 3, 2), (0x9D42, 2, 2),
    (0x9D56, 1, 2), (0x9A8C, 2, 2), (0x9AA8, 2, 2), (0x9AB0, 4, 2), (0x9AF0, 7 * 2, 2), (0x9B0C, 2, 2),
    (0x9B16, 2, 2), (0x7732, 1, 2), (0x652, 1, 2), (0x9886, 1, 2),
    # title menu (title_menu.py): buttons (2797: 3 entries of 5 words, end -1), 27D1, mouse (84A4, 84A6),
    # Secret Missions installed (9A8A)
    (0x2797, 16, 2), (0x27D1, 1, 2), (0x84A4, 2, 2), (0x9A8A, 1, 2),
    # new campaign (trainsim.py): high score scores (longs at odd addresses), 9DCC; text area 300E and
    # its rectangle 301E, strip / table / screen descriptors, work descriptors (FD40, FD50 : after the cockpit's locals and LOCAUX_RADIO); sparks of
    # the fireworks (frame, x, y, colour, sound handle), their images 9B1A
    (0x9DCC, 1, 4), (0x300E, 8, 2), (0x301E, 4, 2), (0x9DE2, 8, 2), (0x9DF2, 8, 2), (0x9E02, 8, 2),
    (0xFD40, 8, 2), (0xFD50, 8, 2), (0x9B1A, 1, 4), (0x3039, 6, 2),   # (names of pilots 9-14: 3027 + 2 id)
    (0xC282, 1, 2), (0x9D92, 1, 2), (0x1BB6, 1, 2), (0x1BB8, 2, 2), (0x1BBC, 9, 2),   # (killboard : date, order)
    (0x8EC8, 7, 2), (0x8E4A, 1, 2), (0xAD8, 2, 2), (0xAE1, 4, 2), (0xAE9, 13, 2),   # radio (radio.py)
    # the bar (bar.py): scripts' table, places, zones, texts (near words of far pointers), default
    # text, status line (98F6-98FE), descriptors (status 98B8, window 9D46)
    (0x1B28, 13, 2), (0x1B42, 8, 2), (0x1B52, 31, 2), (0x1B98, 3, 2), (0x1B9E, 12, 2), (0x17BA, 2, 2),
    (0x1D12, 105, 2), (0x1DE4, 16, 2), (0x1E04, 4, 2), (0x1E0C, 40, 2),         # barracks
    (0x98F6, 5, 2), (0x98B8, 8, 2), (0x9D46, 8, 2),
    # fiches des pilotes (9912 + 0x26 k : 8 ailiers puis le joueur, C240) : grade, missions, victoires
) + tuple((0x9912 + 0x26 * k + 0x1E, 3, 2) for k in range(9)) + (
    # debriefing du commandant : ailier de la serie, travelling de la salle, ejections, 976E, image
    (0xD90, 1, 2), (0x164F, 5, 2), (0xC27A, 1, 2), (0x976E, 1, 2), (0x989C, 1, 4),
    # campagne : pointeur de la table des series, points cumules, drapeaux de la fin de mission
    (0x9A88, 1, 2), (0xC280, 1, 2), (0x2FFA, 3, 2), (0x3000, 2, 2), (0x3006, 3, 2),
    # table des series (CAMP.000 bloc 1 en DFCE : 13 series de 0x5A octets ; +3 seuil, missions en
    # +0xA + 0x14 k : +0 medaille, +2 seuil ; le reste : des octets)
) + tuple(e for s in range(13) for e in ((0xDFCE + 0x5A * s + 3, 1, 2),) + tuple(
    (0xDFCE + 0x5A * s + 0xA + 0x14 * k, 2, 2) for k in range(4))) + (
) + tuple(e for k in range(128) for e in ((0x20B1 + 5 * k, 1, 2), (0x20B3 + 5 * k, 1, 2))
) + (
) + tuple(e for i in range(5) for e in ((0x2042 + 0x16 * i, 4, 2), (0x204D + 0x16 * i, 1, 2),
                                       (0x204F + 0x16 * i, 1, 4), (0x2053 + 0x16 * i, 2, 2))
) + (
    (0x84F7, 1, 4), (0x84FD, 1, 4),                # curseur : image, tampon
    (0x8CB2, 4, 2), (0x8CBA, 2, 2), (0x8CBE, 1, 4), (0x8CC8, 22, 2), (0x8D78, 10, 2),   # radar
    (0x8D3E, 2, 2), (0x8D48, 32, 2), (0x8D96, 1, 2), (0x8D9C, 1, 2),  # curseur, champs de texte
    (0x98CA, 8, 2), (0x9D86, 1, 2),
    (0x9EA2, 8, 2), (0x9EB4, 4, 4),                # ecran ; polices
    (0x9EFE, 2, 2), (0x9F36, 2, 2), (0x9F42, 2, 2), (0x9F4A, 2, 2), (0x9F56, 2, 2),
    (0xA812, 2, 2), (0xA81E, 2, 2), (0xA83C, 8, 2), (0xA854, 8, 2),   # descripteurs
    (0xA84C, 1, 4), (0xA88C, 1, 4), (0xA99E, 1, 4),
    # messages : des ecrans du cockpit (fiches 8D20, 8D2F : 0x219d1), radio (0x26230), dans la vue
    (0x8D20, 5, 2), (0x8D2F, 5, 2), (0xB06, 2, 2), (0x8CB0, 1, 2), (0x84B4, 1, 4), (0x779, 1, 2),
    (0x780, 10, 2),                                # haut de la vue (5 cockpits x (x, y))
    (0x8E90, 14, 4), (0x8ED6, 14 * 11, 4),         # visages, textes radio (14 parleurs x 11)
    (0xC240, 1, 2), (0x17BE, 5, 2),                # fiche du joueur ; grades
    (0x2E34, 16, 2), (0x9556, 2, 2), (0xC274, 2, 2), (0x12E6, 2, 2),   # briefing : couleurs, heure, date
    # scenes du briefing (briefing.py) : tampon, images, etat, public (fiches 136E), gros plans
    (0x9ED6, 8, 2), (0x988C, 1, 4), (0x975A, 1, 4), (0x9872, 1, 4), (0x987E, 1, 4), (0x9888, 1, 4),
    (0x9890, 1, 4), (0x9AE0, 1, 4), (0x98A0, 4, 2), (0x1659, 2, 2), (0x165D, 3, 2), (0x9770, 1, 2),
    (0x14E8, 8 * 12, 2), (0x12EA, 4 * 12, 2),
    # animations : gestes (975E), travelling (pas 15B2, 15CA, 15E2), bouches des lettres a-z (167A)
    (0x975E, 1, 4), (0x15B2, 3 * 12, 2), (0x167A + 2 * 0x61, 26, 2),
    # plan de navigation (carte.py) : echelle, centre, noms par point et etendue, rectangles occupes,
    # noms, compteurs, cadre, symboles des types, ordres
    (0x1114, 2, 2), (0x95C6, 2, 2), (0x95CA, 20, 2), (0x95F2, 4 * 20, 2), (0x96B6, 4 * 23, 2),
    (0x1180, 2, 2), (0x117C, 1, 4), (0x1118, 5 * 8, 2), (0x1192, 6, 2),
) + tuple((0x136E + 16 * p + k, 1, 2) for p in range(8) for k in (0, 2, 4, 6, 8, 0xD)
) + tuple((0x9912 + 0x26 * k + 0x1E, 1, 2) for k in range(9)   # grades des pilotes (98CA) et du joueur
) + tuple((0x9DB3 + 5 * k, 1, 4) for k in range(6)      # (scores of the high score table)
) + tuple(e for k in range(30) for e in ((0x9B1E + 12 * k, 4, 2), (0x9B26 + 12 * k, 1, 4))   # (sparks)
) + tuple(e for c in (0x9EC4, 0x9EE6, 0x9F02, 0x9F24, 0xA890, 0xFC00, 0x9692, 0x96A4, 0x9DA0, 0x9DD0, 0x9900)  # contextes de texte (FC00 :
          for e in ((c, 3, 2), (c + 6, 1, 4), (c + 0xC, 2, 2))      # locaux de 0x235b0, cockpit.LOCAUX)
) + ((0xFC12, 8, 2),                                                 # (et son cadre)
) + tuple((0x443C + 0x80 * c + 0x10 * g, 6, 2) for c in range(5) for g in range(8)   # jauges
) + tuple((a, 1, 2) for a in (
    0xAC, 0xAE, 0xB8, 0xBA, 0xBC, 0xC4, 0x654, 0x65A, 0x7A6, 0xC9D, 0x3077, 0x3079, 0x307B,
    0x3BCE, 0x6601, 0x6603, 0x6605, 0x6607, 0x660B, 0x6624, 0x6626, 0x662C, 0x662E, 0x6630,
    0x6632, 0x8A82, 0x9D94, 0x9D96, 0x9E12, 0x9E14, 0x9E16, 0x9E2C, 0x9E42, 0x9E46, 0x9EFC,
    0xB854, 0xACC2, 0xCE96, 0xCE98, 0xCA3A, 0xCA4A, 0xD24A, 0xBFF6, 0xC0B8, 0xC178, 0xC27C,
    0xC27E, 0xC752, 0xBD18, 0xC3AE, 0xD92, 0x3BE0, 0x76D6, 0x80BA, 0x80F8, 0xC242, 0x662A,
    0x8D9E, 0x8CC2, 0x8CC4, 0x8DE6, 0x8DE8, 0x769, 0x76B, 0x6643))
# (BD18, C3AE : objet -1 des types et des rayons ; 8D9E... : depart d'une arme du joueur au cockpit)
CLASSES, NCLASSES, TCLASSE = 0x49DC, 0x3A, 0x6F             # (0x3B, 0x3C : speciales)
CLASSE_MOTS = (0, 2, 4, 6, 8, 0xA, 0x10, 0x12, 0x14, 0x16, 0x18, 0x1A, 0x20, 0x22, 0x24, 0x26, 0x5B, 0x5D,
               0x5F, 0x61, 0x63, 0x65) + tuple(0x29 + 5 * k + d for k in range(10) for d in (0, 2))
CLASSE_LONGS = (0xC, 0x1C, 0x67, 0x6B)
PILOTES, NPILOTES, TPILOTE = 0x6E80, 0x20, 0x2A
PILOTE_MOTS = (0, 2, 6, 0x15, 0x17, 0x19, 0x1C, 0x20)
PILOTE_LONGS = (9, 0xD, 0x11)                                      # decalage (vecteur)
VAGUES, NVAGUES, TVAGUE = 0x682F, 21, 0x4D                         # (689B : points, + 0x1F)
VAGUE_MOTS = (0x2B,) + tuple(range(0x35, 0x4D, 2))                # arrivee ; escortes, fiches de pilote
VAGUE_LONGS = (0x1F, 0x23, 0x27)                                   # point de navigation
ZONES, NZONES, TZONE = 0xCDF6, 7, 0x14                             # champs d'asteroides (asteroides.py)
ZONE_MOTS, ZONE_LONGS = (0, 0xE, 0x10, 0x12), (2, 6, 0xA)          # type, rayons, nombre ; centre


def scripts(d):
    """Mots des scripts d'animation (champ +0x18 des classes : pointeur ; 0x9xxx saut a
    l'indice xxx, 0xAxxx fin)."""
    mots = set()
    for k in range(NCLASSES):
        p = struct.unpack_from("<H", d, CLASSES + TCLASSE * k + 0x18)[0]
        if not p:
            continue
        i, vus = 0, set()
        while i not in vus and len(vus) < 512:
            vus.add(i)
            a = (p + 2 * i) & 0xFFFF
            mots.add(a)
            mot = struct.unpack_from("<H", d, a)[0]
            if mot & 0xF000 == 0xA000:
                break
            i = mot & 0xFFF if mot & 0xF000 == 0x9000 else i + 1
    return sorted(mots)


# templates copied by bytes over mapped fields (0x37869: player record C240 <- 17C8, pilot records
# 9912 <- 180C): mapped as their destination (source, destination, length)
MIRRORS = ((0x17C8, 0xC240, 0x44), (0x180C, 0x9912, 0x156))


def construire(d):
    """Carte (adresse, nombre, taille) sans chevauchement, depuis le segment initial d : les
    premiers champs l'emportent (variables, tableaux, scripts, puis fiches)."""
    pris, carte_ = set(), []

    def ajouter(a, n, t):
        for k in range(n):
            x = a + t * k
            if any(x + j in pris for j in range(t)):
                continue
            pris.update(x + j for j in range(t))
            carte_.append((x, 1, t))
    for a, n, t in TABLES + OBJETS + GLOBALES:
        ajouter(a, n, t)
    for src, dst, n in MIRRORS:          # (templates copied by bytes: laid out as their copy)
        for a, k, t in [e for e in carte_ if dst <= e[0] < dst + n]:
            ajouter(a - dst + src, k, t)
    for a in scripts(d):
        ajouter(a, 1, 2)
    for base, nb, taille, mots, longs in (
            (CLASSES, NCLASSES, TCLASSE, CLASSE_MOTS, CLASSE_LONGS),
            (PILOTES, NPILOTES, TPILOTE, PILOTE_MOTS, PILOTE_LONGS),
            (VAGUES, NVAGUES, TVAGUE, VAGUE_MOTS, VAGUE_LONGS),
            (ZONES, NZONES, TZONE, ZONE_MOTS, ZONE_LONGS),
            (0xC13A, 4, 0xD, (), (1, 5, 9)),                   # places d'images (pointeurs)
            (0xD256, 16, 0x19, (0, 2, 5, 9, 0xB), (0xD, 0x11, 0x15))):   # points de navigation
        for k in range(nb):
            for c in mots:
                ajouter(base + taille * k + c, 1, 2)
            for c in longs:
                ajouter(base + taille * k + c, 1, 4)
    return tuple(carte_)


_CARTE = None


def carte():
    """Carte du segment de WC.EXE (orig/gog : la copie du joueur)."""
    global _CARTE
    if _CARTE is None:
        import vol
        exe = (RACINE / "orig/gog/WC.EXE").read_bytes()
        _CARTE = construire(vol.Tables.depuis_exe(exe).d)
    return _CARTE


# table des vues du cockpit du Hornet (PCSHIP.V00, bloc 6 : 3 704 octets, des mots), en E464 quand
# le cockpit charge (BFF4, octet) est celui de la classe 0 ; celle du TrainSim (classe 4) : la carte
VUES_HORNET = (0xE464, 3704 // 2, 2)


def convertir(d, carte_=None, vues=False):
    """Image 68000 (64 Ko) depuis un DGROUP petit-boutiste (et inversement : retourner deux fois
    les memes champs rend l'image de depart). vues : table des vues du Hornet convertie meme
    rendue (0x3f459 : le 68030 la laisse en place, dans son ordre)."""
    sortie = bytearray(d[:0x10000])
    if carte_ is None and d[0xBFF4] == 0 and (vues or d[0x2E10] + d[0x2E11] == 1):   # (Hornet
        # charge ; 2E10 = 1 : un mot, dans un ordre ou dans l'autre)
        a, n, t = VUES_HORNET
        for k in range(0x118, n):
            v = struct.unpack_from("<H", d, a + t * k)[0]
            struct.pack_into(">H", sortie, a + t * k, v)
    for a, n, t in (carte() if carte_ is None else carte_):
        f = {2: "H", 4: "I"}[t]
        for k in range(n):
            v = struct.unpack_from("<" + f, d, a + t * k)[0]
            struct.pack_into(">" + f, sortie, a + t * k, v)
    return bytes(sortie)


inverser = convertir


def tables(d):
    return convertir(d, TABLES)
