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
- Mise a l'echelle : d'abord provisoire (plus proche voisin, mesures ci-dessous), puis **celle de
  l'original** (section "Mise a l'echelle exacte").
- Verification : `tools-py/proto_ref.py PAS capture.png [8|16]` refait le rendu en Python avec la
  meme arithmetique entiere et le compare a une capture de Hatari (`-DFREEZE=n`) : **0 pixel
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

## Mise a l'echelle exacte de l'original (2026-10-21)
- `dessiner_vaisseau` reprend la regle de `SUPERTM.DRV` (sans rotation : `docs/analysis.md`,
  "Mise a l'echelle des images") : echelle 8.8 dans le scenario, accumulateur 8 bits de la
  fraction, `addx` pour le nombre de pixels a ecrire (0, 1 ou plusieurs), lignes de meme ; chemin
  rapide quand le segment tient dans l'ecran, sinon chaque pixel teste.
- **Verification de bout en bout, 0 pixel d'ecart** aux pas 0, 60, 125, 190, 240, pour les 3 moteurs :
  captures du 68030 = rendu de reference (`proto_ref.py`) = scene dont les vaisseaux sont dessines
  par le **code original** execute dans Unicorn (`tools-py/proto_orig.py`).
- Cout (Hatari, ms par image) : il lit tous les pixels de l'image comme l'original (l'echelle
  provisoire ne lisait que les pixels ecrits) :

| | 8 bits + plans | 16 bits direct | chunky + 16 bits |
|---|---|---|---|
| vaisseaux (moyenne) | 9,1 (5,9 avant) | 10,9 (7,7) | 9,1 (6,0) |
| vaisseaux, pire pas | 12,7 (8,9) | 14,9 (12,0) | 12,6 (9,1) |
| **rendu complet, pire pas** | 87,4 | **28,3** (25,4) | 35,3 |

  Le 16 bits direct reste sous le budget de 40 ms (marge ~12 ms).

### Optimisation essayee, abandonnee (2026-10-21)
- Idee : ne lire que les pixels ecrits. Table `table_col[k]` = colonne de l'image qui occupe la
  colonne d'ecran k (faite une fois par vaisseau, accumulateur 8 bits de l'original), puis chaque
  segment parcourt ses colonnes d'ecran (`move.w (a6)+,d0` / `move.b (a3,d0.w),...`) ; decoupe
  par l'intervalle, sans chemin lent. Rendu identique (48 captures, 3 moteurs, 0 ecart).
- Mesure (16 bits, ms par image, vaisseaux moyenne / pire pas) : version simple 10,9 / 14,9 ;
  **table pour toutes les echelles 14,5 / 22,3** (en agrandissement, une lecture de table et une
  conversion de couleur par pixel d'ecran au lieu d'une par pixel de l'image) ; **table en reduction
  seulement 13,0 / 16,9** (la table est lue en ST-RAM : la memoire limite, pas les instructions ;
  sa construction par vaisseau s'ajoute).
- Garde : la version simple, avec la couleur convertie seulement pour un pixel ecrit (10,8 / 14,8,
  gain negligeable). Au pire pas, le vaisseau agrandi ecrit ~28 000 pixels de 2 octets (55 Ko,
  ~7 ms au debit de la ST-RAM) : le cout restant est surtout du trafic memoire. Piste suivante, plus
  tard (profil du vrai jeu) : ne pas effacer la bande sous ce que les vaisseaux et le cockpit
  recouvrent de toute facon (effacement : 8,9 ms en 16 bits).

## Rotation des vaisseaux reduits sur le 68030 (2026-10-21)
- `src/echelle.i` : `rot_reduite`, la reduction tournee de `SUPERTM.DRV` (echelle < 1, tout angle
  hors 0/90/180/270, quatre miroirs, trace decoupe, indicateur garde d'un appel a l'autre), une
  routine generique pour les huit gestionnaires de l'original (table `ech_gest` : ils ne different
  que par des signes) ; sortie 8 bits (index) ou 16 bits (couleur par la palette).
- **Verification, 0 ecart** contre le modele `tools-py/wc/echelle.py` (lui-meme verifie contre le
  code original) : dans Hatari, `scripts/echelle_test.sh` (ECHT.PRG / ECHT16.PRG : 1 300 cas
  tires, 8 et 16 bits, decoupes pres des bords) ; sur l'hote, `tools-py/wc/echelle68.py` (la
  routine dans Unicorn : 10 000 cas en quelques secondes). Le test detecte des erreurs
  volontaires (rebouchage du coin oublie, comparaison non signee, compteur de sortie ignore : 7 a
  33 % des cas faux).
