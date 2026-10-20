# Prototype du moteur du vol (2026-10-21)

But (FRAMEWORK.md, phase 2) : mesurer le pire ecran du vol avant d'ecrire le jeu, avec plusieurs
architectures, et choisir le moteur sur des chiffres. Budget : **40 ms par image** (25 img/s, un
pas par image : `docs/decisions.md` 2026-10-21), logique, instruments et son compris.

## La scene (`tools-py/make_proto.py`, `src/proto.s`)
- **Cockpit avant** du Hornet (`PCSHIP.V00`, bloc 0 : 320x200, 39 143 pixels opaques). Ses vitres
  occupent les **lignes 10 a 114** sur toute la largeur ; dans cette bande, 8 743 pixels opaques
  (montants, haut du tableau de bord) en 134 segments. Seule cette **bande de 320x105** change
  d'une image a l'autre : effacee, etoiles, vaisseaux, puis les parties opaques du cockpit
  par-dessus ; le reste du cockpit est pose une fois (les instruments animes ne sont pas encore
  dans le prototype).
- **6 vaisseaux** (`SHIP.V07`, `V04`, `V05`, `V06`, `V08`, `V15` ; 37 vues chacun, la vue change
  tous les 4 pas), mis a l'echelle au plus proche voisin, decoupes a la bande. Le vaisseau 0
  approche de l'echelle 0,3 a **2,2** (pas 125 : il remplit la vue, c'est le **pire pas**) ; les
  5 autres entre 0,25 et 0,75. 100 etoiles. Scenario de 250 pas (10 s) precalcule.
- Algorithme de mise a l'echelle **provisoire** (celui de l'original reste a trouver dans le code :
  le rendu de reference "identique au pixel pres" viendra apres) : ligne de l'image = acc >> 16
  (acc += inverse de l'echelle) ; segment [sx, sx+n[ -> [x + (sx-gx)*e, x + (sx+n-gx)*e[ ; pixels
  lus a l'index acc >> 16, boucle de 4 instructions (`add.w` / `addx.w` pour la partie entiere).
- Verification : `tools-py/proto_ref.py PAS capture.png [8|16]` refait le rendu en Python avec la
  meme arithmetique entiere et le compare a une capture de Hatari (`-DFIGE=n`) : **0 pixel
  different** pour les 3 moteurs aux pas 0, 60, 125, 190 (couleurs a la precision du mode). Un
  premier ecart (1 pixel en 16 bits) a revele un debordement d'adresse dans le trace des etoiles
  (y x 640 > 65535 avec `add.w`), corrige.

## Les trois moteurs
| moteur | ecran | dessin | sortie |
|---|---|---|---|
| `MOTEUR=8` | 8 bits, plans entrelaces | tampon chunky (1 octet = 1 pixel) | chunky -> plans de la bande (`c2p8.i` du kit) |
| `MOTEUR=16` | true color 16 bits (RGB565) | direct dans l'ecran (index -> couleur par une table de 256 mots) | - |
| `MOTEUR=816` | true color 16 bits | tampon chunky, comme `MOTEUR=8` | bande chunky -> 16 bits par la table |

## Mesures (Hatari 2.6.1, Falcon 16 MHz, ST-RAM seule ; `scripts/bench.sh PROTO8B.PRG` etc.)
ms par image ; moyenne sur les 250 pas du scenario, et pire pas (125) repete 100 fois.

| etape | 8 bits + plans | 16 bits direct | chunky + 16 bits |
|---|---|---|---|
| effacement de la bande | 4,5 | 8,9 | 4,4 |
| etoiles | 0,1 | 0,1 | 0,1 |
| vaisseaux (moyenne) | 5,9 | 7,7 | 6,0 |
| cockpit dans la bande | 3,4 | 4,3 | 3,5 |
| conversion de la bande | **66,4** (plans) | - | 16,0 (16 bits) |
| **rendu complet (moyenne)** | 80,5 | **21,2** | 28,6 |
| vaisseaux, pire pas | 8,9 | 12,0 | 9,1 |
| **rendu complet, pire pas** | **83,4** (12 img/s) | **25,4** (39 img/s) | **31,6** (31 img/s) |

- La conversion chunky -> plans est hors budget a elle seule (2 us par pixel sous Hatari ; le kit
  mesure 115 ms pour 288x200 avec `BANCMEM.PRG`) : **le 8 bits en plans est ecarte** pour le
  Falcon 16 MHz (12 img/s au pire).
- Le 16 bits direct est le plus rapide : il ecrit deux fois plus d'octets (effacement 8,9 ms contre
  4,5) mais n'a aucune conversion ; marge au pire pas : ~15 ms pour la logique, les instruments et
  le son.