- Dans la scene (`PROT16R.PRG`, `-DROT=1` : les vaisseaux reduits prennent un angle de roulis
  variable, les agrandis restent droits ; capture du pas 51 correcte a l'oeil). Mesure
  (`scripts/bench.sh PROT16RB.PRG 6000`, Hatari, 16 bits, ms par image) :

| | sans rotation | rotation |
|---|---|---|
| vaisseaux (moyenne) | 10,7 | **33,6** |
| rendu complet (moyenne) | 24,2 | **46,9** |
| vaisseaux / rendu, pire pas (125) | 14,7 / 28,3 | 35,7 / 49,1 |
| vaisseaux / rendu, pas 51 (vaisseau 0 reduit a 0,98, tourne) | - | 34,7 / 48,1 |

  **Hors budget (40 ms)** en l'etat. Profil (instructions comptees dans Unicorn ; temps dans
  Hatari avec `-DECH_PROFIL=1`, qui saute les boucles de pixels) :
  - boucles de pixels : 66 % des instructions (11 400 pixels source parcourus par image, comme
    l'original qui lit tous les pixels des lignes tracees ; ~5 700 ecrits) mais **~10,6 ms**
    seulement : elles tiennent dans le cache d'instructions (1,9 cycle par instruction) ;
  - le reste (preparation des 321 segments par image, ~92 instructions chacun, et boucle des
    lignes de l'image, ~500 lignes) : 34 % des instructions mais **~19 ms** (6,7 cycles par
    instruction) : code en ligne droite lu en ST-RAM (le cache de 256 octets ne le garde pas) et
    variables en memoire.
  - Premiere passe : boucle de pixels sans saut dans le cas le plus frequent (aucune retenue),
    segment sans bord franchi traite comme sans decoupe : 35,5 -> 33,6 ms.
- **Reecriture en registres (2026-10-21)** : boucle des lignes de l'image et preparation des
  segments en registres (etat des lignes : d3 a d7, a0, a6 ; cos', sin', palette et pas fixes
  pour toute l'image dans d1, d2, a3 a a5, gardes par les boucles de pixels ; sauve par un seul
  `movem` quand un segment est trace), une version par gestionnaire et par signe de
  cos' - sin' (macro `ECH_RANGS`, 16 versions : signes et mode de l'indicateur fixes a
  l'assemblage, aucun test a l'execution) ; un segment entier dans le rectangle prend le trace
  simple meme si l'image deborde (`ech_dedans` : debut et fin calcules comme le trace decoupe,
  qui n'y franchirait aucun bord) ; le trace decoupe general reste pour les autres.
  Toujours 0 ecart (Hatari : 800 cas, 8 et 16 bits ; Unicorn : 11 000 cas ; le chemin rapide
  force a tort ecrit hors du rectangle : detecte). Mesure :

| | sans rotation | rotation, 1re version | **rotation, en registres** |
|---|---|---|---|
| vaisseaux (moyenne) | 10,7 | 33,6 | **22,6** |
| rendu complet (moyenne) | 24,2 | 46,9 | **36,1** |
| vaisseaux / rendu, pire pas (125) | 14,7 / 28,3 | 35,7 / 49,1 | 23,6 / 37,1 |
| vaisseaux / rendu, pas 51 | - | 34,7 / 48,1 | 24,5 / **38,0** |

  **Dans le budget de 40 ms**, avec peu de marge (2 ms au pas 51 ; logique, instruments et son
  pas encore comptes). Hors boucles de pixels (`-DECH_PROFIL=1`) : 23 -> 12,5 ms (dont ~4 ms
  pour le vaisseau 0 agrandi, sans rotation) ; instructions par image : 45 000 -> 31 000,
  presque toutes sur des registres. Les boucles de pixels (~10 ms) sont maintenant le gros du
  cout.
  - Essai : table des adresses de lignes d'ecran au lieu de `muls #640` : meme temps, retiree.
- **Essai abandonne (2026-10-21) : sauter d'une retenue a la suivante** dans les boucles de
  pixels, pour les vaisseaux lointains. Table de 128 Ko faite une fois (T[c][f] = pas avant la
  prochaine retenue depuis la fraction f, M[c][j] = j x c) ; a chaque evenement, k = min(T[cos'][fx],
  T[sin'][fy]), les k - 1 pixels sans retenue sautes d'un coup. Exact (0 ecart, saut force partout
  ou jamais ; erreur volontaire detectee : 55 % des cas faux), mais **pas plus rapide** :
  `scripts/echelle_mesure.sh` (us par image, Hatari, 150 cas par plage, table faite hors mesure) :

| echelles (8.8) | sans saut | saut, seuil 48 | saut, seuil 96 |
|---|---|---|---|
| 8 a 48 (lointains) | **470** | 540 | 601 |
| 48 a 128 | 1 633 | 1 603 | 1 710 |
| 128 a 256 | 4 631 | 4 560 | 4 560 |

  Scene du prototype : vaisseaux 22,7 ms sans saut, 23,1 (seuil 48), 24,3 (seuil 96). Pourquoi
  (instructions comptees dans Unicorn) : un vaisseau lointain ne coute deja que ~2 400
  instructions par image, dont la moitie dans la boucle des lignes de l'image (toutes les lignes
  et tous leurs segments sont parcourus, meme sautes) ; les boucles de pixels n'en font que
  ~1 100, le saut en economise ~300 mais ajoute des lectures de table dispersees en ST-RAM (hors
  cache), plus lentes que les instructions gagnees. Retire.
  - Version gardee (en registres), par plage : 438 / 1 531 / 4 446 us par image.
- **Essai abandonne : table des lignes de l'image** (premier segment de chaque ligne, pour ne plus
  parcourir les segments des lignes sautees ; un vaisseau lointain en parcourt ~90 pour rien sur
  103). Exact, mais lointains 438 -> 415 us seulement, moyens et proches 4 a 7 % plus lents (le
  saut par la table coute plus que de passer 1 ou 2 segments ; version hybride encore plus lente).
  Les mesures sont reproductibles a l'identique ; l'alignement des boucles sur 16 octets ne change
  rien.

## Rectangles sales (2026-10-21, `-DSALE=1`, `PROT16S` / `PROT16SB`)
- Avant : chaque image efface toute la bande (8,9 ms en 16 bits) puis repose tout le cockpit de la
  bande en convertissant chaque pixel (4,4 ms). Simulation sur le scenario : il suffit d'effacer
  43 % de la bande en moyenne (31 % au pas 51, 61 % au pas 125).
- Maintenant : chaque ecran garde les rectangles ou l'on a dessine des vaisseaux la derniere fois
  qu'il a servi (boite de l'original pour les vaisseaux tournes : `ech_boite`, qui contient tous
  les pixels ecrits, verifie sur 4 000 cas ; boite calculee pour les vaisseaux droits) ; on
  n'efface que les **vitres** de ces rectangles (`P_FENETRES` : vitres de chaque ligne), et l'on
  ne repose le cockpit, deja converti en RGB565 (`P_COCK16`), que dans les rectangles de l'image
  courante. Les rectangles qui se chevauchent sont fusionnes (boite englobante) : sans cela, au
  pas 125, les memes pixels etaient traites plusieurs fois (40,1 ms au lieu de 36,9). Les etoiles
  sous le cockpit opaque sont retirees des donnees (jamais visibles, mais plus recouvertes a chaque
  image) : 75 au lieu de 100.
- **Rendu identique** : `scripts/sale_verif.sh` rend les pas 0 a n a la suite dans les deux ecrans
  (`-DFREEZE=n -DSUITE=1`), avec et sans `SALE` : 0 pixel d'ecart aux pas 3, 51, 125, 200, 249.

| ms par image (Hatari, 16 bits, rotation) | avant | rectangles sales |
|---|---|---|
| rendu complet, moyenne | 35,9 | **30,9** |
| rendu complet, pire pas (125) | 36,9 | **33,9** |
| rendu complet, pas 51 | 37,8 | **32,0** |

  Marge sur 40 ms : ~9 ms en moyenne, 6 ms au pire. (Avec `SALE`, les lignes "effacement" et
  "cockpit" mesurees seules n'ont plus de sens : elles dependent des rectangles de l'etape
  d'avant ; seul le rendu complet compte.) Copie du cockpit par mots longs : sans effet.
- Dans le jeu : les etoiles bougent (rectangles d'un pixel, ou effacees a leur ancienne place), et
  les instruments ou tirs qui dessinent dans la bande devront noter leurs rectangles.

## SUPERTM complet sur le 68030 (2026-10-21)
- `src/echelle.i` (`ech_dessiner`, comme l'entree 0x15e9 de l'original) couvre maintenant tous les
  cas, au pixel pres : reduction tournee (`rot_reduite`) ; **agrandissement tourne**
  (`src/echelle_agr.i`, 16 bits : 8 gestionnaires par une table, 8 routines de trace par deux
  macros ; `src/echelle_dec.i` : les 8 traces decoupes, familles 41, 42, 5c, 5e, tete + trois
  phases + retour dans la routine simple, par "routine + 4") ; **angles 0, 90, 180, 270**
  (`src/echelle_droit.i`, 8 et 16 bits : tables d'intervalles par axe, miroirs, quart de tour,
  et le defaut de l'original a 90 degres agrandi qui ne trace pas les segments de 128 pixels et
  plus). En 8 bits, l'agrandissement tourne n'etait pas encore ecrit (`ech_manque`) : fait le 2026-10-24
  (voir plus bas).
- Verification, **0 ecart** : Unicorn (`tools-py/wc/echelle68.py`, plus de 40 000 cas : chaque
  famille decoupee seule, segments et colonnes ; angles droits en 8 et 16 bits ; 54 cas du defaut
  des 128 pixels) ; Hatari (`scripts/echelle_test.sh`, `S="2 1024 1"` : 1 600 cas). Erreurs
  volontaires detectees. Le 68030 a revele une inexactitude du **modele Python** : a x = -1,
  l'original ecrit a la fin de la ligne precedente (adresse lineaire), le modele ecrivait en
  (319, y) ; corrige (`echelle.py`), le modele reste a 0 ecart contre l'original.
- Rectangles sales : boite de l'original + 1 pixel (et toute la largeur au bord de l'ecran : ce
  pixel en x = -1) ; `scripts/sale_verif.sh` : 0 ecart.
- **Mesure** (Hatari, 16 bits, `-DROT=1` : tous les vaisseaux tournes, le vaisseau 0 agrandi
  compris) :

| ms par image | moyenne | pire pas (125 : vaisseau 0 a 2,2, tourne) | pas 51 |
|---|---|---|---|
| vaisseaux (avant : vaisseau 0 droit) | 22,6 | 23,6 | 24,5 |
| vaisseaux, tous tournes | 39,7 | **71,8** | 24,5 |
| rendu complet, rectangles sales | 49,2 | **79,7** | 32,3 |
| vaisseaux, angle 0 par `rot_droit` (`-DANGLE0=1`) | 20,7 | 26,4 | 18,3 |

  **Hors budget** quand un grand vaisseau agrandi et tourne remplit la vue. Profil (instructions
  dans Unicorn, pas 125) : ~194 000 instructions pour ce seul vaisseau, surtout dans la phase 2 du
  trace decoupe (segments entiers) : chaque ligne d'ecran n'ecrit que 2 ou 3 pixels mais paie une
  vingtaine d'instructions, dont trois compteurs en memoire (c559, c571, c56f). A 0 degre,
  `rot_droit` est deux fois plus lent que l'ancienne mise a l'echelle du prototype (tables relues
  a chaque ligne d'ecran, pas de chemin rapide).

### Optimisation guidee par le profileur de Hatari (2026-10-22)
- `scripts/profil.sh [PAS [N]]` : le pas PAS rendu sans fin (`-DPROFIL_PAS`), profil de Hatari
  (cycles et defauts du cache d'instructions par adresse). Lecon : **le cache d'instructions
  (256 octets) decide**. Au pas 125, 17 % des instructions ratent le cache, chaque defaut coutant
  une lecture en ST-RAM.
- Compteurs des phases decoupees et des routines simples (c559 / c558, c571, c56f) passes en
  registres (mots hauts de d5 a d7, utilises en octets seulement ; decompte `add.l #$10000`,
  "encore > 0" par le signe) : **sans effet** (73,4 ms au pire pas) ; garde (plus simple pour la
  suite).
- Le profileur montre la vraie cause : le pixel suivant de l'image (`bsr dc_suivs` / `rts`) sort
  la boucle du cache a chaque pixel source (deux defauts a chaque fois, 1,6 million). En ligne dans
  les phases (macro `DC_SUIV`) : **pire pas 79,4 -> 48,9 ms, moyenne 48,3 -> 41,0 ms** (rendu
  complet, rectangles sales), 0 ecart.
- `rot_droit` : deux chemins rapides essayes et retires (rendu identique) : ligne d'ecran
  construite une fois dans un tampon puis recopiee (30,7 ms au pire pas au lieu de 26,4 : le
  tampon est aussi en ST-RAM, chaque pixel ecrit deux fois) ; largeurs recalculees a
  l'accumulateur a chaque ligne comme `dessiner_vaisseau` (22,3 / 28,9 ms au lieu de 20,7 /
  26,4) : le cout est dans les acces memoire, pas dans le calcul.
- Etat (Hatari, 16 bits, tous les vaisseaux tournes) :

| ms par image | moyenne | pire pas (125) | pas 51 |
|---|---|---|---|
| vaisseaux | 31,1 | 39,9 | 24,4 |
| rendu complet | 44,5 | 53,2 | 37,7 |
| rendu complet, rectangles sales | **41,0** | **48,9** | 32,7 |

  Encore au-dessus de 40 ms au pire pas.
- **Sans le TOS a la VBL** (2026-10-22) : `-DSANS_DISQUETTE=1` (`flock` : le TOS saute la gestion
  de la disquette) et `-DVBL_NU=1` (VBL reduite aux compteurs $462 / $466, comme le jeu TOS coupe ;
  mesures seulement : le TOS ne change plus l'ecran) : **~0,5 ms de gain seulement** (rectangles
  sales : moyenne 41,0 -> 40,5 ms, pire pas 48,9 -> 48,3 ms). Les ~13 % de cycles vus dans la ROM
  du TOS etaient un artefact : le profil comptait le demarrage d'EmuTOS (qui interroge la
  disquette) ; `scripts/profil.sh` ne profile plus que les VBL 1000 a 2000. Les mesures du
  prototype representent donc bien le jeu. **Vraie marge : environ 0 en moyenne, 8 ms qui manquent
  au pire pas.**
- Profil corrige du pire pas (125, rectangles sales) : effacement des vitres dans les rectangles
  9 %, cockpit recopie 6,5 % (le grand vaisseau couvre presque toute la bande), puis les ecritures
  de pixels des vaisseaux et les tetes de segment.
- `tools-py/profil_symboles.py` (appele par `scripts/profil.sh`) : profil regroupe par routine
  (cycles, instructions, cycles par instruction, defauts du cache). Au pas 125 : phases de
  `dec_s5e` 28 % (1,5 cycle par instruction), mais les chemins par segment et par ligne
  (boucle des lignes de `rot_agrandie`, `dc_tete*`, `dc_registres`, `agr_avance`,
  `agr_segment`) font ~17 % a 9-13 cycles par instruction : du code dilue, hors cache.
- **Variables de l'agrandissement adressees par rapport a a5** (`NOM-ech_vars(a5)`, 4 octets au
  lieu de 6 par operande, ~570 operandes ; a5 = `ech_vars` dans ces chemins, rechargee apres
  chaque `bsr agr_segment` et a l'entree de `dc_registres_s` / `_c`) : code plus court, moins de
  defauts du cache. **Pire pas 48,3 -> 46,2 ms, moyenne 40,6 -> 39,9 ms** (rectangles sales,
  meme banc), PIRE_R 32,4 -> 32,7 ms ; 0 ecart (familles decoupees, echelle68, echelle_test,
  sale_verif). Pieges : vasm raccourcit un `bra.w` explicite (les entrees "routine + 4"
  d'AGR_SEG / AGR_COL sont codees `dc.w $6000,etiquette-*`) ; le Makefile ne suivait pas
  `echelle_agr.i`, `echelle_dec.i`, `echelle_droit.i` (`ECH_SRC`) : des bancs avaient tourne sur
  d'anciens binaires.
- **Effacement des vitres et recopie du cockpit (rectangles sales) : limites par la memoire.**
  Au pire pas, 10,3 % + 7,3 % des cycles, mais tout dans les ecritures en ST-RAM : `move.l
  d6,(a3)+` coute 8 cycles (4 par pixel). Boucles deroulees par 16 (saut calcule) : 46,2 ->
  46,0 ms, dans le bruit de l'alignement du code : retire. Seul levier : toucher moins de pixels.
  Modele Python (`echelle.py`, scenario du prototype), pas 125 : rectangles 19 766 pixels de
  vitres effaces et 5 584 de cockpit recopies (13 563 pixels ecrits par les vaisseaux) ; etendues
  exactes par ligne : 12 785 et 2 950 (~3 ms) ; enveloppe convexe des pixels ecrits : 14 814 et
  3 379. Mais l'enveloppe calculee depuis l'image source (tournee, mise a l'echelle) ne contient
  pas toujours les pixels de l'original : ecart de 1 a 4 pixels en general, jusqu'a 31 dans
  quelques cas (approximations et particularites des traces), sur les 250 pas x 6 vaisseaux.
  Suivre les pixels dans les traces couterait plus que le gain. **Abandonne** : les rectangles
  restent (boite de l'original + 1, sure).
- **Pixel suivant en registres** (toutes les familles : `DC_SUIV` des traces decoupes, `.su`
  d'`AGR_SEG` / `AGR_COL`) : `ea_n`, `ea_f55f` / `ea_f55e` et `ea_Sp` / `ea_Cp` etaient lus et
  modifies en memoire a chaque pixel source. Les phases ne se servent que des octets bas de d1 a
  d3 : mot haut de d2 = -n (decompte `add.l #$10000`), mot haut de d1 = f55x : partie entiere,
  mot haut de d3 = partie fractionnaire << 8 (`DC_PREP` dans `dc_registres_s` / `_c` et a la fin
  de l'initialisation d'`AGR_SEG` / `AGR_COL` ; la reprise "routine + 4" garde les registres).
  **Pire pas 46,2 -> 45,7 ms, moyenne 39,9 -> 39,3 ms** ; `dec_s5e` 27,6 -> 26,1 % des cycles ;
  0 ecart (familles decoupees, echelle68, echelle_test, sale_verif 3 / 51 / 125 / 200).
- **Preparation des traces decoupes en registres** (2026-10-22). Profil par instruction
  (`GARDE=fichier scripts/profil.sh`) : au pas 125, la preparation de chaque segment (tete
  `dc_tete*`, entrees, fins en x / y, `dc_registres`) coutait ~1 130 cycles (138 segments par
  image : ~9,8 ms). Executee une fois par segment, elle n'est jamais dans le cache
  d'instructions : ~7 cycles par mot long de code, le cout suit le nombre d'octets executes. La
  tete rangeait 13 variables que la suite relisait. Les 8 traces decoupes ont maintenant leur
  tete en ligne et leurs variables en registres pendant la preparation (a1 = X, a2 = Y, a3 =
  y567 / x565, a4 = dra, d5 = larg / haut, d6 / d7 = f4a6 / f4a7), dans l'ordre exact de
  l'original (memes ecritures de `dc_c56f` / `dc_c571` : `dec_s42` relit parfois celles du
  segment precedent) ; macros `DC_TETE42`, `DC_TETE5C`, `DC_PIX` (saut de pixels ou compteur),
  `DC_REGS` (registres des phases), `dc_reg_c` ; `dc_tete*`, `dc_droite`, `dc_registres*`
  retires. ~800 cycles par segment. **Pire pas 45,7 -> 41,8 ms, moyenne 39,3 -> 37,6 ms**, 0 ecart
  (8 familles x ~750 cas, echelle68 16 et 8 bits, echelle_test x 3, sale_verif 3 / 51 / 100 /
  125 / 150 / 200).
- Boucle des lignes de `rot_agrandie` en registres (r, lignes restantes, accx / accy, segment
  courant dans d4-d7 / a3, sauves par `movem` autour de chaque `bsr agr_segment` ;
  `agr_avance` en ligne) : 0 ecart mais **sans gain** (pire pas 41,8 -> 42,0 ms) : au pas 125,
  147 sauvegardes / restaurations de 5 registres par image coutent autant que les
  lectures-modifications en memoire evitees sur 102 lignes. Retire.
- **Etat** : moyenne 37,6 ms, pire pas 41,8 ms (Hatari, sans vol de bus par le Videl). Ce qui
  reste au pire pas : ecritures des pixels et effacement / cockpit (memoire), boucles de
  reduction des petits vaisseaux, ~800 cycles de preparation par segment decoupe.

## Limites de la mesure (a confirmer sur vrai Falcon : `docs/hardware-tests.md` section P)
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
  `make PROTO_OPTS=-DFREEZE=n -B build/tests/PROTO16.PRG` : capture figee du pas n.

## Agrandissement tourne en 8 bits (2026-10-24)
- Le rendu de reference du vol se fait en index (tampons chunky comme ceux du PC : vue 232 x 81,
  ecran 320 x 200), converti en true color pour l'affichage : l'agrandissement tourne
  (`echelle_agr.i`) et ses traces decoupes (`echelle_dec.i`) ecrivent maintenant aussi en 8 bits.
  En 8 bits, `a3` (palette) ne sert plus : il pointe l'octet `ea_col`, index du pixel courant ;
  les ecritures deviennent `move.b (a3),(a4)+` (macros `ECH_COUL6`, `ECH_ECRP`, `ECH_ECR`, pas en x
  par `ECH_BPP`, second ajout de x `ECH_X2`) : aucun registre a liberer dans les boucles.
- **0 ecart** : `echelle68.py` (Unicorn) 10 000 cas en 8 bits (echelles 2 a 2048, angles droits
  compris, 70 % pres d'un bord : traces decoupes), `echelle_test.sh` (Hatari) 800 agrandissements
  en 8 bits et 600 cas en 16 bits (pas de regression).

## Affichage du vol en 68030 : le vrai cockpit dans VOL.PRG (R3, 2026-10-24)
- **Code** : `src/pilotes.i` (pointeurs lointains et poignees, SUPERTM.DRV autour d'`echelle.i`,
  TM.DRV : images, rectangles, points, lignes, sauvegardes), `src/texte.i` (contextes, caracteres,
  printf, paragraphes), `src/cockpit.i` (vue, textes du TrainSim, verrouillage et marques de la
  cible, aiguillage `aff_crochet` des affichages appeles par la logique), `src/instruments.i`
  (jauges, voyants, vitesses, radar, ecrans de gauche et de droite), `src/depart.i` (tas,
  contextes du demarrage, chargement du cockpit `0x3f068`, cockpit a l'ecran `0x3ea73`, carte des
  octets du PC pour `pc_mot`), `src/afficher.i` (index -> true color). Sous `AFFICHAGE`,
  `mission.i` appelle les versions qui dessinent (`aff_3f068`, `aff_3ea73`).
- **Donnees** : `tools-py/wc/make_images.py` -> `build/data/images.bin` (66 blocs, ~800 Ko, tires
  des fichiers du joueur : images au format prepare d'`echelle.i`, polices, table de recoloriage
  des caracteres de TM.DRV, palette GAME.PAL, carte du DGROUP, trigonometrie de SUPERTM).
- **Verification** : `tools-py/wc/aff68.py [ADVERSAIRE [TOURS [GRAINE]]]` assemble tout le code du
  vol et de l'affichage en binaire brut, l'execute dans Unicorn depuis le meme etat que le monde
  du Falcon en Python (`monde.py`, verifie contre l'original) avec les memes entrees, et compare
  apres l'etape puis a chaque tour : DGROUP, ecran et vue en index, tas lointain, DAC. **0 ecart** :
  4 adversaires x 3 graines, 1 000 tours chacun (une partie finie au tour 532), ~15 s par partie.
  `-i FICHIER.png` : ecran du 68030 a la fin ; `GARDE=debut-fin` : ecritures dans le DGROUP (PC,
  routine). Erreurs trouvees ainsi : d0 detruit par `tx_desc`, fraction en mot long de la boite
  agrandie a 0 degre (`and.w` au lieu de `and.l`), champs de la carte qui debordaient sur des
  chaines (`64CE`, `9EB4`), pointeur `80E2` en deux mots du PC.
- **Affichage** : un seul ecran true color (le jeu dessine directement dans le VGA du PC) ; seules
  les lignes ecrites depuis l'image precedente sont comparees a une copie d'ombre et leurs mots
  longs changes convertis (palette du DAC en RGB565). Les primitives marquent les lignes ecrites
  (`pixel_adr`, `tm_image`, boite de `su_dessiner`, caracteres) ; la recopie de la vue (`0x53bb`,
  la plus chere) ne recopie que les lignes de la vue ecrites depuis, ou celles de l'ecran ecrites
  par autre chose (meme entree de la table des vues ; sinon tout).
- **Mesures** (Hatari, `scripts/bench.sh VOLB.PRG 3000` : 300 tours d'affilee, lancement
  compris, adversaire 0, commandes simulees ; ms par tour, budget 40 ms = 25 tours/s) :

  | etape | premiere version | lignes marquees | + recopie partielle | + caracteres |
  |---|---|---|---|---|
  | tour : logique et dessin en index | 34,9 | 33,9 | 32,4 | **31,5** |
  | dont recopie de la vue `0x53bb` | 7,1 | 6,1 | 3,9 | 4,1 |
  | dont textes du TrainSim `0x6bae` | 4,7 | 5,4 | 5,0 | 3,4 |
  | dont instruments `0x24bba` | 4,4 | 4,8 | 4,9 | 4,5 |
  | conversion en true color | 16,8 | 9,8 | 7,8 | **7,5** |
  | **total** | 51,7 | 43,7 | 40,1 | **39,0** |

  Profil en vol (`scripts/profil_vol.sh`, VBL 600-1100, apres le lancement) : 15 % d'attente de la
  VBL, conversion 12 %, recopie de la vue 9 %, caracteres 8 % ; logique du vol ~25 %.
- **Limite** : Hatari n'emule pas le vol de bus du Videl ; en true color 320x200 il lit 6,4 Mo/s en
  ST-RAM : la vraie machine sera plus lente (test V1, `docs/hardware-tests.md`). Pistes si le
  budget n'y tient pas : etendue en x des lignes marquees (conversion), cache des poignees
  (`poignee_adr`), et surtout un ecran 8 bits (le Videl lit deux fois moins ; les index du jeu
  sont deja ceux d'une palette de 256 couleurs, mais il faut des plans : conversion des seules
  lignes marquees).

## Ecran 8 bits pour VOL (2026-10-24, apres la mesure sur vrai Falcon)
- Vrai Falcon (V1) : **81 ms par tour en true color** (tour 66,9 + conversion 14,2), 2,1 fois
  Hatari : le Videl lit 128 000 octets par trame en true color et ralentit chaque acces du 68030
  a la ST-RAM. VOL passe en **8 bits en plans** (`ECRAN8`, defaut ; `-DECRAN16` : true color) :
  le Videl lit deux fois moins.
- `afficher.i` : dans les lignes marquees, chaque bloc de 32 pixels change (8 mots longs compares
  a l'ombre) est converti par `c2p8.i` (kit) au meme decalage (32 octets d'index = 2 groupes de
  16 pixels). Palette : celle du DAC donnee au TOS (`VsetRGB`, appliquee a la VBL, et aussi quand
  le TOS recopie sa palette apres `Setscreen`) ; plus de reconversion de tout l'ecran ; bord =
  couleur 0 du jeu (noire). Palette du bureau gardee (`VgetRGB`) et rendue a la sortie.
- Hatari : conversion 14,2 ms (au lieu de 7,8 en true color : le c2p est plus long que la table
  RGB565, et ne tient pas avec sa boucle dans le cache d'instructions de 256 octets ; derouler la
  comparaison : 18,3 ms, abandonne) ; total 44,7 ms contre 38,5. Hatari ne compte pas le vol de
  bus du Videl : c'est le vrai Falcon qui tranche (test V6 : `VOLB` 8 bits et `VOLB16` true color).
- **Mesure sur vrai Falcon (V6, 2026-10-24)** : 8 bits 63,2 + 21,6 = **84,8 ms** ; true color
  66,2 + 15,2 = **81,4 ms** (Hatari : 44,7 et 38,5). Le vol de bus du Videl ne coute que ~3 ms
  par tour ; le facteur 2,1 entre Hatari et le vrai Falcon vient du processeur et de la memoire
  (Hatari 2.6 trop optimiste sur le 68030 a 16 MHz : caches, etats d'attente de la ST-RAM).
  **Conclusion : l'ecran 8 bits n'aide pas ; le gain doit venir du code** (logique ~25 %, textes,
  recopie de la vue, instruments), en mesurant sur le vrai Falcon. Le true color reste le
  meilleur des deux ; VOL repasse en true color par defaut serait le choix logique.
- Retour au bureau : la palette par `VsetRGB` / `VgetRGB` (et une sequence de sortie changee)
  faisait planter la sortie sur le vrai Falcon ; refait comme Beast (palette ecrite dans les
  registres du Videl, sauvee et rendue directement ; sortie d'origine de `falcon.i`) : OK.
- **CT60 (68060), 2026-10-24** : ~16 ms de tour + ~12 ms de conversion (~28 ms), en 8 bits comme en
  true color. Choix : **true color par defaut** (`-DECRAN8` : 8 bits). Objectif : le 68060 comme
  reference haute (25 tours/s tenus), le 68030 a rendre acceptable.

## Optimisation du vol, lot 1 (2026-10-24, sous Hatari)
Profileur de Hatari (`scripts/profil_vol.sh`, `-DIMAGE_SUR=1`), exactitude gardee : `aff68.py`
(ecran en index, avec `SAUT=n`), `-DVERIF_TC` (image true color = ecran en index, 0 pixel faux ;
une erreur volontaire est bien vue), `vol68_test.sh`, `ia68_test.sh 1 23`.
- Recopie de la vue directe en true color (`su_recopier`, `aff_tc`) : chaque groupe de 4 pixels
  compare a l'ecran en index, ecrit (index et RGB565) s'il a change ; ces lignes ne passent plus
  par la conversion : conversion 7,3 -> 3,0 ms.
- Etendues ecrites par ligne de la vue (`vz_x0` / `vz_x1`, `marquer_zone`) au lieu de lignes
  entieres : la recopie ne relit que ce qui a ete ecrit (2,6 -> 1,5 ms de travail par tour), mais
  le marquage coute ~0,5 ms de plus ; une seule zone par image (`tm_image`, etendues de l'en-tete).
- `surface` gardee tant que le descripteur ne change pas (12 octets compares).
- `vol_fmul` / `vol_fdiv` par `mulu.l` / `divu.l` 64 bits sur 68030 / 68040 (`vol_rapide`, pas
  sur 68060) ; division de l'original gardee pour b = 0 et les quotients de plus de 32 bits ; 0
  ecart sur 200 000 cas (Unicorn, modele 68030) et `vol68_test.sh`. Sous Hatari : fdiv 0,59 ->
  0,37 ms ; fmul egal (Hatari compte peu les `mulu.w` ; le vrai 030 non).
- Hatari : tour dessine 38,8 -> ~33,5 ms ; tour sans image ~10 ms. Hatari est deja en mode exact
  (`--cpu-exact`, `--data-cache` : memes chiffres) ; sur le vrai Falcon la logique coute ~3 fois
  plus que sous Hatari (bus 16 bits de la ST-RAM, defauts du cache d'instructions) : seul le vrai
  Falcon dira le gain de ce lot.

## Optimisation du vol, lot 2 (2026-10-24, sous Hatari)
- Etendues ecrites par ligne de l'ecran aussi (`ec_x0` / `ec_x1`) : la conversion ne compare plus
  que ce qui a ete ecrit (par 4 pixels en true color, 32 en 8 bits) : 2,3 -> 0,76 ms de travail par
  tour.
- `tx_ctx` garde l'adresse de la police (meme pointeur lointain) ; descripteur lu en ligne.
- Logique (profil d'un vol presque sans images, `-DIMAGE_SUR=1000`) : 9,1 -> 8,0 ms par tour
  - `m_fmul`, `m_fdiv`, `m_scal` sans registres sauves sur 68030 / 68040 (`fm_r` : d0-d3) ;
  - `vol_facteur` : table des 65 536 quotients (`vol_facteurs_prets`, au lancement, par le code de
    l'arbre de l'original : meme resultat par construction ; 128 Ko) : 0,83 -> 0,51 ms.
- Profil du travail par tour dessine : 22,8 ms (debut du lot 1) -> ~20,4 ms.

## Optimisation du vol, lot 3 (2026-10-24) et limite de la mesure sous Hatari
- `m_long` saute dans `vol_longueur` sans registre a garder (table des facteurs : d0-d3 seuls) ;
  `m_norm` fait la normalisation par `vol_longueur` et trois `m_fdiv` sans registre a garder.
- Mesure : le profil varie de ~5 % d'un assemblage a l'autre sans changement du code mesure (le
  cache d'instructions de 256 octets du 68030, emule par Hatari : la place du code dans la memoire
  change ce qui y tient) ; des gains de cet ordre ne se voient plus sous Hatari. La suite (logique
  ~8 ms sous Hatari, ~3 fois plus sur le vrai 030 ; textes) demande une mesure sur le vrai Falcon.
- **Vrai Falcon apres les lots 1-3** : 030 62,0 ms par tour dessine (81,4 avant), 18,8 ms sans image ;
  CT60 18,0 et 3,6. Sur 030 : 25 tours/s tenus avec une image sur 3 (~8 images/s) ; CT60 : chaque tour
  dessine. Rapport vrai 030 / Hatari ~x2 (instruments, textes, recopie, objets, logique), x2,6 pour la
  conversion, **x5,7 pour les etoiles (0x8818)** : cible suivante.

## Optimisation du vol, lot 4 : les acces memoire (2026-10-24)
- Le vrai 030 paie ~15 cycles par mot de 16 bits transfere (bus de la ST-RAM, vol du Videl) et
  presque rien par instruction : `tools-py/wc/memprof68.py` (Unicorn, meme binaire qu'aff68) compte
  les mots par routine et par tour ; total 60 000 mots par tour dessine ~ 56 ms a 15 cycles, pour
  62 ms mesures sur la machine : bon predicteur.
- Remplissages par mots longs (`remplir_octets` : rectangles, effacements, lignes), copie des
  segments d'images par mots longs (sur place), table de hachage des affichages (`aff_hache`, une
  lecture au lieu du parcours d'`aff_table`), table directe des poignees (`poig_table`), glyphes
  compiles (`tx_glyphe` : seuls les points opaques, (colonne << 8 | couleur) en mots, ligne par
  ligne ; 4 jeux police / couleurs ; recherche sans sauvegarde de registres dans `tx_car`).
- 60 000 -> 53 700 mots par tour (caracteres 9 100 -> 5 200). Reste en tete : la recopie de la vue
  (8 500 : 1 280 groupes de 4 pixels compares par tour, 156 changes, surtout la ligne du score
  effacee et redessinee a l'identique a chaque tour), les caracteres, `tm_image`, le marquage.

## Optimisation du vol, lot 5 : la logique et les appels (2026-10-25)
- Ligne du score : essai de la sauter a la recopie quand elle est inchangee, abandonne (le temps
  du TrainSim change a chaque tour, le score souvent : elle n'est jamais inchangee).
- La logique tourne a chaque tour (25 par seconde), le dessin un tour sur 3 environ sur 030 : elle
  pese autant. `memprof68.py ... 1000` (tours sans image) : 17 055 mots par tour (~16 ms predits,
  18,8 mesures).
- `m_scal` : les trois produits ecrits sur place (macro `FM_SOMME`) ; `appel_affichage` saute au
  `crochet_rapide` (VOL : `aff_crochet_r`, qui ne sauve que ce qu'il touche ; affichage saute ou
  inconnu : une lecture de la table de hachage, marque `sautee` dans l'entree) ;
  `vol_longueur_r` (table des facteurs : produit ecrit sur place, valeurs intermediaires dans a1 et
  la pile, sans sauvegarde de registres ; aussi a l'entree de `vol_longueur`).
- Logique 17 055 -> 15 373 mots par tour ; tour dessine 60 000 (debut du lot 4) -> 52 400.

## Optimisation du vol, lot 6 (2026-10-25)
- Sites d'appel les plus frequents (Unicorn, adresse de retour) : `F_28434` (collisions : 35
  `v_copie` + 35 `v_moins` par tour) et la projection `F_28d7b` (21 + 14, 20 `v_repere`) : la
  difference de positions ecrite sur place ; `v_repere_r` (trois `FM_SOMME`, deux registres
  gardes au lieu de quatre).
- Logique 15 373 -> 13 784 mots par tour (17 055 au debut du lot 5) ; tour dessine 52 400 -> 50 640.
- Limite de memprof68 : il compte chaque acces comme un acces au bus ; le cache de donnees du 68030
  (256 octets) rend presque gratuites les relectures de petites variables et du haut de la pile :
  les gains sur ces acces-la sont surestimes.
- **Vrai Falcon apres les lots 4-6 (2026-10-25)** : 030 54,0 ms par tour dessine (62,0 avant, 81,4 au
  depart), 17,2 sans image (18,8) ; CT60 16,8 et 3,4. Sur 030 : 25 tours/s avec une image sur 2
  (~12 images/s). La logique ne gagne que 9 % sur la machine (memprof68 predisait 19 % : le cache
  de donnees absorbait deja une part des sauvegardes et des appels supprimes).

## Optimisation du vol, lot 7 : modele du cache, texte, images (2026-10-25)
- `memprof68.py` avec `CACHE=1` : cache de donnees du 68030 simule (256 octets, correspondance
  directe, un bit par mot long, ecriture immediate avec allocation : CACR $3111), moyenne sur 8
  placements relatifs du binaire, du DGROUP, de la pile et des tampons (`PLACEMENTS=n` : un conflit
  propre au placement du banc d'essai faisait varier le total de +-1 ms d'une version a l'autre).
  Cout = 12,4 cycles par mot + 4,9 par instruction, ajuste sur le vrai 030 (kit du 2026-10-25 00:43 :
  54,0 ms par tour dessine, 17,16 sans image) : les instructions pesent presque autant que les
  acces. Cout par affichage (crochet) et `SOUS=r1,r2` : cout des sous-routines, appels compris.
- Texte : ~2 700 cycles par caractere pour ~14 points ecrits. Marques des caracteres reunies
  (`txm_vider` : caracteres consecutifs de memes lignes en une zone, marquee avant tout changement de
  surface et avant `su_recopier` / `aff_convertir`) ; `s_genre` (ecran, vue ou autre, mis par
  `surface`) au lieu de comparer `s_base` ; dernier jeu de glyphes garde ; `tx_ctx`, `tx_haut`,
  `tx_desc` sur place ; points d'un glyphe : couleur copiee de la memoire a l'ecran (3 instructions
  par point au lieu de 5).
- `pixel_adr` marque les colonnes ecrites (avant : jusqu'au bout de la ligne, pour un point, une
  ligne ou un rectangle) ; `tm_sauver` et `tm_lire_point` ne marquent plus (lecture).
- `tm_image` : image entiere dans la decoupe (etendues ; `make_images.py` verifie que les segments y
  sont) : chemin sans decoupe, ~22 instructions par segment au lieu de ~35 ; p_x / p_y en registres.
- `vol_facteur` : normalisations par `bfffo` au lieu de boucles bit a bit ; `vz_effacer` : seulement
  les lignes marquees (`vz_ymin` / `vz_ymax`).
- Estime (memprof68, 8 placements) : tour dessine 54,0 -> ~48,9 ms ; aff68 0 ecart (4 adversaires,
  SAUT 1 et 3), VERIF_TC 0 (avec et sans images sautees), vol68_test 0.

## Optimisation du vol, lot 8 : logique, recopie, jauges (2026-10-25)
- Produits 24.8 (`FM_SOMME`, `fm_r`, `vol_fmul_r`) par `muls.l` 64 bits signe : signe x (|a| x |b|
  >> 8) de l'original = produit >> 8 tronque vers zero (+255 avant le decalage s'il est negatif) ;
  bits 8-39 par `move.b d3,d0` puis `ror.l #8,d0` : ~8 instructions au lieu de ~18. Divisions
  (`vol_fdiv_r`, `m_fdiv`) par `divs.l` 64 bits (troncature vers zero ; depassement : la division de
  l'original). Equivalence verifiee en Python (cas limites, 200 000 tirages) et dans Unicorn.
- **Defaut de portage trouve** (combat.i, blindage touche, `.d1`) : `moveq #0,d3` avant le second
  `bsr m_scal`, qui detruit d3 ; l'ancien `FM_SOMME` y laissait 0 par hasard pour les petits
  produits (le nouveau : -1 si le produit est negatif). Sur 68060 (`vol_scalaire`, sans
  `vol_rapide`) d3 etait deja quelconque : la CT60 pouvait toucher le mauvais cote du blindage.
  Corrige (d3 mis apres l'appel) ; balayage des autres cas (registre de travail ecrit avant un
  appel, lu apres) : aucun.
- Collisions (`F_28434`) : objets de type >= 8 cherches par `cmp.w #8,(a3)+` / `dbge` (2
  instructions par objet au lieu de 9) ; difference des positions et test de la boite (`F_8ee0`)
  dans les registres ; G_COLLISION et le rayon ($4170) ecrits avant `m_long` et a la sortie (derniere
  paire, comme l'original).
- `vol_longueur_r` : `vol_facteur` sur place (macro `FACTEUR_R`), 4 mots de pile de moins par appel.
- Recopie de la vue : groupes egaux en `cmpm.l` + `dbne` (2 instructions au lieu de 4), adresse true
  color calculee seulement pour un groupe change.
- `tm_image` decoupe : arret au premier segment sous la decoupe (segments par lignes croissantes).
- Jauges : `jg_image`, cache exact des deux images de chaque jauge (meme descripteur, position et
  image, et rien d'autre ecrit dans la decoupe depuis : `jg_salir` appele par `marquer_zone`,
  `pixel_adr` et `su_recopier`) : les 4 a 8 `tm_image` decoupes des jauges ne sont plus refaits tant
  que leur valeur ne change pas.
- Estime (memprof68, 8 placements) : tour dessine 48,9 -> 45,6 ms (54,0 mesures avant le lot 7),
  tour sans image 16,0 -> 13,6 ms (17,16 mesures). 0 ecart : aff68 (4 adversaires, SAUT 1 et 3),
  VERIF_TC (avec et sans images sautees), vol68_test, IAT toutes operations.

## Optimisation du vol, lot 9 (2026-10-25)
- `vol_hypot` : paires de bits de tete nulles de la racine sautees d'un coup (`bfffo`).
- `image_adr` : poignee d'images.bin lue sur place dans `poig_table` (sans `loin_adr` /
  `poignee_adr` ni pile) ; un cache de la derniere image essaye avant : 37 % de reussite seulement
  (55 % a 8 entrees), plus cher que le chemin direct, abandonne.
- `surface` : descripteur compare a sa copie par `cmpm.l` ; `jg_salir` : cases vides a y1 = -$8000,
  test de y d'abord.
- Profileur : `aff68.symboles` ne garde que les etiquettes (les constantes equ de meme valeur
  prenaient le nom de routines : O_ADC4, O_DROITE, SEG_DS... etaient la projection `F_28d7b` et
  `vol_facteur`).
- Estime : tour dessine 45,6 -> 44,9 ms, sans image 13,6 -> 13,5. 0 ecart (aff68 4 adversaires SAUT 1
  et 3, VERIF_TC, vol68_test, IAT).
- Reste en tete du tour dessine : logique 13, instruments 6,6, recopie de la vue 7,4, objets, ligne du
  score du TrainSim (3,7, plus la bande remplie apres chaque recopie, 1,4, et sa comparaison a la
  recopie) : la sauter exactement demande de comparer le texte caractere par caractere (le temps change
  a chaque tour), propre au TrainSim.

## Ligne du score du TrainSim : essai abandonne (2026-10-25)
- Idee : ne refaire que les caracteres changes. Ordre par image : bande remplie du fond (0x7A76, apres
  la recopie), objets effaces / dessines (0x8897, 0x8939, cible 0x23C9E), texte (0x6BAE), recopie.
  Remplissage differe tant que le releve du dernier texte est valide ; ecritures etrangeres dans la
  bande suivies (rectangles D, F : marquer_zone, pixel_adr, tx_car, avant d'ecrire ; anciens points
  effaces hors F) ; texte releve sans dessin, cases changees seules effacees point par point et
  redessinees. Exact (aff68 0 ecart sur 200 tours, en comparant la vue telle que l'original l'a).
- Mesure (memprof68, 8 placements) : 44,9 -> 48,9 ms par tour dessine. Le texte garde l'essentiel de
  son cout sans dessin (contexte, surface, glyphe : 4,2 ms au lieu de 5,0), le releve, la
  comparaison et l'effacement point par point coutent ~6 ms ; dans ce scenario, la cible et des
  debris passent sans cesse sur la bande (53 ecritures etrangeres en 100 tours). Gain maximal,
  surcout nul : ~1,7 ms. Abandonne (code garde hors du depot).

## Lot 10 (2026-10-25) et ligne du score
- `tm_image` : 60 % des segments n'ont qu'un point (etoiles, debris du decor : 165 par tour) ;
  raccourci dans les deux chemins (sans et avec decoupe). Estime 44,9 -> 44,7 ms par tour dessine ;
  aff68 0 ecart (adversaires 0, 2, 3), VERIF_TC 0.
- La ligne du score, sa bande et le contexte de ses textes (0x6BAE, 0x7A76, 0xD820) ne sont appeles
  que dans le TrainSim (`F_6bfa` / `F_6ca0`, `G_TRAINSIM`) : absents des missions de la campagne ;
  leur cout (~5 a 6 ms par image : texte 3,7, bande 1,4, comparaison a la recopie) ne concerne que le
  TrainSim, qui sert de banc de mesure. Piste si besoin (comme Beast en mode Performance) : afficher
  le score hors de la vue, dans une variante.

## Variante Performance : score du TrainSim hors de la vue (2026-10-25, `-DSCORE_ECRAN`)
- Comme Beast en mode Performance : la ligne "Score / Time / 1 UP" est ecrite sur l'ecran, sur le
  mur au-dessus du cadre de la vue, centree (decalage de 44 pixels ; bande a elle, x 50-270, y 3-14,
  couleur du fond de la vue, remplie une fois). A chaque image, seuls deux petits rectangles sont
  refaits : sous la fin changee du score et sous celle du temps (positions par la table des
  largeurs de la police), puis ces caracteres ecrits. Une autre ecriture dans la bande
  (`sc_salir` : marquer_zone, pixel_adr, su_recopier) la fait refaire entiere. Plus de bande ni de
  texte dans la vue (0x7A76 sans effet) ; contexte du texte laisse comme l'original le laisse.
- `VOLP.PRG`, `VOLAP.PRG` (AUTOTEST), `VOLBP.PRG` (BENCH). Estime (memprof68, `DEFS=SCORE_ECRAN`) :
  44,7 -> 40,2 ms par tour dessine. VERIF_TC 0 (avec et sans images sautees) ; captures
  `shots/volap*.png`. Version normale inchangee (aff68 0 ecart).

## Lot 11 (2026-10-25) : ou en est-on
- `F_2acf9` (duree de vie des objets) : types sans effet (cases vides comprises) ecartes par un
  masque de bits avant la cascade de comparaisons ; logique 13,4 -> 13,3 ms par tour.
- Recopie de la vue : la comparaison (2 instructions par groupe de 4 points, ~1 040 groupes par tour,
  dont ~440 pour la bande du score du TrainSim) en fait presque tout le cout ; le reste par segment
  est faible. Logique : plus de gros morceau (une douzaine de routines de 0,2 a 1,5 ms, deja
  allegees) ; gains restants de l'ordre du dixieme de ms chacun.
- Estime : tour dessine 44,6 ms (40,2 en variante Performance du TrainSim), sans image 13,3 ms.
  Mesure sur la machine a faire (kit : VOLB, VOLBP).