- Le chunky + conversion 16 bits coute ~6 ms de plus au pire pas (la conversion, 16 ms, mange le
  gain du dessin en octets) ; marge ~8 ms. Interet : un **coeur de rendu commun** (dessin en index
  dans un tampon) pour toutes les machines : 16 bits sur Falcon, plans sur TT (pas de true color),
  et un tampon en memoire rapide sur CT60.

- Observe par le proprietaire (2026-10-21, `scripts/run.sh PROTO16.PRG`, Hatari) : fluide, sans
  defaut visible.

## Limites de la mesure (a confirmer sur vrai Falcon : `docs/tests-materiel.md` section P)
- **Hatari n'emule pas le vol de bus du Videl** : en true color 320x200 a 50 Hz, le Videl lit
  128 000 octets par trame (6,4 Mo/s) en ST-RAM, la ou le 68030 en ecrit/lit ~7,2 Mo/s (BANCMEM) :
  sur une vraie machine, chaque acces du processeur a la ST-RAM sera ralenti, peut-etre beaucoup.
  Les moteurs 16 bits (direct et 816) y perdent plus que le 8 bits (le Videl n'y lit que 64 000
  octets par trame). **C'est le test qui decide.**
- La vitesse du 68030 de Hatari (31,5 "MIPS" en calcul pur dans BANCMEM) est a confronter a la
  vraie machine.
- Pas encore dans le prototype : instruments animes (radar, jauges, ecrans), tirs, explosions,
  logique et IA, son (DSP : peu de charge sur le 68030).

## Recommandation

**Decision provisoire (2026-10-21) : true color 16 bits, dessin direct** (`docs/decisions.md`),
a revoir apres les tests P1-P5 sur vrai Falcon.

- **Falcon 16 MHz : true color 16 bits**, dessin direct (`MOTEUR=16`) si la vraie machine confirme
  la marge ; le code de dessin garde la variante chunky (`CHUNKY`, ecriture d'un pixel en macro)
  pour le TT (plans) et une eventuelle version CT60 en memoire rapide (`MOTEUR=816`).
- Si le vol de bus du Videl en 16 bits est trop lourd sur vrai Falcon : `MOTEUR=816` n'aide pas
  (meme ecran 16 bits) ; il faudrait alors un 8 bits sans conversion complete (dessin direct en
  plans, ou conversion des seules zones changees) : nouveau prototype.

## Fichiers
- `tools-py/make_proto.py` -> `build/data/proto.bin` / `proto.i` (donnees de la copie GOG :
  prototype jamais diffuse) ; `src/proto.s` ; `tools-py/proto_ref.py` (rendu de reference).
- Programmes : `PROTO8`, `PROTO16`, `PROTO816` (interactifs, Echap), `PROTO8B`, `PROTO16B`,
  `PROT816B` (mesures ; nom 8.3 : `PROTO816B` serait tronque en `PROTO816` par le GEMDOS !).
  `make PROTO_OPTS=-DFIGE=n -B build/tests/PROTO16.PRG` : capture figee du pas n.
