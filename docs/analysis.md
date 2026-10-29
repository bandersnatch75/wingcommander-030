# Analyse de l'original : Wing Commander

Document vivant : tout ce qu'on apprend de l'original (formats, routines, cartes memoire,
valeurs). Une deduction faite sur le code statique seulement est notee **a confirmer** jusqu'a
ce qu'elle soit observee (emulateur de l'original, etat sauvegarde, test du proprietaire).

## Le jeu
Wing Commander, Origin Systems, 1990 (concepteur : Chris Roberts ; musique : George Sanger et
Dave Govett, a confirmer dans le manuel). Simulation de combat spatial : vaisseaux en sprites
pre-calcules (images sous plusieurs angles, mises a l'echelle selon la distance), fond d'etoiles,
cockpit en surimpression ; entre les missions, scenes fixes animees (bar, briefing, salle de
lancement) et conversations, campagne a embranchements selon les resultats.

## Versions existantes (a confirmer)
| version | annee | ecran | processeur | remarques |
|---|---|---|---|---|
| PC DOS (original) | 1990 | VGA 320x200, 256 couleurs (mode 13h) | x86 (286/386) | reference de fait ; AdLib / Roland MT-32 ; Secret Missions 1 et 2 en extensions |
| Amiga (ECS) | 1992 | 320x200, 32 couleurs | 68000 | portage lent, graphismes reduits |
| Amiga CD32 / AGA | 1994 | 256 couleurs (AGA) | 68020 | proche du PC ; musique sur pistes CD |
| SNES, Sega CD, FM Towns, Mac, 3DO (Kilrathi Saga) | 1992-1996 | | | non retenues |
| Atari ST | - | | | **aucune version officielle connue** |

## Choix de la version de reference
- **PC DOS** : graphismes et sons de reference (VGA 256 couleurs, 320x200 = exactement l'ecran
  8 bits du Falcon) ; mais code x86 : impossible de l'executer tel quel sur le 68030, la logique
  serait **reecrite** d'apres le desassemblage (x86 16 bits, probablement C compile + assembleur,
  a confirmer). Donnees : `GAMEDAT/*.VGA`, `*.Vnn`, `.PAL`... (formats a etudier ; des
  descriptions publiques existent dans la communaute, a verifier sur les fichiers).
- **Amiga CD32 / AGA** : code 68020, donc **executable sur le 68030** comme pour Tempest 2000
  (code d'origine a son adresse, materiel en bouchons) ; 256 couleurs ; mais version plus tardive,
  adaptee, et il faut d'abord extraire les fichiers du CD (piste 1, MODE1/2352).
- **Amiga ECS** : 68000, mais 32 couleurs et lente : moins interessante comme rendu de reference.
- **Decision (2026-10-20) : version PC de GOG**, fournie par le joueur (`docs/decisions.md`). Le
  CD32 reste une aide a l'analyse (meme moteur ? memes formats ? a verifier), jamais executee.

## Source
### PC DOS (GOG)
- Emplacement : `/Applications/Wing Commander.app/Contents/Resources/game` (paquet GOG
  `goggame-1207662643`), 27 Mo avec les PDF ; WC1 + Secret Missions 1 (`WC.EXE`) et Secret
  Missions 2 (`SM2.EXE`), lances par un menu DOSBox (`dosboxWC.conf`).
- `WC.EXE` : 304 976 octets, md5 `c1813884f96f0554d69e66477dd8eed9` ; voir "WC.EXE" plus bas
  (non compresse, Turbo C++ 1990, overlays VROOMM).
- `SM2.EXE` : 305 024 octets, md5 `0aa0828cce8db8481dd51aff1eb25b46`.
- `GAMEDAT/` : 85 fichiers : graphismes `*.VGA` (TITLE, COCKPIT, OBJECTS, PLANETS, PILOTANM,
  TALKING, RECROOM, BRIEFING, WINGMEN...), vaisseaux `SHIP.Vnn` / `SHIPTYPE.Vnn` / `PCSHIP.Vnn`,
  scenes `MIDGAME.Vnn`, campagne `CAMP.00n`, `MODULE.00n`, `BRIEFING.00n`, `CRUSADE.WLD`,
  palettes `GAME.PAL`, `CONVERT.PAL`, police `FONTS.FNT`, musique `MUSIC.MID` + pilotes `*.DRV`
  (`STRAX.DRV`, `SUPERTM.DRV`, `TM.DRV` : pilotes son, a identifier).
- DOSBox de GOG : `cycles=4000` (machine lente imposee) : indice que la vitesse du jeu depend du
  processeur (**a confirmer** : chercher une horloge (PIT, int 8) dans le code ; decide la
  conversion en ticks de 50 Hz).
- Copie dans `orig/gog` ; manifeste (91 fichiers hors PDF et configuration DOSBox, 7 812 380
  octets) : `data/gog_manifest.txt`. Tous les noms sont en 8.3 (copiables tels quels sur le Falcon).
- Manuel et cartes de reference en PDF (`manual.pdf`, `Ships Blueprints.pdf`...).

### Amiga CD32
- Emplacement : `~/Downloads/Dangerous Streets  Wing Commander (Europe) (EnFrDeIt)/` : piste 1
  donnees (MODE1/2352, 245 Mo), pistes 2-10 audio ; aussi une image `.chd`.
- Contenu non encore examine.

## Outils
- PC : DOSBox de GOG (dans le paquet) ; pas encore de desassembleur x86 dans le projet (capstone
  du venv sait le x86 16 bits).
- Amiga : FS-UAE installe (`scripts/amiga.sh` a adapter pour le CD32 : modele CD32, image .cue).

## WC.EXE (observe, 2026-10-20)
- **Pas de compression** : en-tete MZ normal (1 134 relocations, 0x120 paragraphes d'en-tete,
  entree en `0000:0000` = fichier `0x1200`, demarrage `c0` de Borland : `mov dx,DGROUP ; int 21h
  ah=30h`). Octets `FB 30 6A 72` en `0x1C` : signature de TLINK 3.0. Chaine "Turbo C++ -
  Copyright 1990 Borland Intl." : **Turbo C++ 1.0**, code C + assembleur.
- Image du programme : 134 080 octets (fichier `0x1200` - `0x20BC0`) ; puis **170 896 octets
  d'overlays VROOMM** (signature `FBOV` en `0x20BC0`, "Runtime overlay error") : le gros du jeu
  (combat compris, a confirmer) est en overlays charges a la demande.
- Adresses de l'image : `offset fname - 0x1200` ; appels lointains `9A off seg` avec des segments
  non relogees (base 0) : `seg:off` = fichier `seg*16 + off + 0x1200`. DGROUP = `0x1231` (vu dans un
  gestionnaire d'interruption). Desassemblage : `tools-py/wc/x86.py FILE DEBUT LONGUEUR`.
- "OriginFX Graphic System" / "OriginFX Sound System" : graphisme et son passent par des pilotes
  [quote of the game's text removed]
  disques, 37 entrees de 16 octets : nom 12 octets + 4 octets) ; `WINGCMDR.CFG` = "v a904 z"
  (configuration choisie a l'installation : video, son ?, a confirmer).

## Horloge et cadence (observe dans le code, 2026-10-20)
- **Base de temps : 60 Hz** par le PIT. Fonction `0927:009B` (fichier `0xa50b`) : regle le canal
  0 a la frequence passee en argument (diviseur = `0x1234DE` / f = 1 193 182 / f ; f <= 18 :
  diviseur 0 = 18,2 Hz du BIOS), diviseur garde en `[0x76C4]`, frequence en `[0x76C6]`.
- Appels : `0x3C` = **60 Hz** (fichier `0xc5aa`), ou `0x1E00` = 7 680 Hz = 60 x 128 quand
  `[0x772C] == 3` (`0xc5a5` : peripherique son qui veut une frequence haute, probablement le son
  numerique ; a confirmer). `0xe38d` : si le PIT est deja rapide, compte `f / 60` interruptions
  par periode (`cs:[0x20]`), sinon regle le PIT a `n x 60` Hz.
- Gestionnaire de l'int 8 du jeu : fichier `0xe6c4`. Chaine l'ancien vecteur, puis toutes les
  `cs:[0x20]` interruptions (donc a 60 Hz) : routines du pilote son (`cs:[0x14]`, `cs:[0x18]`
  tous les `cs:[0x28]` ticks), et **compteur 32 bits de ticks a 60 Hz en `DS:0x84B4`**.
- Second gestionnaire (musique, fichier `0xc129`, installe en `0xc5ef`) : fondus de volume
  (`[0x773C]`, `[0x773E]`, `[0x773A]`).
- Lecteurs du compteur `[0x84B4]` : commandes (`0xe7de`-`0xe838` : repetition des touches, delais
  `[0x84BC]`/`[0x84BE]` en ticks), conversion en secondes (`0xcd16` : division par 60), joystick
  (`0xce91`...), et dans les overlays (`0x219FF`, `0x33040`, `0x3744A`, `0x3852D`, `0x38C07`,
  `0x4A32F`) : evenements minutes des menus et scenes (delai `[0x84C0]`).
- Calibrage : `0x9f56` met le PIT au maximum (diviseur 0), mesure 9 fois une boucle (`0x9e9a`)
  et garde le maximum (`[0x76BC]`) : mesure de la vitesse du processeur ; **aucun appelant
  trouve** (ni appel lointain ou proche, ni pointeur) : apparemment inutilisee.
- Second compteur a 60 Hz, `[0x84B8]` (incremente par le meme gestionnaire), pour une petite API
  de minuterie : `0xee36` `attendre(n)` (remise a zero, attente active de n ticks), `0xee5e`
  `armer(n)` (`[0x84C4]` = n, remise a zero), `0xee52` `attendre_echeance()`, `0xe1b6` `echu()`
  (-1 si n ticks ecoules). Appels : `attendre(20)` en `0x614b` (effacement d'un message),
  `armer` en `0x695e` (pause), `0x7b16`/`0x7b30` et `echu` en `0x7b7d` (attente d'une touche ou
  d'un delai) ; **`attendre_echeance` n'est jamais appelee**.
- `[0x84C0]` = 20 ticks : delai du double clic (file d'evenements `0xe4da`) et des clignotements.
- Pas d'attente du retour de balayage VGA dans `WC.EXE` (le seul `3DAh` est celui du runtime
  Turbo C, copie en memoire texte sans "neige" CGA) ; les pilotes (`STRAX.DRV`) programment aussi
  le PIT : a voir.
- Conclusion : voir "Boucle du vol" : le vol avance d'un pas par image, sans horloge.

## Boucle du vol (2026-10-21, code statique : a confirmer en mesurant)
- Trouvee en remontant depuis les touches du vol ("GAME PAUSED" `0x62b8`, "MESSAGES SPEED IS NOW
  %d." `0x62ff`, chaines en DGROUP `0x221` / `0x244`) : fonction des touches `0x6347` (grand
  `switch`), appelee par la boucle **`0x6ec3`-`0x6eed`** (code resident, segment `03BE`) :

  ```
  faire :
      si lire_touches() (0x6347) == -1 : [0xAE] = 5 (sortie)
      sinon si [0xAE] == 0 :
          0x5515         (mise a jour : 03BE:07DE, 112A:0070/0043/0025, 06AC:0587)
          0x6ca0         (dessin : 10C8:01CE/01D8/01B5, pilote par [0x7A76], [0x7A5E]...)
          10C8:0219      (fichier 0x24bba : cockpit et instruments, une douzaine de mises a jour)
  tant que [0xAE] == 0
  ```
- **Aucune attente dans la boucle** : pas d'appel a `attendre`/`armer`/`attendre_echeance`, pas
  de lecture des compteurs `[0x84B4]`/`[0x84B8]` dans le chemin du vol, pas d'attente du balayage
  VGA, pas de lecture du PIT (le seul `in al,40h` est le calibrage), pas d'`int 1Ah` (le seul est
  la graine du runtime au demarrage), aucun usage de la mesure de vitesse.
- Les seuls usages du temps pendant le vol : phases d'animation de l'interface a 20 Hz (ticks / 3,
  modulo : `10C8` `0x219d1` (ticks / 3 mod 40), `115C` `0x32e7f` (ticks / 15 mod 2 : clignotement),
  `1185` `0x38517`, `122A` `0x4a2df`) et la duree des messages.
- **Donc : un pas de simulation par image, aussi vite que le processeur le permet** ; la vitesse
  du jeu depend de la machine. C'est pourquoi GOG fige DOSBox a `cycles=4000` (~ un PC de 1990).
  Coherent avec la reputation du jeu ("trop rapide" sur les machines plus recentes).
- **Consequence pour le portage** : il n'y a pas de cadence "officielle" a reprendre ; la
  reference est le nombre de pas par seconde de la machine de reference (DOSBox de GOG,
  `cycles=4000`), a **mesurer** (et il varie sans doute avec la charge : nombre de vaisseaux).
  Pistes : un pas tous les n ticks de 50 Hz (25 ou 16,7 pas/s) choisi d'apres la mesure, valeurs
  de l'original par pas reprises telles quelles ; ou, si la cadence mesuree n'est pas constante,
  une cadence fixe proche de la moyenne (decision a noter dans `docs/decisions.md`).
- **Confirme par la mesure (2026-10-21)** : combat du simulateur (salle de detente) enregistre
  dans le DOSBox de GOG a `cycles=4000` (`scripts/dosbox.sh 4000`, Ctrl+Option+F5 ;
  `emu/dosbox/capture/wc_000.avi`, 44 s, 3 093 trames a 70,09 Hz), lu par `tools-py/wc/zmbv.py`.
  - Le compteur "Time" du simulateur (en haut de l'ecran, chiffres en x 200-228, y 36-47) change
    autant de fois qu'il perd d'unites (2-10 s : 223 changements pour 2145 -> 1924 = -221 ;
    10-20 s : 232 / -225 ; 20-30 s : 237 / -235 ; 30-40 s : 208 / -206) : **il perd 1 a chaque
    tour de boucle du vol**, c'est un compteur de pas.
  - **Pas par seconde a 4000 cycles : 11 a 35, environ 23 en moyenne** (par seconde : 25 28 29
    23 30 31 27 25 30 28 21 25 22 18 18 19 18 27 29 35 29 24 27 26 27 25 23 19 17 20 27 28 26 26
    22 18 11 13 20 17 17 17 20 23) ; ecart entre deux pas : 2 a 4 trames de 70 Hz le plus souvent
    (1 : 16 fois, 2 : 323, 3 : 437, 4 : 191, 5 : 47, 6 : 13, 7-8 : 5). Un rythme qui varie avec
    la charge : ce n'est pas une horloge (60 ou 20 par seconde fixes).
  - L'image entiere change plus souvent (~32 fois par seconde) que le compteur : la recopie d'une
    image a l'ecran chevauche parfois deux trames de DOSBox (image dessinee en deux temps).
  - A 8000 cycles : **le jeu va nettement plus vite** (observe par le proprietaire en jouant,
    2026-10-21). Enregistrement `wc_001.avi` trop court pour une mesure (5 s, une seconde de combat :
    36 pas, puis la fin de partie).
- **Pour le portage** : cadence de reference ~23 pas/s, variable. Proposition : **un pas tous les
  2 ticks de 50 Hz = 25 pas/s fixes** (proche de la moyenne, regulier ; les valeurs par pas de
  l'original reprises telles quelles ; le jeu sera un peu plus rapide que la moyenne mesuree et plus
  regulier que l'original dans les melees). **Decide (2026-10-21) : 25 pas/s fixes** (`docs/decisions.md`).

## Overlays VROOMM (2026-10-21)
`tools-py/wc/overlays.py` (liste), `tools-py/wc/calls.py ADRESSE` (appelants : appels lointains,
y compris par les talons d'overlays).
- En-tete en `0x20BC0` : `FBOV`, taille 170 880, `0x11840`, 178 (segments).
- 40 overlays (162 Ko de code). Talon dans l'image (paragraphe commencant par `CD 3F`) : `+4`
  offset du code (32 bits), `+8` taille du code, `+A` taille des relocations, `+C` nombre de points
  d'entree ; points d'entree a `+0x20`, 5 octets (`CD 3F`, offset, `00`). Code de l'overlay :
  fichier = `0x20BC0 + 0x10 + offset` (verifie : les 40 commencent par `55 8B EC`). Un appel a une
  fonction d'overlay vise le talon : `9A (0x20 + 5 k) seg_talon`.
- Plus gros : `10C8` (fichier `0x215a0`, 14 253 octets, 120 entrees : cockpit et instruments du
  vol), `1135` (`0x2c8b0`, 13 963), `110B` (`0x26ad0`, 11 061), `112A` (`0x29800`, 10 739, appele
  par la mise a jour du vol).
- **Appels lointains dans le code d'un overlay** (2026-10-27) : `rel` octets apres le code, des mots
  = offsets des segments a reloger ; ces segments bruts (`0x8`, `0x10`, `0x460`...) sont des
  **selecteurs** : selecteur / 8 = indice dans la table des segments (en-tete FBOV : `+8` offset
  fichier de la table, `0x11840` ; `+C` 178 entrees de 8 octets, `+0` paragraphe dans l'image).
  Paragraphe d'un talon : appel de l'overlay par son point d'entree ; sinon racine
  (`0x1200 + 16 p + off`). Ex. `0x8:0x1f9d` -> `0x3be` -> `0x6d7d`. `overlays.py WC.EXE calls ADR` :
  les appels lointains resolus de l'overlay qui contient ADR.

## Conteneur des fichiers de donnees (observe, tous les fichiers de GAMEDAT, 2026-10-20)
`tools-py/wc/container.py` (resume, `-x` : extraction des blocs).
- `+0` : taille du fichier (32 bits petit-boutiste, = taille reelle : c'est le test de
  reconnaissance) ; `+4` : entrees de 32 bits = offset sur 24 bits + octet d'indicateurs ; la table
  s'arrete a l'offset de la premiere entree. Indicateurs : `01` = bloc compresse LZW, `02` = bloc
  brut, `FF` = entree vide (meme offset que la suivante).
- Fichiers concernes : `.VGA`, `.Vnn`, `.DRV`, `BRIEFING.00n`, `CAMP.00n`, `MODULE.00n`, `FONTS.FNT`,
  `MUSIC.MID` (41 blocs), `INTRO.DAT`, `INTRO1.DAT`, `WINGLDR.TIM`. Hors conteneur : `GAME.PAL`,
  `CONVERT.PAL`, `INSTALL.DAT`, `*.WLD`, `COMMUNIC.DAT`, `COMMSM2.DAT` (texte "My honor..."),
  `DISK.00n`.
- **LZW** (`tools-py/wc/lzw.py`) : celui d'Ultima VI (Origin) : 4 octets = taille decompressee,
  codes de 9 a 12 bits lus bit de poids faible d'abord, `0x100` = remise a zero, `0x101` = fin.
  Verifie : tous les blocs `01` donnent exactement la taille annoncee (les blocs de `STRAX.DRV`
  finissent juste avant le bloc suivant).
- Seuls les pilotes, le texte (BRIEFING, CAMP, MODULE), la police, la musique et le chargeur sont
  compresses ; les graphismes (`02`) sont bruts (deja codes en RLE).

## Images (observe, 2026-10-20)
`tools-py/wc/images.py FILE [sheet.png]` : ~1 700 images decodees, 0 erreur, planches
verifiees a l'oeil (vaisseaux, cockpit, explosions, titres).
- Un bloc `02` graphique = **collection** : taille (32 bits), table d'offsets 32 bits (jusqu'au
  premier offset), une image par offset.
- Image : 4 mots signes (etendue a droite, a gauche, en haut, en bas du point chaud), puis des
  lignes : cle 16 bits (`0` = fin ; longueur = cle >> 1 ; bit 0 = ligne RLE), x et y 16 bits signes
  relatifs au point chaud, puis les pixels : bruts (longueur octets) ou RLE (octet `b` : impair ->
  `b >> 1` fois l'octet suivant ; pair -> `b >> 1` octets litteraux). Pixels = index de palette ;
  hors des lignes = transparent.
- `SHIP.Vnn` (11 vaisseaux, 38 blocs) : **37 vues sous differents angles, une seule taille** (la
  mise a l'echelle selon la distance se fait au dessin : a trouver dans le code) + petites vues
  (radar, fiche). `SHIPTYPE.Vnn` : 40 images + un bloc de table de mots (`4a00 6400 7e00...` :
  offsets ? a etudier). `PCSHIP.Vnn` : vaisseaux du joueur (cockpits ?), bloc 6 non graphique.
- `COCKPIT.VGA` : cockpit, ecrans, explosions, logo ; bloc 8 non graphique. `TITLE.VGA` : titre,
  boutons, polices, et **animations par differences** (images partielles). `MIDGAME.Vnn` : blocs
  1, 2, 5 non graphiques (scripts d'animation ?).
- **Palette** : `GAME.PAL` = IFF ILBM de Deluxe Paint (BMHD 320x200 x 8 plans, CMAP de 256
  couleurs RVB 8 bits). Les ecrans qui ont leur propre palette (titre, scenes) : a trouver.
  `CONVERT.PAL` (256 octets) : table de correspondance de couleurs ? a etudier.
- Ecran : 320x200 en 256 couleurs, comme le mode 8 bits du Falcon : les index se gardent tels
  quels ; seul le codage change (chunky VGA -> plans entrelaces, ou true color : choix du moteur).

## Pilotes graphiques et mise a l'echelle des images (2026-10-21)
Outils : `tools-py/wc/supertm.py` (le code original de `SUPERTM.DRV` execute dans Unicorn, x86 16
bits, sur nos appels), `tools-py/wc/scale.py` (reimplementation, comparee a l'original sur des
cas tires au hasard : `scale.py GRAINE N`).

- **`TM.DRV`** : pilote graphique "OriginFX", 3 variantes (blocs 0, 1, 3 ; bloc 0 = VGA : il
  programme le DAC, 3C8h ; bloc 1 : sequenceur EGA). Table de 22 points d'entree en tete (mots) ;
  `WC.EXE` les recopie en pointeurs lointains (`0xf3f6` : `[0x80CE]`, `[0x80D2]`, puis
  `[0x7A3E]` ... `[0x7A86]`, `[0x7A9A]`). Identifies (bloc 0) : **6** `0xe86` = image sans echelle
  (format des images, decoupe ; `[0x7A4A]`, 221 appels), **7** / **8** = sauvegarde / restitution
  d'un bloc d'ecran, **14** `0x3a12` = ligne, **15** `0x1a37` = triangle plein, **16** `0x237f` =
  triangle ombre (Gouraud). Pas de mise a l'echelle dans `TM.DRV` ni dans `WC.EXE`.
- **`SUPERTM.DRV`** : moteur des images mises a l'echelle et tournees, 3 variantes (blocs 0, 1, 3 ;
  bloc 0 suppose VGA : ecritures chunky lineaires, **a confirmer** par le chargeur de `WC.EXE`) ;
  tables de sinus en `cs:0x10`... Entree principale du bloc 0 : **`0x15e9`**, convention C, retour
  lointain : `(desc, x, y, image (lointain : block collection), index, angle (degres), scale
  (0x100 = 1), drapeaux)`. `desc` (inside DS) : segment du buffer, table des lines (lue par SS:BP),
  decoupe x0, y0, x1, y1. Le rappel `cs:[0xC]` verrouille la ressource (pointeur -> pointeur).
- Aiguillage (`0x16c0`) : `di` = octant de l'angle (tables `cs:0x1d2` + `cs:0x33a` : 0, 2, 4, 6,
  48... par pas de 45 degres) XOR drapeaux ; echelle < 0x100 -> table `cs:0x4ac[di/2]`, sinon
  `[di/2 + 4]` ; echelle = 0x100 sans angle ni drapeau -> copie directe (`0x71be`). 8 gestionnaires
  par famille : les symetries du carre (drapeau 2 : miroir horizontal, 4 : quart de tour...), les
  angles intermediaires par cisaillement (sinus `cs:[0x10+angle]`, cosinus `cs:[0x6a+angle]` ;
  boucles x/y en `0x29af`...).
- **Sans rotation ni symetrie (angle 0, drapeaux 0) : regle exacte, verifiee sur 3 000 cas
  aleatoires (echelles 1/256 a 4, images de 6 fichiers, positions et decoupes quelconques) :
  0 pixel d'ecart avec l'original.** Avec s l'echelle (8.8), G et Ht les etendues gauche et haute
  de l'image :
  - X0 = x - ((G*s) >> 8), accx = (-(G*s)) & 0xff ; Y0 = y - ((Ht*s) >> 8), accy = (-(Ht*s)) & 0xff ;
  - la colonne c de l'image (0 = bord gauche) couvre les colonnes d'ecran
    X0 + [(c*s + accx) >> 8, ((c+1)*s + accx) >> 8[ : vide (sautee), un pixel, ou plusieurs ;
    la ligne r de meme avec Y0 et accy ; pixels transparents (hors des segments) non ecrits ;
  - reduction (`0x1723`, `0x7f8`, `0x1a4f`) : accumulateur 8 bits, un pixel ecrit a chaque
    retenue ; agrandissement (`0x3627`, `0xdea`, `0x3916`) : bh + retenue pixels par pixel, chaque
    ligne recopiee vers les suivantes : les deux reviennent a la regle ci-dessus.
  - Limite du pilote : longueurs de ligne comptees sur 8 bits (`mul dh` sur AL, compteurs `ah`,
    `bl`) : une image de 256 pixels de large ou plus est mal dessinee (cockpit de 320 px : jamais
    mis a l'echelle) ; les vaisseaux et objets font au plus 189 px.
- Drapeaux utilises par le jeu : 0x10 (miroir horizontal), 0x20 (vertical), 0x30 (les deux) :
  aiguillage `di` = octant XOR drapeaux -> gestionnaires 8 a 15 de la table `cs:0x4ac`.
- **Miroirs, quarts de tour, rotation (2026-10-21)** : `tools-py/wc/scale.py` (`draw(...)`,
  `python scale.py N` : verification par domaine contre le code original, cas aleatoires dont la
  moitie decoupes). **Complet (2026-10-21) : 0 ecart sur 45 000 cas** (`scale.py 5000` : 9
  domaines, dont tous angles, miroirs et echelles 2/256 a 4 pres des bords, etat compris) :
  - aiguillage : angle >= 180 -> angle - 180 et drapeaux ^ 0x30 (demi-tour = deux miroirs) ;
    `di` = cas d'angle (0 : 0 degre, 2 : 1-89, 4 : 90, 6 : 91-179) + 8 si s >= 0x100 + drapeaux
    (0x10 miroir horizontal, 0x20 vertical) ; |cos| et |sin| en octets (255 = 1), tables
    `cs:0x10` et `cs:0x6a` du pilote (lues dans le fichier du joueur) ;
  - **0 et 180 degres, miroirs** : par axe, depuis l'etendue opposee pour un miroir, trace depuis la
    borne (+1 en reduction, -1 en agrandissement : asymetrie de l'original) ;
  - **90 et 270 degres** : lignes de l'image -> colonnes d'ecran, colonnes -> lignes ; etendues et
    sens propres a chaque drapeau (combinaisons trouvees par recherche systematique, verifiees) ;
    agrandissement : fraction de depart non inversee et etendue + 1 en x (`0x11b5`) ; image hors
    du rectangle (`0x5860` vers le bas, `0x5a02` vers le haut) : le nombre de pixels restant d'un
    segment apres decoupe est teste comme un **octet signe** (`or ah,ah / jle`) : un segment de
    128 pixels ou plus n'est pas trace (seul son pixel coupe par le bord d'arrivee l'est, avec la
    valeur du premier pixel) : des colonnes manquent sur les grands vaisseaux (SHIP.V07, 130 a
    155 px) a 90 degres, a reproduire ;
  - **rotation 1-89 en reduction sans drapeau** (`0x1d55` ; `0x986`, `0x9f8`, `0x1f49`, `0x29a7`,
    `0x2a09`) : trace en avant par accumulateurs 8 bits : cos' = |cos|*s >> 8, sin' de meme ;
    coin haut-gauche tourne (produits tronques un a un) ; d'une ligne de l'image a la suivante, x
    recule a la retenue de `dl += sin'`, y avance a celle de `dh += cos'` (ligne sautee sans
    retenue) ; dans une ligne, le premier pixel est ecrit, puis un pixel par pas (x : retenue de
    cos', y : de sin') ; un pas secondaire de la ligne (comparaison **signee** des octets cos' et
    sin' : `cmp cl,ch / jl` : une particularite de l'original) choisit la routine qui bouche les
    trous (ecrit aussi le pixel precedent au coin d'un pas diagonal) ;
  - **etat garde d'un appel a l'autre** : cet indicateur (`cs:[0x4aa]`) n'est pas remis a zero
    avant la premiere ligne : la premiere ligne d'une rotation depend de la rotation precedente
    (a reproduire dans le jeu : une variable globale) ; image entierement hors de la decoupe :
    rejet par la boite englobante (arithmetique 8/16 bits de `0x986`), etat inchange.
  - **rotation en reduction, tous angles et miroirs** (quadrants 1-89 et 91-179, 4 drapeaux) :
    meme trace, sens (sx, sy) par gestionnaire ; trace decoupe exact (`0x1fe3`, `0x2a32`...) :
    saut par division a l'entree du rectangle, compteurs de sortie, rebouchage du coin d'entree
    (pas "le trace entier restreint au rectangle", qui differe d'un pixel dans des coins) ;
  - **rotation en agrandissement** (s >= 0x100, 16 gestionnaires : 4 preparations x 4 boucles,
    traces `0x411f`, `0x4298`, `0x5cc1`, `0x5e40`) : chaque pixel devient un parallelogramme de
    segments horizontaux (|cos| < |sin|) ou de colonnes ; transcription au niveau des registres
    (retenues, emprunts, sauts signes, reste de registre) ; image hors du rectangle : 8 traces
    decoupes (`tools-py/wc/enlarged_cut.py` : tetes `0x4424`, `0x4c0e`, `0x61f0`, `0x696c`,
    segments / colonnes) : entree par un bord le long de la ligne (saut d'un nombre entier de
    pas, puis des pixels de l'image couverts), phases bord d'entree / milieu / bord de sortie,
    retour a la routine non decoupee quand plus aucun bord n'est a craindre.
- **Pour le 68030** : ces modeles Python sont la specification ; le code du Falcon pourra suivre
  une autre organisation (tables, deroulage) tant que `scale.py` reste la reference au pixel
  pres (comparer ses sorties a celles du Falcon sur les memes tirages).

## Dessin des objets du vol (2026-10-21)
Code statique, verifie en partie (tables lues dans WC.EXE). Tableaux par objet (mots, indexes par
`bx = 2 i`, 61 objets `i = 0..0x3c`) dans DGROUP.

- **Rendu** (`0x6b06`, une fois tous les `[0xB2]` tours de boucle) : `110B:00BB` (projection,
  `0x28d7b`), ..., puis les objets : `0x8818` trie les objets visibles du plus loin au plus proche
  (profondeur `[bx-0x479E]`, liste en `0x42E8`) ; `0x8897` **efface chaque objet a son ancienne
  place** (rectangle rempli de la couleur de fond `[0x2E25]`, `SUPERTM` entree 1 `[0x7A8E]`) :
  pas d'effacement de toute la vue ; `0x8939` dessine (`SUPERTM` entree 0 `[0x7A8A]`, descripteur
  de la vue `0xA812`) avec x = `[bx-0x533C]` + `[0x3BE4]` (demi-largeur), y = `[bx-0x52BC]` +
  `[0x3BE6]`, image (lointain) `[2bx-0x38AC]`, vue `[bx-0x44FE]`, **angle `[bx-0x414E]`**, **echelle
  `[bx-0x470A]`**, drapeaux `[bx-0x4836]` ; types 2 et 4 : image sans echelle (`TM` entree 9).
- Table des points d'entree de `SUPERTM.DRV` dans DGROUP : `[0x7A8A]` entree 0 (`0x15e9`, 29
  appels), `[0x7A8E]` 1 (`0x1532`, remplissage d'un rectangle), `[0x7A92]` 2, `[0x7A96]`, `[0x7A9E]`
  (`0xf54c`).
- **Fonctions mathematiques** (residentes ; dans les overlays, un segment < 178*8 multiple de 8
  est un indice de la table des segments de VROOMM, fichier `0x11840` : `tools-py/wc/target.py`) :
  `0x70a0` min, `0x70b2` max (mots signes) ; `0x89ec` **fdiv(a, b) = (a * 256) / b** (32 bits,
  signes, tronque) ; `0x8a7a` **fmul(a, b) = (a * b) >> 8** (produit 64 bits, signes, tronque) ;
  `0x8e41` longueur d'un vecteur 3D (approximation par paires, a reproduire telle quelle) ;
  `0x8bcb` angle (arc tangente, degres) ; runtime : `0:3676` decalage a gauche 32 bits, `0:3697` a
  droite.
- **Projection** (`0x28d7b`, objets `i`) : coordonnees dans le repere de la camera (3 mots longs en
  `0xCE9A + 12 i` : vx, vy, vz, faites par `0x27cc0`) ; L = largeur de la vue `[0x3BE0]` :
  - x = fdiv(fmul((L/2) << 8, vx), vz) >> 8 ; y = fdiv(fmul((L/2) << 8, vy), vz) >> 8 (meme
    facteur : pixels carres) ;
  - D = longueur (24.8), R = rayon `[bx-0x3C50]` << 8 (si R >= D : D = R + 1) ; **echelle =
    max(min((fmul(fdiv((L/2) << 16, D - R), taille `[bx-0x392E]`) >> 8), 0x2000), 0)** ; echelle
    <= 4 : objet non dessine ; profondeur = D >> 8 ; objets trop loin (`[0xC42A]`) ou derriere :
    x = 0x8001 (non dessines). Types 3, 4, 11-13 : suite par la table `cs:0x2692` (110B).
- **Vue, angle, drapeaux d'un vaisseau** (`0x29246`, types 11 a 13) : deux angles du vaisseau vu
  de la camera (`0x27262`, degres) : elevation e et azimut a ; bande = e / 30 + 3 (arrondi a
  +-15 degres, 0..6), direction = (12 - a / 30) mod 12 (arrondie) ; **vue logique** (62) : bande 0
  -> 0, bandes 1-5 -> (bande - 1) * 12 + direction + 1, bande 6 -> 61 ; image = octet
  `[0x4174 + view]`, drapeaux = octet `[0x422E + view]` << 4 (3 jeux de 62 octets : +0x3E pour le
  type 11 ou la classe `[bx-0x4008]` = 0x1B, +0x7C pour la classe 0x15). Jeu 0 : images 0-36,
  directions 7-11 = images de 1-5 avec le drapeau 1 (**0x10 : miroir horizontal**) ; jeu 1
  (vaisseaux symetriques haut/bas) : drapeaux 2 et 3 (0x20, 0x30 : miroir vertical, les deux) ;
  jeu 2 : 16 images. **Angle (roulis) calcule pour chaque vaisseau a chaque image** (`0x273f4`,
  `0x8bcb`, 0..359, +-90 pour les poles) : **la rotation de SUPERTM sert en permanence**. Type 13
  (grands vaisseaux) : jeu d'images charge selon la vue (`[bx-0x4020]`).
- Ces tables sont des donnees du jeu : lues dans le `WC.EXE` du joueur, jamais recopiees.

### Modele du dessin de la vue (2026-10-24, R1 : 0 ecart)
`tools-py/wc/view.py`, verifie par `check_view.py` : a chaque appel de l'original dans le banc, le
modele part du DGROUP et du tampon de la vue a l'entree et rend le meme DGROUP (champs ecrits) et le
meme tampon au retour. **0 ecart sur 4 x 1000 pas** (4 adversaires, ~12 000 appels), pixels et
memoire.
- **Tampon de la vue** : descripteur `A812` = segment, table des lignes (DS), decoupe ; TrainSim :
  232 x 81 (decoupe 0, 0, 231, 80), lignes de 232 octets, hors de l'ecran VGA (recopie a l'ecran
  plus tard dans le tour). Fond `[2E25]` (191 ; change au choc).
- **Tri `0x8818`** : selection du plus profond (`[B862]`, non signe ; le premier en cas
  d'egalite) parmi les 64 objets non marques (marques : mots en `3C0F`, impair) ; arret a la
  profondeur 0 ; retenus : X `[ACC4]` != 0x7D00, type `[BD1A]` != 0, et type <= 4 ou echelle
  `[B8F6]` > 4 (signee). Liste en `42E8` (bx = 2 i), fin -1.
- **Dessin `0x8939`** : `[3C8F]` = objet courant ; EX `[BC0E]` = X + `[3BE4]`, EY `[BC8E]` = Y
  `[AD44]` + `[3BE6]` (gardes pour l'effacement) ; types 2 et 4 (objets lointains, poussiere) :
  image `[BB02]` du bloc `[9F46]` sans echelle (TM entree 6, `0xe86` : meme regle que SUPERTM a
  l'echelle 1) ; les autres : SUPERTM entree 0 (image `[C754 + 4 i]`, vue `[BB02]`, angle `[BEB2]`,
  echelle, drapeaux `[B7CA]`).
- **Effacement `0x8897`** (fin du tour, `0x6d76` ; sinon `[B4]` mis : toute la vue, TM entree 11
  `[7A5E]`, `0x192f`) : liste du dernier tri, objets a EX, EY : SUPERTM entree 1 (`0x1532`) =
  **boite englobante** du dessin (`0x708`, table `cs:0x4ec` : 0 et 90 degres en reduction
  `0x7f8` / `0x8be`, produits 8 bits ; en agrandissement `0xdea` / `0x11b5` ; rotations : les
  preparations du trace) decoupee et remplie du fond ; types 2 et 4 : TM entree 9 (`0x17cc`) =
  rectangle des etendues de l'image. `scale.box`, `erase`, `erase_tm` :
  `scale.check_erasures` (0 ecart, positions hors de la vue comprises).
- **Etat de la rotation** (`cs:[0x4aa]` de SUPERTM) : passe d'un dessin a l'autre, compare aussi.
- **Autres ecritures dans la vue** (cockpit, pour R2) : viseur (`0x2efa6` : TM entree 6, et entree
  8 = restitution d'un bloc), marques de la cible (`0x2ea1d` : lignes, TM entree 14), textes du
  TrainSim (`0xd8de` : TM entree 0, ~5 pixels par appel), bande du haut remplie du fond avant eux
  (`0x6ca0` : TM entree 17 `[7A76]`, (10, 10) a (`[A81A]`, 17)). Pilotes : entree k de TM.DRV =
  mot k + 1 de sa table (6 = `0xe86`, 9 = `0x17cc`, 11 = `0x192f`, 14 = `0x3a12`, 17 = `0x37f2`).

### Cockpit, textes et instruments (2026-10-24, R2 : 0 ecart)
Modeles : `tools-py/wc/cockpit.py` (vue, viseur, marques, textes du TrainSim, depart de l'etape),
`instruments.py` (0x24bba), `wctext.py` (polices, printf du jeu, paragraphes), `pilots.py` (entrees
de TM.DRV et SUPERTM.DRV sur la memoire du PC), `pc.py` (le premier Mo, descripteurs de tampons).
Verification : **`check_pc.py [-p] [-t] [-w] ADVERSAIRE STEP [SITE...]`** : a chaque morceau de
l'original (appel d'une fonction : de l'instruction d'appel a la suivante, ou fonction entiere), le
premier Mo est copie dans le modele ; au retour, DGROUP (hors pile et etat du pilote du son), ecran
VGA, palette (DAC), etat de la rotation de SUPERTM et tout octet ecrit par le modele doivent etre
ceux de l'original. `-p` : depuis la preparation de la mission (lancement, depart de l'etape), `-t`
: la souris vise l'adversaire et tire, `-w` : pause entre les vagues forcee. Sons (0xb343) et
fonctions hors modele (chargement d'un bloc 0x72db, memoire 0x10612 / 0x70c4, tampon de la vue
0xdc35 / 0xe101) : releves sur l'original et rejoues (`MemPC.boundary`) ; musique (0x7eeb) :
frontiere sans effet (seules les ecritures du modele sont alors comparees).
**0 ecart** : 4 adversaires x 600 pas (souris qui vise et tire), depart de l'etape, pauses.

- **Ordre d'une image** (0x6ca0) : rendu 0x6b06 (objets, puis **0x23c9e** : verrouillage d'un
  missile 0x234a7, marques de la cible des communications et de la cible, viseur, curseur de la
  souris avec son fond sauve) ; 0x221e2 (duree de la cible des communications) ; **0x6bfa** (TrainSim
  : "Score: ... Time: ... 1 UP" dans la vue, contexte 9EE6 ; pause : "Wave n complete. Bonus
  Points" en paragraphe centre) ; 0x23dcc ; **0x53bb** (vue recopiee a l'ecran par segments : la
  table des vues du cockpit donne la forme de la fenetre) ; **0x23de7** (fond du curseur rendu,
  marques effacees a la couleur du fond, curseur des messages) ; bande du haut de la vue remplie
  (0x6cd6, TM 17). Puis, a chaque tour de la boucle (0x6ee3), **0x24bba** : choix de la cible
  (0x240b1 : candidats 0x23f78, la plus proche des ennemies), pannes au hasard (0x2deda, 1 / 250),
  jauges (0x21636 : deux images, vide et pleine, decoupees par le descripteur A854 ; carburant,
  canons, boucliers et blindage), voyants (0x21d42, redessines au changement ; clignotants
  0x21ce6), radar (0x231de : couleur sous chaque point lue, TM 13, et rendue au tour suivant),
  vitesses (champs de texte 0x21889 : texte puis fond jusqu'a la fin du precedent), ecrans de gauche
  et de droite par modes (0x24a1f : mode 1 armes 0x225d3, mode 3 "AUTO TARGETTING" 0x25480 /
  0x2575d : cible, distance, silhouette en 4 parties et boucliers).
- **Depart de l'etape** (0x3ea73, vue 0) : ecran efface (2E16), image 0 du bloc 0 de PCSHIP.Vnn
  (classe + 0x11) a l'origine, couleurs des voyants et du fond de la vue (DAC, 0x3e9f7), quatre
  voyants fixes (bloc 4, 0x245c7), ecrans de gauche et de droite, radar, geometrie de la vue,
  tampon de la vue (232 x 81) alloue.
- **Textes** : contexte [80CC] (descripteur, x, y, police, couleurs 1 et 2, tampon, alignement) ;
  printf du jeu 0x10990 (%X %Y position, %F %B couleurs, %d %u %D %U %x %c %s %S, %P paragraphe ;
  0x109b2 : vers le tampon du contexte) ; caractere 0xd8f2 (TM entree 0 : copie directe si les
  couleurs du contexte sont celles de la police, sinon recoloriage par la table du pilote,
  0xFF transparent ; passage a la ligne avant x1) ; paragraphe 0xd5a9 (lignes coupees aux espaces,
  gauche / droite / centre ; justifie : hors modele).
- **Pilotes** (TM.DRV, entree k = mot k + 1 de sa table) : 0 caractere, 5 registre du DAC, 6 image
  sans echelle, 7 / 8 sauvegarde / restitution du rectangle d'une image, 9 effacement de ce
  rectangle, 11 decoupe remplie, 12 point, 13 lecture d'un point (0xFF00 + couleur, 0xFFFF
  dehors), 14 segment (horizontal, vertical, oblique non decoupe ; oblique decoupe : hors modele),
  17 rectangle plein, 18 cadre ; SUPERTM : 0 dessin, 1 effacement, 2 boite englobante, 3 recopie de
  la vue par segments.
- **Particularites reproduites** : `si` non initialise lu par 0x2deda (registre de 0x6e29 : [8501]
  avant la boucle) ; produits 16 bits (x^2 + y^2 du verrouillage) ; indices negatifs (cible -1) ;
  0x8b45 / 0x8ae9 hors de 0..359 lisent hors de la table ; marques de la cible en coins (un sixieme
  des cotes + 1) ou en cadre (verrouillage manuel 6641).
- Hors modele (rares, a faire au besoin) : modes 0, 2, 4 a 8 des ecrans, curseur des messages
  (0x24660), vues 1 a 7 ; (messages des ecrans, navigation, radio : faits, section "Points de
  navigation et radio").

## Banc de l'original (2026-10-22)
`tools-py/wc/bench.py` : **WC.EXE entier execute dans Unicorn** (x86 16 bits, mode reel), avec un
DOS et un BIOS minimaux ecrits en Python ; reference pour la reimplementation de la logique (et
image VGA de reference). Observe : intro, menus, bar, TrainSim et combat identiques a DOSBox
(compteurs, cible "Salthi", distance), deux passages du meme script -> etats identiques.
- **Chargement** : MZ, PSP en `0x0820` (image en `0x0830` : DGROUP = `0x1231 + 0x830 = 0x1A61`),
  environnement, tout le reste de la memoire au programme (le jeu en fait son tas par `4Ah` ;
  aucun `48h`), pas d'EMS ni de XMS ("No Expanded Memory Detected" : le jeu s'en passe).
- **Interruptions** : `int n` toujours par la table des vecteurs ; vecteurs initiaux vers
  `F000:4n` ou un point d'arret execute le service en Python, qu'on y arrive par `int` ou par un
  gestionnaire du jeu qui chaine l'ancien vecteur (le jeu detourne `int 21h`, `08h`, `09h`, `24h`,
  et VROOMM `3Fh`). Retour comme DOS (ip, cs depiles, drapeaux courants, IF de l'appelant).
- **Horloge** : 60 Hz (le jeu y regle le PIT), un tick toutes les 66 666 instructions (= DOSBox de
  GOG a 4000 cycles) ; interruptions materielles en attente comme le PIC, livrees des que IF = 1
  (le pilote de musique masque longtemps). Canal 0 du PIT lu en boucle par `STRAX.DRV` (attentes
  entre ecritures AdLib, `388h`/`389h` ignores) : compteur qui descend a chaque lecture.
- **Video** : mode 13h (A000:0000) ; DAC par `3C8h`/`3C7h`/`3C9h` (fondus : relecture par `3C7h`) ;
  **base du CRTC lue en 0040:0063** (attente du balayage sur `[0x63] + 6` = `3DAh` : a renseigner).
- **Clavier** : le jeu a son gestionnaire d'`int 9` (`111E:02C6` : lit `60h`, tient une table
  des touches, ne chaine pas le BIOS) ; le banc injecte appui puis relachement (code | 0x80).
- **Souris** (`int 33h`, fonctions 0, 3, 4) : le jeu lit la position (x de 0 a 639) et la replace
  a chaque image (`AX=4`) ; curseur du jeu en **DGROUP:84A4 / 84A6** (x, y en pixels) ; le banc
  vise par retroaction (`aim`) puis clique. Le TrainSim pilote a la souris (une lecture par pas).
- **Pas du vol** : point d'arret sur la mise a jour (fichier `0x5515`) : DGROUP sauve a chaque
  pas (`-p states.npz`, `tools-py/wc/state.py`). **Compteur Time du TrainSim : DGROUP:9D96**, -1 a
  chaque pas (confirme sur tous les pas : le point d'arret compte bien les pas) ; ~20 pas/s de
  jeu, comme DOSBox.
- **Parcours vers le combat** (`tools-py/wc/scripts/simulator.txt`, 2 370 ticks, ~8 s de calcul) :
  Echap x 3 (intro), clic "Start Vega Campaign" (170, 55) : **une nouvelle campagne commence au
  TrainSim** (explosion et "Game Over" scriptes, comme le dit le manuel), nom et indicatif au
  clavier, tableau des scores, Entree -> bar ; TrainSim a gauche (50, 120) ; "SELECT ENEMY" : Salthi
  en haut a gauche (72, 45), Dralthi en bas a gauche, Krant en haut a droite, Gratha en bas a
  droite. Combat : Time ~2 400 au depart.
- `WINGCMDR.CFG` de GOG ("v a904 z") : AdLib (musique "Full music will play").
- Champs decodes par `state.py` (a confirmer : champs du dessin, voir plus haut) : au pas 331,
  objet 1 classe 9 a une profondeur de 1 078 = "Range: 1078 m" du Salthi a l'ecran ; classe 59 :
  poussiere d'etoiles ? classe 55 : tirs ? Positions et vitesses dans le monde : a trouver
  (prochaine etape : la mise a jour `0x5515` et ses appels).

## Logique du vol : positions, orientations, vitesses (2026-10-22)
Trouve par le code (overlays 110B, 112A, 1135 ; `tools-py/wc/target.py` resout les appels
lointains) et confirme sur le banc (`bench.py -p`, `state.py`, TrainSim contre un Salthi). Outils :
`tools-py/wc/writers.py SCRIPT [N]` (quelles fonctions ecrivent position, vitesse, axes pendant
N pas ; overlays retrouves par comparaison approchee, leurs appels lointains etant reloges au
chargement), `tools-py/wc/step_calls.py SCRIPT [PROFONDEUR]` (arbre des appels d'un pas).

**Etat d'un objet** (DGROUP, objet i de 0 a 60 ; le joueur est l'objet 0) :
| champ | adresse | format |
|---|---|---|
| position (monde) | `A9C2 + 12 i` | 3 mots longs signes, 24.8 |
| vitesse | `CAE2 + 12 i` | 3 mots longs, 24.8, unites par pas |
| axe droite / haut / avant | `AEB6` / `B1B6` / `B4B6` + 12 i | 3 mots longs, longueur 256 (orthonormes) |
| vitesse de consigne | `B9F6 + 4 i` | mot long 24.8 (affichee x 10 : 20 -> "200") |
| tangage / lacet / roulis | `BF42` / `BD9A` / `D1AC` + 2 i | mots, degres par pas |
| type | `BD1A + 2 i` | 2 etoile, 4 poussiere, 5, 7, 8 (tirs, impacts ? a confirmer), 11, 12 vaisseaux |
| classe | `BFF8 + 2 i` | indice de la table des classes (joueur du TrainSim 0, Salthi 9) |
| etat du vol | `CA56 + 2 i` | -1 normal ; 1, 3, 5, 6, 9 : a etudier (ejection, explosion ?) |
| repere de la camera | `CE9A + 12 i` | 3 mots longs (projection, voir plus haut) |
- **Table des classes** : `DGROUP:49DC + 0x6F x ship_class` (111 octets par classe ; chargee depuis les
  fichiers du jeu, a confirmer lesquels) : `+0x1C` mot long = **acceleration** par pas (24.8) ;
  `+0x14` mot : utilise pour la vitesse d'ejection (a confirmer).
- **Calcul vectoriel** (110B) : `0x27038` c = b - a ; `0x26faa` c = a + b ; `0x2707f` vecteur x
  scalaire (fmul) ; `0x273f4` produit scalaire (somme des fmul : un axe de longueur 256 donne une
  composante 24.8) ; `0x2748e` produit vectoriel ; `0x2754f` normalisation (longueur 256) ;
  `0x8e41` longueur (approchee, a reproduire telle quelle) ; `0x8a7a` fmul, `0x89ec` fdiv.
  Sinus / cosinus en degres (`0x8b45` / `0x8ae9`, table de 91 mots en DGROUP:3C92, 256 = 1).
- **Rotations** : `0x27641` (paire haut / avant : **tangage**), `0x277cc` (droite / avant :
  **lacet**), `0x27957` (droite / haut : **roulis**), d'un angle en degres (cos / sin de la
  table) ; enveloppes `0x27d1f`, `0x27d50`, `0x27d81` (objet, angle), puis `0x27c33`
  (reorthonormalisation : droite = haut x avant, haut = avant x droite, normalisations).
- **Mise en repere de la camera** (`0x27cc0`) : vecteur relatif (`0x27038` : position objet -
  position camera), puis ses produits scalaires avec les trois axes de la camera.

**Un pas du vol** (`0x5515`) :
1. `0x55be` (residente) : entretien (tous les 32 pas, tous les 16 pas : a etudier) ;
2. `112A:0070` (`0x2acf9`) : a etudier (armes ? `0x2acd3` x 4) ;
3. **`112A:0043` (`0x2b06b`) : les objets** (apres `0x450da`, overlay 11E9) :
   - premiere passe, i = 0 a 60 : type 1 -> `0x434cf` ; type > 3 -> `0x2b67b` (types 5 a 12 :
     objets places par rapport a un autre : position = position de l'autre + axe avant x k) ;
     type >= 8 -> `0x2b89d` (a etudier) et **`0x2b155` : rotations** (tangage, lacet, roulis
     appliques si non nuls, chacun **ramene de 1 vers 0** apres usage, `0x28ca3`) ; puis, sauf
     objets 0-9 en etat 9 : objets 1 a 60 -> `0x2c0d0` (a etudier : IA ?) ; vaisseaux (0-9, type
     >= 11, sauf le joueur) -> `0x2ceb6` (pilote automatique / IA, overlay 1135) ; type 12 ->
     `0x2fd92` ;
   - seconde passe, i = 0 a 60, type > 3 : **`0x2b1e0` : vitesse puis position**, puis pour les
     types >= 12 `0x2fcbe` (recharges : boucliers, energie ? a confirmer) et `0x2fc93` ;
4. `112A:0025` (`0x2988d`) : a etudier (camera ? copies de vecteurs) ;
5. `0x8247` (residente) : a etudier (tirs ? utilise vecteurs et projection) ;
6. compteur de pas `[0xC0B8]` + 1.
- **`0x2b1e0`, vitesse d'un vaisseau** (types >= 11, etats < 5) : vitesse visee T = axe avant x
  consigne ; D = T - V, L = |D| ; si L > 0 : A = acceleration de la classe (`0x26bda` : + un tiers
  pour les objets 0-9 dont l'octet `DGROUP:D1A2 + i` depasse 8), au moins 0x500 si `0x44df8(i, 1)`
  (postcombustion ? a confirmer), doublee dans les etats 1 et 3 ; ponderee par l'alignement de D
  sur l'avant : A' = A x (cos + 2) / 2 (cos = D.avant / L en 8.8 : A / 2 en arriere, 1,5 A en
  avant) ; **V += D x min(A' / L, 1)** (`0x26db6`). Etats 5 / 6 : autres cas (a etudier).
  Puis, **pour tout objet de type > 3 : position += vitesse**. Le joueur (i = 0) garde le pas
  d'acceleration en `DGROUP:BB82` (affichage ? a confirmer).
- **Ordre confirme sur le banc** : l'etat sauve a l'entree du pas k+1 verifie position(k+1) -
  position(k) = vitesse(k+1) (vitesse mise a jour, puis ajoutee). Salthi : consigne 30 puis 30 ->
  37,6 -> 45,2 -> 48 (montee par l'IA), |vitesse| 30 -> 37,5 -> 41,9 -> 44,3 -> 47,3 -> 48 ; vitesse
  toujours le long de l'axe avant une fois atteinte. Tangage 12 (IA) : l'axe avant tourne de
  11,9 degres au pas suivant.
- **Joueur** : rotation par les memes vitesses (tangage, lacet, roulis), donnees par les
  commandes : voir "Commandes du joueur".
- Objets du TrainSim (un instantane) : 0 joueur (type 12, classe 0, vitesse 20 le long de
  l'avant), 1 Salthi (12, 9), 2 (11, 28 puis 5, 48), 10-13 type 8 classe 24 (vitesse 190 vers le
  joueur : tirs du Salthi ?), 14-15 type 7 classe 55 (suivent le joueur), au-dela : type 2 / 4
  (etoiles, poussieres).

### Modele du mouvement (2026-10-22) : `tools-py/wc/flight.py`, 0 ecart
Reference pour le 68030 : virgule fixe au bit pres, tables lues dans le `WC.EXE` du joueur
(donnees initiales du segment des donnees, fichier `0x13510` + adresse : identiques en cours de
partie). **Verification : `tools-py/wc/test_flight.py [N [STEP [GRAINE]]]`** (~15 s) : 1) les
fonctions originales appelees dans le banc (combat atteint, overlay 110B retrouve en memoire) sur
N tirages : fmul, fdiv, sinus, cosinus, longueur, produit vectoriel, normalisation, rotations,
reorthonormalisation, enveloppes tangage / lacet / roulis d'un objet ; 2) les pas reels du combat
(PAS pas, le joueur manoeuvre a la souris) : entree et retour de `0x2b155` (rotations) et
`0x2b1e0` (vitesse, position) pour chaque objet. **Resultat : 0 ecart** (2 000 tirages par
fonction ; 2 664 rotations dont 798 non nulles ; 7 456 mouvements dont 904 avec acceleration).
- **fmul** (`0x8a7a`) : valeurs absolues, produit 64 bits, `>> 8`, 32 bits gardes, signe remis
  (troncature vers 0). **fdiv** (`0x89ec`) : valeurs absolues, division longue de 32 tours (zeros
  de tete sautes) puis 8 tours ou le bit sortant du quotient n'entre pas dans le reste, signe remis.
- **Cosinus / sinus** : table de 91 cosinus (DGROUP:3C92, 256 = 1), quadrants par symetrie ;
  `0x8b45` cosinus, `0x8ae9` sinus ; angle negatif + 360.
- **Longueur** (`0x8e41`) : valeurs absolues ; plus grande composante M, puis hyp(hyp(M, b1),
  b2) (x max : z puis y ; y max : x puis z ; z max : x puis y) ; hyp(A, B) = (A x f) >> 8 (non
  signe), f = facteur de la table : rapport q = B / A en 8.8 par une division 16 bits apres mise a
  l'echelle (A et B ramenes sous 16 bits ; sinon B normalise a gauche jusqu'a 8 fois et A decale
  d'autant de moins), puis cle la plus proche dans un arbre binaire (racine : cle `[4060]`, liens
  du noeud 0x2A ; cles DGROUP:4008 + 2 n, liens gauche / droite 3F54 / 3F55 + 2 n, fin 0xFF ;
  facteur 40BC + 2 n ; A nul : `[416E]`).
- **Rotations** : tangage a' = a.cos - b.sin, b' = a.sin + b.cos (a = haut, b = avant ; roulis :
  a = droite, b = haut, meme code) ; lacet a' = a.cos + b.sin, b' = b.cos - a.sin (a = droite,
  b = avant) ; puis reorthonormalisation. Une vitesse de rotation nulle n'est pas appliquee par
  `0x2b155` (les enveloppes, elles, tournent et reorthonormalisent meme pour 0).
- **Acceleration des classes** (`+0x1C`) : joueur du TrainSim (classe 0) 819 (3,2 par pas), Salthi
  (9) 972, classe 28 : 1 433.
- Hors modele (35 appels sur 7 491) : vaisseaux en etat 1, 3, 5, 6 (ejection, explosion... : a
  etudier). Le roulis n'apparait pas dans ce combat (ni l'IA du Salthi ni la souris) : verifie
  seulement par les appels directs.

### Commandes du joueur (2026-10-22) : `flight.py`, 0 ecart
Trouvees avec le banc (ecritures des vitesses de rotation et de la consigne du joueur, chaine des
appels par BP) ; verifiees par `test_flight.py` sur des pas reels ou le joueur manoeuvre (souris au
hasard, bouton droit, touches du manche, Maj, vitesse, postcombustion) : 0 ecart (graines 2, 3, 4 :
jusqu'a 1 000 pas de combat ; manche au clavier ~300 appels dont ~150 avec Maj, souris avec et sans
bouton, consigne, postcombustion, rotations du joueur dont roulis).
- **Ordre** : la boucle du vol appelle `0x6347` (commandes) avant la mise a jour `0x5515` :
  `0x5aed` (file d'evenements : souris, clavier, joystick -> manche), `0x5a2e` (manche -> vitesses
  de rotation), puis aiguillage sur la touche enfoncee (`DGROUP:6609`, code du PC ; `660A` : celle
  du pas precedent ; Ctrl / Alt / Maj lus dans la table des touches du gestionnaire d'int 9,
  segment `08EE` : `+0x122 + code`).
- **Manche** : `DGROUP:C3AA` tangage, `C3AC` lacet, `C3AE` roulis, crans de -9 a 9.
  - Clavier (`0x5725`) : fleches haut / bas (tangage), gauche / droite (lacet), `.` / Suppr
    (roulis +), `,` / Inser (roulis -), pave 7 9 1 3 : diagonales (deux touches), pave 5 : manche
    au centre. Par pas, tant que la touche est enfoncee : sens oppose -> 0 ; Maj -> +-9 ; sous 9 :
    +1 ; a 9 : +1 si la touche precedente est relachee, sinon -1 (le manche oscille 8 / 9).
  - Souris (branche de `0x5aed`) : curseur relatif au centre de la vue (rectangle
    `DGROUP:A816..A81C`, x + 1) ; cran = rang du premier seuil depassant l'ecart (seuils x
    `DGROUP:00D1` : 10, 37, 52, 57, 62 ; y `00DD` : 5, 18, 27, 35, 38), +-8 a 4 pixels des bords,
    borne a +-8 ; sans bouton : lacet = cran x, tangage = cran y ; bouton (bit 4 de l'evenement) :
    roulis = cran x, et la consigne varie de -cran y / 2.
- **Vitesses de rotation** (`0x5a2e`) : maximums de la classe du joueur (`DGROUP:C242` ; table des
  classes `+0x20` lacet, `+0x22` tangage, `+0x24` roulis ; classe 0 du TrainSim : 8, 9, 8 ; Salthi
  14, 12, 22 = les "Maximum Yaw / Pitch / Roll" du manuel, en degres par pas) : tangage = max x
  manche / 8, lacet et roulis = -(max x manche) / 8 (produit tronque a 16 bits, division vers 0).
  Etat 8 : si `BB8E` = -1, sortie quand les trois maximums depassent les vitesses, sinon le manche
  freine (soustraction).
- **Consigne** : + / - (codes 0x0D / 0x0C ; avec Ctrl : autre reglage, `DGROUP:B2`) a chaque pas
  tant que la touche est enfoncee : `0x2fe2e(+-1)` -> `0x2d09b(0, +-256)` : consigne + delta,
  bornee par la vitesse maximale (`DGROUP:AE60 + 2 i` << 8 ; recalculee par `0x26b0d` : vitesse de
  la classe x (4 - octet `C3A0 + i`) / 4, 5 sans carburant) puis par 0 ; commande en panne
  (`0x222c0(0)` : tirage 0..15 < degats `D24C`^2) : delta - 2 et un son. Retour arriere :
  consigne = 0.
- **Postcombustion** : Tab (`0x2fe88`) s'il reste du carburant (`DGROUP:BE6C + 4 i`, mot long) :
  `0x2f80d(0, 8)` : si |vitesse| < 5 x vitesse de la classe (`+0x14`, + un tiers pour les objets
  0-9 dont l'octet D1A2 depasse 8) << 8, etat 1 (`0x4588f`) et minuteur `C68A` = 8 (Tab tenu :
  prolonge de 2 quand il reste 2 pas ou moins). En etat 1, `0x2b1e0` vise avant x ((vitesse de la
  classe x 2 + 40) << 8), acceleration doublee, -200 de carburant par pas ; minuteur a 0 : etat -1,
  la consigne reprend. Etat 3 : vitesse visee nulle, -140 (non rencontre). `0x26b7d` (carburant)
  teste une adresse constante au lieu de la valeur : la vitesse maximale n'y est jamais recalculee
  (a reproduire).

### Module d'entrees `0xcfc` et boucle du vol (2026-10-24, desassemble)
La boucle `0x6ec3` appelle a chaque tour `0x6347` (commandes : `0x5aed` puis `0x5a2e`, aiguillage
sur la touche), `0x5515` (pas), `0x6ca0` (rendu `0x6b06`, temps du TrainSim `0x6bfa`, pause entre
les vagues `C4`), puis le cockpit `0x24bba`. `0x5aed` lit le module d'entrees (segment `0CFC`,
en DGROUP `84A4..8510`) :
- **File d'evenements** de 16 octets (8 mots : classe, code, ecart y, temps (2 mots, compteur
  `84B4` du gestionnaire de l'horloge), boutons, x, y ; tete `84E0`, queue `84E2`, bornes
  `84E4..84E6`, nombre `84AE` ; file pleine : le plus ancien est perdu).
- **`0xcfc:0x7d0`** (drapeaux `0xff`, appele en tete de `0x5aed`) : vide la file, puis la refait
  depuis l'etat du moment : une classe 3 par touche enfoncee (table de l'int 9, segment `08EE`
  `+0x122 + code`, du code `0x7F` a 1 ; pas Ctrl `0x1D` ni Alt `0x38`, mais Maj oui) ; souris
  (`0xe5a1`, int 33h fonction 3, x / 2) : boutons changes -> classe 2 (appui) ou 1 (relachement),
  code 1 gauche, 2 droit, 3 milieu (la position est alors notee : pas de deplacement ce pas-ci),
  deplacement -> classe 13 (code = ecart x, ecart y) ; rappels du joystick (classe 6) ; puis
  retire le premier evenement (`0xd8e:0xa`) et le rend. File vide : seuls la classe (0) et x, y
  sont ecrits, les autres mots restent ceux du tampon (pile de `0x5aed`).
- **`0xd8d:0`** (`0xe456`, poste un evenement) : `0x5aed` y remet en fin de file l'evenement retire
  (classe, code, ecart y ; temps, boutons et position du moment). Boutons (`84DA | 84DE`) : bit 0 un
  bouton, bits 1-3 gauche, droit, milieu ; bit 4 double clic (appui moins de `[84C0]` = 20 tops
  apres le precedent, l'ecart y devient le code de l'appui precedent).
- **`0xcfc:0x795`** (etat de la commande n) : n si un evenement de la file est de classe n
  (octet bas), sinon 0. `0x5aed` demande 6, 13, 3 | 5, 2.
- **`0xb87:6`** (curseur replace, int 33h fonction 4) : la souris est mise au centre de la vue ; le
  deplacement apparait au pas suivant.
- Leurre du joueur (Entree, `0x6347`) : `0x2f67e(0)` -> `0x2f228` -> **`0x2244c`** (arme lancee
  au cockpit : `8D9E` type, `76D` image ((type + 0xE8) x 2 + 1, -1 sans cockpit), `8CC2` / `8CC4`
  position : point d'accroche `6452 + 4 x accroche` + `8DE6` / `8DE8`, `76E` = 3) -> `0x2c9c0`
  (retrait), `6632` = -1, **`0x24fad`** (choix de l'arme : la premiere du meme type, sinon la
  premiere qui n'est pas un canon ; avec un choix, la suivante ni canon ni du meme type ; octet +5
  de l'arme : 0 choisie, 1 l'ancienne ; puis `0x221a9` si l'ecran est en mode 1). `6626` = le
  leurre ; `[6643]` = 1 : camera sur le leurre (`0x2a1bd`, non modelise). Modeles : `ia.F_2244c`,
  `ia.F_24fad` (0 ecart, `check_ia.py -k`).

### Preparation d'une mission du TrainSim (2026-10-24, banc : en cours)
Pour que le Falcon construise lui-meme l'etat du premier pas (au lieu d'un etat capture), il faut
ce que l'original fait entre le choix de l'adversaire et le premier pas, et ce qu'il a fait avant.
- **Ecarts mesures** (banc, `scripts/simulator.txt`, DGROUP compare) : fichier WC.EXE -> programme
  charge : 37 zones (pointeurs de segment reloges, zone non initialisee `D6B0-FFFF`, pile) ;
  charge -> ecran du choix de l'adversaire : 8 779 octets (menus, campagne, et le vol scripte du
  debut de campagne : explosion et "Game Over") ; choix -> premier pas : 4 436 octets. Parmi les
  ~6 150 octets lus ou ecrits par la boucle du vol (modele, 40 etats x 40 tours) : 1 902 changes
  par les menus, 1 336 par la preparation de la mission ; aucun par le chargement.
- **Fichiers lus apres le clic** : `MODULE.000` (la mission : vagues et pilotes, `687C-95C3`),
  `COMMUNIC.DAT`, et des images (`OBJECTS`, `SHIPTYPE.V29` / `V00`, `PCSHIP.V04`, `COCKPIT`,
  `WINGMEN`) ; avant : `CAMP.000`, `BRIEFING.000`, autres `SHIPTYPE`.
- **Enchainement** (fonction des missions, segment `03BE`, `0x503b..0x5344` : analyse d'une liste
  de commandes en `DGROUP:89C6`, `0x17ad` = atoi) : TrainSim -> **`0x305c7(a, b)`** (preparation :
  `0x4a0:0x43`, `0x4f8:0x25`, `0x4f8:0x39` -> `9D88`, `5D57` = `5CE8`, **`0x30627`** (vagues :
  `0x2cacc` fiches, `0x314aa` placement, `0x307f9`...), `0x4f8:0x4d(ship_class C242, 4 without a)`), puis
  la boucle **`0x6e29([C0])`** : `B0` = 1, curseur, `0x3f6f7`, `0x30e9f(pilote)` (`[C0]` = -1 :
  pilote de la fiche `9560`), `0x2a1bd(0, 0)` (vues de la camera), `0x27bc4(0, 0x3E)`, `0xb87:6`
  (souris au centre), `C6` = `AE` = 0, puis les tours `0x6ec3`. Avant le premier tour compte,
  `0x6d7d` joue un pas (`0x5515`) et un rendu (`0x6b06`).
- Arbre des appels (`calls` de la trace) : ~110 fonctions sous la preparation, dont une part de
  bibliotheque (copies `0xabcc`, lecture de fichiers `0x72db` / `0x10612` / `0xa03d`) et
  d'affichage ; une vingtaine deja modelisees.
- **Le TrainSim ne passe pas par la fonction des missions** : sa fonction (overlay `11C4`,
  `0x419ee`) joue 4 etapes (`[3079]` = 0 a 3) ; chacune (`0x41adb`) : `3077` = 1, `0x6b9b` (temps),
  **`0x305c7(0, [3079])`**, **`0x3b4ee`** (lancement : bloc 1 du fichier 9, `AC` = 1, vue 0 imposee
  `0x2a1a4`, jusqu'a 40 pas `0x6d7d` = `0x5515` + rendu `0x6b06`, le nom de la mission
  grossissant : `0xc800 / size`, taille de 400 a 100 par pas de 10 ; une touche l'arrete),
  `0x221a9` (0, 1), puis la boucle **`0x6e29([307B])`** dont le debut joue `0x3f6f7`,
  **`0x30e9f(vague)`** (vaisseaux 1-9 liberes, `0x487be`, `0x30dfc`, vaisseaux de la vague
  `0x3166d`, etat des vagues suivantes, positions des points de navigation `0x22b25`, ailier
  `0x304a9`), `0x2a1bd(0, 0)` (deja la vue 0 : sans effet), `0x27bc4(0, 0x3E)`, curseur au centre.
  Etape gagnee : `[3079]` + 1 ; perdue : `AE` = 4.
- **Fichier des missions** (`0x3601a(a, b)`) : numero en `1E6E + 2 x [9D90]` (`0xF` : MODULE.000),
  nom dans la table des fichiers (`[8A54] + 16 n`) ; blocs 0 a 5 copies : fiche de la mission
  (`955C`, `0x18`, a l'indice `4a + b`), 16 vagues (`687C`, `0x4D` chacune, `64a + 16b`), `9156`
  (points de navigation : fiches de 0x40 octets, fin -1, `0x400`), 32 fiches de pilotes (`6E80`,
  `0x2A`), `959C` (`0x28`), `9574` (`0x28`, par serie).
- **Points de navigation** (`0x31c3e`) : table de 0x19 octets en `D256` (x, y de la carte =
  position / 100 / 256, type, indice, pointeurs, position), selectionnables en `C462`, nombre
  `BD18` ; le premier choisi par `0x229d5` (carte de navigation : hors modele pour l'instant).
- **Decor** (`0x2a893`, a chaque changement de vue) : objets `0x22-0x29` (classe `0x3B`) autour de
  la camera, au hasard ; `0x2A-0x30` (type 2) au loin dans une direction au hasard.
- **Poussiere d'espace** (`0x2a9a6`, a chaque image rendue) : sauve le point de reference de
  l'image precedente (`B856` <- `BE1A`), nouveau point = avant de la camera x 200 + sa vitesse x
  20 ; puis le premier objet de decor 0x22-0x30 sorti de l'ecran est replace (un seul par appel) :
  type 2 au loin du cote ou le joueur tourne, type 4 devant la camera (distance au hasard, plus
  loin quand elle avance), deux chances sur huit. Elle tire au hasard : partie de la logique.
- **Overlays, pour l'analyse** : dans le code d'un overlay, le segment d'un appel lointain est un
  indice dans la **table des segments** (image + `0x10640`, un mot par entree de 8 octets) :
  `0x478` -> talon `1135`, `0x438` -> `10F0`, `0x430` -> `10C8`... Le gestionnaire charge et
  **deplace** les overlays en cours de partie (adresses de retour corrigees dans la pile).
- **Champs lus par la boucle mais ecrits par des fonctions d'images ou de cockpit** (a fournir par
  le Falcon) : `0x3ea73` (vue : echelle `3BE0`, rectangle `A816..A81C`, decalages du cockpit
  `8DE6` / `8DE8`, secousse `9EFC`, rectangles `A868..A886`), `0x3f068` (cockpit de la classe :
  `0769..076C`, modes de l'ecran `BF32` / `BF3A`, `D1A0`), images des classes (mot long +0x67 :
  teste a zero et recopie par la logique ; `0x3f587`, `0x307f9`, `0x3e96f`).

### Premiere mission de la campagne (2026-10-25)
- **Parcours** (`tools-py/wc/scripts/campaign.txt`, banc) : comme le TrainSim jusqu'au bar, puis la
  chambree (porte du fond a droite, 295, 70), "Mission Hangar" (300, 50) : briefing de la mission 1
  du systeme Enyo (Halcyon, Spirit en ailiere, 3 points de navigation ; ~6 000 ticks), decollage
  (SCRAMBLE), vol (premier pas au tick 8 620 ; cockpit du Hornet, `PCSHIP.V00`).
- **Banc** : le gestionnaire d'overlays relit du code sur des zones deja traduites par Unicorn ;
  sans vider le cache de traduction apres chaque lecture de fichier (`ctl_remove_cache`), le
  decollage sautait dans le vide (pile corrompue en apparence). Un crochet pose en cours de route
  ne voit pas non plus le code deja traduit : `ctl_flush_tb()` apres la pose.
- **Enchainement** : la fonction des missions (`0x503b`) boucle sur **`0x40514`** (overlay 11BF) :
  ... `C242` = classe du joueur, **`0x305c7(C256, C255)`** (serie, mission : **1, 0** pour Enyo 1 ;
  le TrainSim est la serie 0 de `MODULE.000`, 16 series de 4 missions), **`0x3c0bb`** (lancement :
  musique, `9D58` = bloc 7 du fichier 1, `AC` = 1, vue 0 imposee, son, jusqu'a 25 pas `0x6d7d` avec
  le tube de lancement `0x3c000` ; une touche l'arrete), puis **`0x6e29(-1)`** (vague de la fiche du
  joueur) ; sa valeur rendue (fin de mission) aiguille la suite (`0x40609`).
- **Commandes du pas hors TrainSim** (`0x6347`, `3077` = 0) : table de saut (cs `0x3be`) pour les
  touches 1-9 (reponses de la radio), E (ejection), A (pilote automatique), S, H, C (radio), V, B,
  N (carte), M, F1-F9 (vues), F12 ; toutes rejoignent la partie commune (`0x67a6`) ; sans nouvel
  appui, rien.
- **Touches de la campagne** (detail, 2026-10-29) : 1-9 (2-10) `0x6607` : nouvel appui, ecran de droite
  en mode 4, vue 0 (`6624`), touche - 2 < `[AD8]` -> **`0x25ed8(touche - 2)`** ; C (0x2E) `0x647d` :
  message en cours (`0x221c4`) -> `0x26004` ; sinon ecran de droite pas en mode 4 -> `0x24c6d(1, 4)`,
  sinon `0x25a64` (menu ferme) ; S (0x1F, avec Ctrl) : son (`0x8418` / `0x8427` selon `654`) ; H
  (0x23) : `[662C]` (l'ailier) pas le porte-avions -> `0x267f7(0, 662C, 9)` ; V (0x2F, sans Ctrl) :
  `ADF` bascule, message `0x271` / `0x288` (`0x23ee1`, couleur 2E1A / 2E1C, 20) ; B (0x30) : l'ailier
  est le porte-avions (type `CDE2` = 8) et `0x45afa(0, 0x36b0)` -> `0x267f7(0, 662C, 7)` ; N (0x31) :
  `0x24c6d(1, 5)` (carte) ; M (0x32, sans Ctrl) : `0x62e7` ; F1-F7 (0x3B-0x41) : vues
  `0x2a1bd(0 / 2 / 1 / 3 / 4 / 0xE / 7, 0)` (F7 : s'il y a une cible `C284`), `C6` = 0 ; F8 (0x42) :
  `6643` bascule (message `0x29D` / `0x2AF`) ; F9 (0x43) : `0x5f6c`, `0x2a1a4(4, [6600])` ; F12
  (0x58) : `0x4843d`.
- **Radio (VID-COM, ecran de droite mode 4)** : pile des modes par ecran (`BF32 + 8 i + 2 [D1A0 + i]` ;
  `0x220c6(i, m)` empile, `0x220fc(i)` depile, `0x22048(i, m)` remplace la base). `0x24c6d(i, m)` :
  vue 0 ; panne (`0x222c0(3)`, ou `(4)` pour m = 4 : hasard(15) < niveau^2) -> message d'erreur
  `0x222fa(i, 0x17)` ; sinon son `0x5de` (`0x24c1c`), si le mode change : `0x24c3d` (modes empiles
  rendus), `0x221a9(i)`, m = 4 : **`0x25e36`**, sinon `0x22048(i, m)` ; `0x24a1f`. Etat du menu :
  `ADD` (0 rien, 1 destinataire, 2 message), `B03` destinataire, `AD8` options, `ADA` (0 : a redessiner),
  textes `[8EC8 + 2 k]`, valeurs `8E89 + k` (7 au plus), titre `[8E4A]` (texte `8E4C`), `ADE` silence
  radio. `0x25e36` (mode 4 neuf) : pas en mode 4 -> `0x25dfc` (pas de message en cours et un
  destinataire possible (`0x25aba` : ailier `662C` != -1, ou cible `C284` valide `0x451dd`) : mode 4
  empile, `ADD` = 1, options vides, `0x25dc4`) ; en mode 4 : ecran efface (`0x2211a(1)`), titre
  (`0x7597`, contexte 9F24, en (`9F4E`, `9F50`)), options "\n%d %s" (`0x10990`), image 0x19 de
  `[A822]` en (`9F4E` + 0x24, `9F50` + 0xA), `ADA` = 1. Chaque tour en mode 4 : `0x25f58` = `0x25dc4`
  (menu refait selon `ADD` : 1 `0x25aea`, 2 `0x25bdc` ; `ADA` = 0 -> `0x221a9(1)` : redessine). Ajout
  d'une option `0x25993(wctext, value)` (differente de la precedente a cette place -> `ADA` = 0) ;
  `0x259de(k)` : message k (textes `[AE9 + 2 k]` : 0 "Never mind...", 1 "Attack my target!", 2 "Help me
  out here", 3 "Return to base.", 4 "Die furball!", 5 "Slag off!", 6 "Bite it cat face.", 7 "Break and
  attack.", 8 "Keep formation!", 9 "Form on my wing.", 10 "Keep radio silence", 11 "Broadcast freely",
  12 "Request Landing"). `0x25aea` (destinataire ; titre "VID-COM SYSTEM\n\nSend message to?\n\n",
  "SELECT") : pas d'ailier -> la cible ; cible invalide ou = l'ailier -> l'ailier (`0x25ad6` : `B03`,
  `ADD` = 2) ; sinon l'ailier (son nom, 1), la cible ennemie de type 0xC ("ENEMY TARGET", 2) ou amie
  (porte-avions, ou `0x45afa`) (nom de sa classe `[49DC + 0x6F ship_class]`, 3), "Never mind" (0).
  `0x25bdc` (message ; titre "VID-COM SYSTEM\n\nTo: " + nom (pilote `[98CA + 2 p]` + 0xE, as `[ACF + 2
  p]`, ou ship_class), "CHOOSE") : a l'ailier : 7 (porte-avions et `0x45afa`), 8 (`6647` != -1) ou 9 (step
  le porte-avions), 10 / 11 (`ADE`) ; meme equipe que le joueur (`BE94`) : 12 (porte-avions, `C9C` =
  0), 1 (cible ennemie), 2 (`0x4646e(0)` < 50 et `0x45afa`) ; a l'ailier : 3 ; ennemi : 4, 5, 6 ;
  aucune -> menu ferme, sinon 0. `0x25ed8(n)` : son `0x5de` ; `ADD` 0 -> ferme ; 1 -> valeur 0 ferme, 1
  l'ailier, autre la cible, puis `0x25dc4` ; 2 -> ferme, **`0x267f7(0, B03, value)`**. Quirk : la
  touche n est acceptee jusqu'a n - 2 = `AD8` (une case vide : valeur -1 -> la cible).
- **Effet d'un message `0x267f7(emetteur, j, msg)`** (fait : `radio.py`, verifie contre l'original
  dans le banc) ; reponse `0x26678(j, aye)` = `0x24410(j, 0 aye / 1 non)` (texte 0 / 1 du parleur
  dans COMMUNIC.DAT) : 1 attaque ma cible : `0x42250` (rompt la formation) ; refus si la cible est j,
  de son equipe, ou j en ordre 5 (`AE4C`) ; sinon `0x46337(j, target, 6)` ; 2 aide-moi : `0x42250`,
  premier chasseur ennemi (etat `CA56` != 9, autre equipe) qui vise l'emetteur -> `0x46337(j, lui,
  6)`, aucun -> message 9 ; 3 retour a la base : selon le role `C94C` (`0x26787` : <= 5 aye, 6 step
  d'ennemi a 5 000 de j, 7 et 11 non, 8 ordre 8, 9 `0x463c0`, 10 pas d'ennemi a 10 000 du joueur)
  et `0x453a9(j)` -> `6645` = 0, oui ; sinon non (l'ailier rentre : `0x41ea8`, non modelise) ; 4-6
  insultes : reponse si `rand() x 100 / 0x8000` < 70 ou un as (pilote 9-12) (`0x24410(j, msg - 2)`),
  puis j attaque l'emetteur s'il ne le vise pas et n'est pas en ordre 5 ; 7 rompez et attaquez :
  `0x42250`, j en mode 8 -> `0x457a6(j, 9)`, oui (`6645` reste a 1 : le saut evite sa remise a 0) ;
  sinon non ; 8 gardez la formation : `0x42245` (`6645` = 0), engage (`0x26695` : role 10 et un
  ennemi derriere le joueur `0x4549b`, ou role 11 et un ami en vol `0x45299(0)`) -> `0x457d0(j, 9)`,
  non ; sinon `6647` = -150, oui ; 9 en formation : `0x42245`, engage -> non ; sinon `0x457a6(j, 8)`,
  `6647` = -150, oui ; 10 / 11 : `ADE` = 0, oui, puis `ADE` = (msg == 10) ; 12 demande d'appontage :
  `0x26470` (points de navigation, a faire), `0x266f9` -> `C9C` = 1, `0x24410(j, 8)`, sinon (j, 9).
- **Entretien** (`0x55be`, tous les 32 pas hors TrainSim) : `0x6e09` -> `0x6dd3` : premiere des 16
  vagues en attente (`+0x1e` = 1) dont le point (`+0x1f`) est a moins de `+0x2b` du joueur ->
  debut de la vague (`0x30e9f`). (`0x49196`, tous les 16 pas si `BFF6` : zones, non modelise.)
- **Ailiere** (equipe 0, ordre 4, `0x42466`) selon le mode tactique : -1 -> 8 ; 4, 6 combat ;
  **8 formation** (`0x422ac` : place dans la formation `0x44473` ; un ennemi qui vise le chef a
  moins de 12 000 -> compte `6647`, puis elle rompt (`0x42261` selon son pilote) ou le dit a la
  radio (message 3) ; un ennemi a moins de 16 000 : message 2 ; loin du chef (> 9 000) : le
  rejoindre, postcombustion si elle lui tourne le dos et va lentement) ; **9 virage** (`0x423f4`).
  **Ordre 3** (attaque du vaisseau designe, `0x42ee7`). Messages radio de la situation (`0x449d4`) :
  4 quand l'ailier devient agressif, 8 / 4 parfois quand le joueur faiblit.
- **Grands vaisseaux** (type 13, Tiger's Claw : classe 8) : decision `0x4334e` (sequenceur, puis
  l'ordre ; -1 : rien, sauf la classe 0x15) ; images (`0x294c0`) : quand l'image change (`BFE0`),
  pointeur pris dans le cache de la classe (`D94 + 0x94 k`) ou lu dans le fichier `0x16 + ship_class`.
- **Verification** (`check_ia.py -s tools-py/wc/scripts/campaign.txt 400`) : **400 pas sur 400
  identiques** (`0x5515` et toutes les fonctions modelisees, 0 ecart, aucune branche non
  modelisee) ; `-p -s` : la preparation, le lancement et le debut de la boucle
  (`mission.F_mission(1, 0)`) contre l'original, pile reellement utilisee exclue.
- Reste pour cette mission : pilote automatique, carte, radio (touches), combats (Dralthi) et
  vagues des points de navigation (images des escortes : 0x30afb), appontage, fin de mission.

### Points de navigation et radio (2026-10-26)
- **Arrivee** (`0x22bb7(n, force)`, depuis `0x22d4f` : a moins de 1 500, 6 000 pour un vaisseau de
  type 3 ou 4) : point choisi (`660D`) : message de l'ecran de droite **"Objective Reached"**
  (`0x8F6` ; deja visite, bit 1 de `D25E` : **"Already Visited"**, `0x8E6`), 4 clignotements,
  puis l'objectif suivant (`0x22ab4` : premier point de la liste `C462` ni a sauter ni visite ; au
  bout : `0x22a5f`, le suivant valable, trois tours de liste au plus ; ecran de droite a redessiner).
  Sauf si un vaisseau du groupe attend (`0x22b9c` : joueur en mode 1 (`AE4C`), ou un vaisseau en
  mode 10 dont le point `C8AE` n'est pas au-dela de `C684`) et que le point appartient a un autre
  groupe que `[D3E6]` : **"Wait for <classe>"** (`sprintf` dans `[779]`) ; type 1 (porte-avions)
  dont le vaisseau est en etat 1 : rien. Tout point d'un autre type que 1, pas choisi ou atteint :
  visite (bit 1) ; s'il n'etait pas visite et que son vaisseau est du groupe : message radio 6.
- **Messages des ecrans du cockpit** (fiches de 15 octets `8D20` gauche, `8D2F` droite : contexte,
  x, y, couleur, couleur affichee, clignotements, texte lointain) : `0x21b11` / `0x21b81` (en bas de
  l'ecran de droite, y = `[9F54]` - 6), `0x21bac` (s'il n'y est pas deja), `0x219d1` (redessine a
  chaque image ; couleur du fond `2E16` un tiers du temps : **horloge `84B4`** en ticks de 60 Hz,
  tiers de 40 ; un clignotement de moins a chaque retour a la couleur ; a 0 : efface), `0x21aa4`
  (retire = redessine dans la couleur du fond). L'horloge est tenue par l'interruption : sur le
  Falcon, 2,4 ticks par tour (VOL.PRG : tours x 12 / 5).
- **Radio** (`0x2498d` -> `0x26230(k, msg)`) : cible des communications `B04` = k ; parleur :
  pilote nomme (`D1A2 + k` -> `B06`), textes `B08` = `0x258c0` (pilote 0-7 ; 9-12 : - 1 dans
  l'equipe 1 ; aucun : 12 Confederation, 13 Kilrathi) ; texte : pointeur lointain
  `8ED6 + 0x2C B08 + 4 msg`, lu au debut de la mission dans **`COMMUNIC.DAT`** (`0x3118d` /
  `0x3107a` : 80 octets par texte, 11 par parleur ; parleurs des 32 fiches de pilote, `6EA0` - 5,
  puis 13 et 12 ; au-dela de 8 : drapeaux du pilote `0x44dc4`). Message `"name: wctext"` (nom :
  indicatif `[98CA + 2 p] + 0xE`, table `ACF` pour 9-12, sinon nom de la classe), codes remplaces
  (`0x26108` : `$C` indicatif du joueur `[C240] + 0xE`, `$N` / `$P` son nom, `$R` son grade, table
  `17BE` ; autre : rien), copie en `8DF8`, puis `0x23ee1` : message en `70A`, couleur `2E19`, duree
  `8D96` = (min(5, longueur / 2) + 5) x (`ADC` + 1) tours. Dans la vue (`0x235b0`, depuis
  `0x23c9e`) : cadre `[780 + 4 cockpit]` de (0x13F - 2 x) x 0x3C, coupe tous les (largeur / 6)
  caracteres apres le dernier espace (la place du retour a la ligne est calculee en avant du texte
  copie, comme l'original) ; contexte de texte et tampons **sur la pile de l'original**. Fin
  (`0x221e2` : duree a 0 -> `0x26004`) ; message efface par `0x2372e` (`0x23de7`). Visages (`AE0`
  et `ADF` = 0, memoire paginee) : non modelises ; le banc (sans EMS) a `AE0` = 0.
- **Fiches des pilotes** : au debut de la campagne, les 8 fiches de 0x26 octets (`TANAKA` /
  `SPIRIT`...) sont recopiees du DGROUP du fichier (`180C`) en `9912`, adresses en `98CA` ; le
  joueur en `9A42` (`[C240]`) : nom, indicatif (+0xE), grade (+0x1E), donnes par le joueur a la fin
  du premier simulateur de vol (valeurs par defaut de l'original : Blair / Maverick).
- **Verification** : `check_pc.py -n -r -s campaign.txt 600` (joueur place au point choisi tous les
  100 pas, message radio force tous les 60) : tous les sites 0 ecart, aucune branche non
  modelisee ; l'horloge `84B4` changee pendant un site est rejouee avec chacune de ses valeurs ;
  table des touches (`79B9 + code`) ecrite par l'interruption du clavier : hors comparaison.
  Le modele range les variables locales de l'original dans `FC00` (contexte, cadre, textes) : les
  pointeurs `80CC` / `80E2` vers la pile de l'original sont acceptes.
- **Limites** : un message plus long que l'ecran (`"Wait for Tiger's Claw"`) fait defiler le texte
  (`0xd996`, non modelise).

### Briefing (2026-10-26)
- **`BRIEFING.000`** : bloc 4 x serie + numero (Enyo 1 : bloc 4) ; en tete, 10 decalages (mots
  longs) : repliques et textes du briefing, du debriefing, puis des conversations du bar (Shotglass,
  Angel, Paladin). Replique de 13 octets : scene (0 titre, 1-5 salle et plan, 20 commandant, 21
  ailier, 29 joueur ; 254 : fin), parleur (couleur), un octet (?), duree, puis les decalages du nom
  (vide), du texte, de la phonetique (levres : "wevgotalotofwerk...") et de l'animation du visage
  ("RA45,81,01,...").
- **Sous-titre** (mesure dans le banc, 24 repliques sur 24 au pixel pres : `check_briefing.py`) :
  police 0 de FONTS.FNT, paragraphe centre (alignement 2) en y = 160 sur toute la largeur (0-319),
  couleur du parleur dans la table **`2E34`** (mots : 0 -> 37, 1 -> 182, 9 -> 71, 11 -> 11), meme
  palette que le vol. Le texte n'est pas dessine par `0x7597` mais hors ecran puis recopie (non
  suivi) ; le modele le refait avec le paragraphe du jeu.
- **Codes** (`0x355e4`, table de saut de A a W) : `$C` indicatif, `$N` / `$P` nom, `$R` grade, `$S`
  serie (`9574`), `$T` heure (`[9556]` : octets heure, minutes, `%02d:%02d`), `$D` date (`[9558]` :
  jour, annee, `%03d.%03d` de l'annee puis du jour), `$E` (`12E8`, `12E6`), `$K` / `$L` (tues :
  `9E12`, `9E16`), `$A` (medaille, `1418`), `$W` (`986A`) ; autre : rien.
- **Date et heure de la campagne** : `C274` (jour 110, an 2654) et `C278` (6 h 00), recopies au
  demarrage du DGROUP du fichier (`17FC`), juste avant les fiches des pilotes (`180C`) ;
  `[9556]` = `C278`, `[9558]` = `C274`.
- **Scenes** (repartiteur `0x34b2e`, appele par la boucle du briefing `0x33310` ; chaque scene anime
  sa propre boucle au rythme de la phonetique) : 0 salle et ecran mural (`0x33c57`, 22 trames), 1
  salle (`0x33da0`), 2 commandant devant l'ecran (`0x35061` puis l'animateur `0x4a0:0x25`), 3
  "Computer, display Alpha" (`0x34037` : travelling), 4 **plan de navigation** (`0x4a0:0x20` ->
  `0x32c84`, overlay `0x31940`), 5 fin (`0x33e5e` : le public se leve), 20-30 gros plan du parleur
  `s - 20` (`0x357c2` puis `0x35b0c` : yeux, bouche ; TALKING.VGA bloc `s - 20`, positions `12EA + 8 si`).
  Tampon de la scene `9ED6` : 320 x 128 hors ecran, recopie a l'ecran en y = 24 (`[7A5A]`) ; sous-titre
  dans `A98E` (lignes 152-199). Images : `[988C]` BRIEFING.VGA bloc 0 (fonds), `[975A]` bloc 1 (ecran
  mural), `[987E]` bloc 4 (corps), `[9872]` bloc 5 (tetes), `[9888]` bloc 2 (commandant) ou le visage ;
  public : 8 fiches de 16 octets en `136E` (corps x, y ; tete x, y ; echelle ; presence, image de la
  tete, nombre d'images, table des images par trame), angles par trame `14E8 + 0x18 p + 2 f`,
  decalages `1428` / `1488 + 0xC p + f` : tetes et corps mis a l'echelle par SUPERTM (`[7A8A]`).
  Fond des gros plans selon le 3e octet de la replique (`[1659]`, table de `0x357c2`).
- **Verification** (`check_scenes.py`) : premiere image de chaque scene (au moment de sa premiere
  recopie a l'ecran), modele sur la memoire de l'original : 16 scenes sur 16 identiques (pixels
  dessines ; 129 pixels transparents de la salle gardent dans l'original le contenu d'avant).
- **Plan de navigation** (scene 4 : `0x3633b` -> `0x32c84` -> `0x32a62` ; overlay `0x31940`, le meme
  que la carte en vol) : point choisi `660D` = `[1659]` (a chaque replique de la scene) ; tampon 9ED6
  realloue (260 x 156, `0xdc35`), recopie a l'ecran en y = 4 (`[7A5A]`, entree 10). Panneau a droite
  (decoupe 0x9B-0x103 ; police 1, contexte `96A4`, `0x31940` = printf dans le tampon du contexte +
  paragraphe) : titre, "Sector: %s" (`1184`), "System: %s" (`9574`), aile (`959C`), ordre (`1192 + 2
  [6E86 + 0x2A [9560]]`), "Notes", note du point choisi (`D261`, without le `?` de head). Plan (`0x3259c`)
  : cadre et etoiles (image 0 de COCKPIT.VGA bloc 2, `[117C]`, en (1, 1)), contexte des noms `9692`
  (police 2) ; etendue des points et du joueur, centre `95C6` / `95C8`, echelle `1116` (150 x 135
  avec une marge de 50 %, `0x31ac5` ; positions des points de vaisseau prises sur le vaisseau en vol) ;
  zones des vagues (pilotes de type 0x16 "Asteroids", 0x17 "Mines" : cercle de rayon `+0x1C` / (100 x
  echelle) au point de la vague + decalage du pilote) ; points (sauf vaisseau perdu, drapeau 2, a
  sauter) : un point s'il n'est pas encore vu, symbole du type (table `1118`, 10 octets : forme 1
  carre, 2 cercle, 3 triangle, 4 croix ; taille ; couleurs), nom (2E19 si choisi). **Noms** places sans
  chevauchement (`0x31fae`) : rectangles occupes `95F2` (symboles de moins de 5, noms), essais a
  droite, dessous centre, a gauche, dessous, dessus centre, de plus en plus loin (12, au dernier meme
  occupe) ; un nom par vaisseau ; dessines a la fin ("%X%Y%F%s"). Cercles : **ellipse de TM.DRV**
  (entree 19, `0x401d` : point milieu, deux regions, 32 bits ; rayons r et 7 r / 8). Les entrees de
  TM.DRV sont au mot n + 1 de sa table (entree 6, l'image : `0xe86` ; 18 cadre, 19 ellipse, 20 ellipse
  pleine).
- **Verification** (`check_map.py`) : plan du briefing modele sur la memoire de l'original (tampon
  rempli d'abord d'une couleur temoin) : **40 560 pixels sur 40 560 identiques**.
- **Animations** (2026-10-26 ; un pas = une image affichee par `8:0x718` = `0x54f8` : attente du
  retour de balayage du VGA, port 3DA bit 3, puis recopie 9ED6 -> 9EA2 ; `[B2]` = 1 : une image a
  chaque pas, donc **70 pas par seconde** sur un vrai PC ; minuterie : `0x2d0:0xe` met `84C4` = duree,
  `84B8` = 0 ; `0x260:6` : echue si `84B8` (60 Hz) >= `84C4` ; `0x7adb` / `0x10:0xa3b` : attente de la
  duree ou d'une touche) :
  - **0** (`0x33c57`) : 22 trames si : fond, ecran mural image si, pilotes avec v = octet
    `[137B] + si` de leur table ; puis attente de la duree. **1** : attente. **4** (plan) : attente.
  - **2** (`0x36424`) : la phonetique mene les **gestes** du commandant : image di de `[975E]`
    (BRIEFING.VGA bloc 3, charge au debut du briefing entre l'ecran mural et le public) en (0xE1,
    0x22), dessinee sur l'image precedente (cumul) si di > -1, une image par pas ; a la fin de la
    liste : minuterie lancee, sortie, puis attente de toute la duree.
  - **3** (`0x34037`) : **travelling**, 32 trames : fonds 1 et 2 en x0 et x0 + 0x140, commandant
    image `15FA[di]` en (xc, 0x7F), fond 3 en (xf, 0x7F) ; apres chaque trame si : di = min(di + 1,
    0x22), pas (v8, va, vc) = tables `15B2`, `15CA`, `15E2` [si] si si < 12, v8 = `15B2[0x23 - si]`
    si si > 24 (freinage) ; x0 -0x60, xc 0xF0, xf 0xFC au depart. Puis attente, commandant rendu.
  - **5** (`0x33e5e`) : le **public se leve**, 40 trames : pour chaque pilote, s'il est assis et
    `random(5)` = 0 (`0x86b6`), il se leve ; trame `137D + 16 p` (0 au debut) dessinee, puis + 1
    jusqu'a 11 s'il est debout. Puis attente.
  - **20-30** (`0x3595f`) : **bouche et yeux** du gros plan ; listes (elements valeur, nombre ; fin
    -1) : phonetique (`0x3553e` : lettre a-z -> bouche = mot `167A + 2 c`, `$` -> 9, chiffres qui
    suivent = nombre, 1 sinon) et animation (`0x354a0` : "RA45,81,01," -> `R` reprise (-2), puis
    chiffre hexadecimal = yeux et nombre jusqu'a la virgule ; yeux 10 = fermes, -1). Chaque liste a
    un compteur ; compteur ecoule -> element suivant (le pointeur avance **avant** la lecture : le
    premier element n'est jamais lu, sauf apres une reprise), duree = 2 x nombre de pas. Fin de la
    phonetique : bouche -1, minuterie lancee (duree de la replique) ; image par pas (`0x35b0c` : fond,
    visage, yeux image + 0xB en (`98A4`, `98A6`), bouche image + 1 en (`98A0`, `98A2`), avant-plans) ;
    sortie quand la minuterie est echue (l'animation des yeux boucle par `R`) ou si les deux listes
    sont finies.
  - Premiere image : gros plans, 1 et 2 montrent leur preparation (`0x357c2`, `0x33da0`, `0x35061`)
    quand la scene change ; 0, 3 et 5 commencent par leur premiere trame.
- **Verification** (`check_anim.py`) : chaque replique jouee par le modele sur la memoire de
  l'original prise a la derniere recopie avant elle (hors plan : 9ED6 y decrit le tampon du plan) ;
  **21 repliques sur 21, 2 557 images identiques** a celles de l'original dans l'ordre (public qui se
  leve compris : meme hasard). Le banc fait un retour de balayage a chaque lecture de 3DA : ses pas
  sont plus rapides que 70 Hz, les gros plans s'arretent donc apres moins d'images (minuterie a
  60 Hz) : seules les images communes sont comparees.

### IA des vaisseaux (2026-10-22)
Deux couches, **modelisees toutes deux (0 ecart)** : l'actionneur, et la decision du combat du
TrainSim de la racine `0x4310f` jusqu'aux tirs.
- **Actionneur** (`0x2ceb6`, vaisseaux 1 a 9 de type >= 11, apres la decision, dans la premiere
  passe de la boucle des objets) : l'IA ne fixe pas les vitesses de rotation mais des **angles
  restant a tourner** (`DGROUP:C6BE` tangage, `C378` lacet, `B8E2` roulis, + 2 i, degres) ;
  effort = somme des |vitesse - angle restant| ; chaque axe (`0x2cdd0`) : angle ramene dans
  -180..180, pas = max(1, |vitesse - angle| x maximum de la classe / effort) (produit tronque a
  16 bits), la vitesse se rapproche de l'angle d'au plus ce pas (rien si deja egale et
  |vitesse| <= pas), puis l'angle restant diminue de la vitesse sans changer de signe. Les
  vitesses sont ensuite appliquees au pas suivant par `0x2b155` (et ramenees de 1 vers 0). Etat 8 :
  traitement a part (non modelise). `flight.actuator`, verifie par `test_flight.py` : 2 561 appels
  (graines 2, 3, 4), dont 968 avec un angle non nul, 0 ecart.
- **Hasard** (`0x86b6`, 82 appelants dans le jeu) : registre a decalage de 32 bits
  (`DGROUP:3BD0` mot haut, `3BD2` mot bas), autant de decalages que n a de bits, 0xB400 sur le
  mot bas a chaque bit sorti, valeur = mot haut & masque, refait tant qu'elle depasse n.
  `flight.random`, 3 000 tirages, 0 ecart. Un modele exact de la decision devra reproduire ses
  appels dans l'ordre (l'IA, les tirs, les degats... partagent l'etat).
- **Decision** (`0x2c0d0`, objets 1 a 60, premiere passe ; selon le type : 12 -> `0x4310f`,
  13 -> `0x4334e`, 1 -> `0x434cf`, 10 -> `0x43536`, 11 -> une fois tous les 4 pas, perception de la
  cible puis cas des classes 0x1C a 0x1F). **Modele : `tools-py/wc/ia.py`**, verifie par
  **`tools-py/wc/check_ia.py [salthi|dralthi|krant|gratha] [STEP [GRAINE]]`** (~30 s pour 500 pas ;
  chaque fonction modelisee : DGROUP entier hors pile et valeur rendue compares a l'original a
  chaque appel reel ; zones ecrites par les interruptions exclues : pilote de musique
  `7700-7A03`, compteurs a 60 Hz `84B0-84CF`, sons `D400-D57F` ; branches non modelisees
  comptees a part). **0 ecart** sur les quatre adversaires (fonctions executees : ~120).
  - **Chasseur** (`0x4310f`) : sequenceur `0x43e01` (etat 9 : occupe ; reaction `0x43db7` :
    menace la plus proche `0x45162` (delai avant collision `0x44f12` < 30 pas), reaction `0x44e62`
    (drapeau 1), esquive `0x43cb3` (freiner, accelerer ou postcombustion, virage `0x43ed8` au hasard
    ou `0x43bc7` selon la position predite) ; duree de la manoeuvre octet `C9B0 + i`, rechargee de
    `CA4C + i`) ; quand une decision est due : aiguillage sur l'**ordre** (`DGROUP:AE4C + 2 i`) ;
    TrainSim : ordre 2, cible le joueur, une decision tous les 5 pas environ.
  - **Ordre 2** (`0x42df7`) : mode tactique (`CDE2 + 2 i`) ; TrainSim : `0x420b3` (cible : celle
    du chef `D3E6 + 2 i` si la sante le permet, sinon `0x42069` : poursuivant, ou nouvelle cible
    `0x43e60`) puis `0x421ac` : cible (`C284 + i`), situation `0x449d4`, puis `0x477e8`. Mode -1 :
    passe en mode 1 (`0x457a6`) ; autres modes : non modelises.
  - **Chef perdu** (`0x42c7c`, quand `0x45353` ne trouve plus de vaisseau du groupe `D3E6 + 2 i`) :
    nouvel ordre (`0x4573c`, qui remet la manoeuvre et le mode a -1) : 5 si le groupe a fui ou
    ete detruit (`0x45f97`), sinon 0. **Ordre 5, fuite** (`0x41f68`) : nez vers le haut du monde
    (le bas pour un numero impair), postcombustion (`0x2f80d`, 40) une fois sur deux ou si un
    ennemi reste a moins de 16 000, sinon vitesse maximale ; au-dela de 16 000 du joueur, fin de
    l'objet (`0x286e6`) et le combat du TrainSim s'arrete. Escorte d'un vaisseau en fuite
    (`0x44473`) et navigation (equipe 0, `0x41ea8`) : non modelisees, jamais vues. Verifie : 0
    ecart, fuite vue contre les quatre adversaires (Gratha graines 9 et 13, Salthi 13, Krant 4,
    Dralthi 19 : 2 a 26 pas de fuite).
  - **Situation** (`0x449d4`, rangee en `31C4 + 2 i`) : -1 plus de cible, 1 cible lente, 2 loin
    (> 8 000), 3 elle me colle, 4 face a face, 5 je la colle, 6 vise par un type 11, 7 compteur
    `C942 + i`, 8 cible en etat 9, 0 sinon ; perception `0x27ead` (distance `[CE96]`, cosinus
    x 100 vu de i `[B854]` et de la cible `[ACC2]`).
  - **Agressivite** (`0x448ed`, octet `BE4E + i`) selon la situation, le pilote (`C94C + 2 i`,
    tables `37BC` / `37CE`) et la sante (`0x4646e` : boucliers, blindage, degats, en %).
  - **Manoeuvre** (`0x44859`, rangee en `C69E + 2 i`, engagee par `0x45841`) : table de 3 octets
    (seuil, A, B) choisie par pilote x 0x51 + situation x 9 + agressivite (0, 1, 2) x 3, a
    `DGROUP:320A` (pilote nomme, octet `D1A2 + i`) ou `3627` (equipe 1) ; `0x44740` : garde la
    manoeuvre si elle est A ou B, sinon 10 % de changer, 5 % de toute facon ; changement : A si
    hasard(100) < seuil, sinon B ; pilote sans table : `0x44596` (cas par situation).
  - **Deux generateurs** : `0x86b6` (registre a decalage, `3BD0`) et le `rand()` de Turbo C
    (`0x2276` : graine 32 bits `87F2` / `87F4`, x 0x015A4E35 + 1, mot haut & 0x7FFF ; souvent en
    pourcentage : rand() x 100 / 0x8000) : tous deux modelises, ordre des tirages verifie.
  - **Execution de la manoeuvre** (`0x477e8`) : perception de la cible ; distance de securite
    `9E46` = (rayon x 4 si la cible me tourne le dos, sinon x 6, + rayon de la cible) / 2 ;
    manoeuvre par la table de pointeurs `DGROUP:38BB` (47 entrees, etape en octet `BEA8 + i`,
    `0x46709` : etape suivante, `0x465fb` : fin) ; puis sous la distance de securite ->
    manoeuvre 2 (degagement), sinon fin au hasard (hasard(100) < octet `388C + manoeuvre`).
    **Les 47 sont modelisees** (`ia.MANOEUVRES`). Exemples : 29 poursuite (vitesse de croisiere
    de la classe +0x16, visee, tir), 40 se placer derriere ou au-dessus de la cible (point a
    rayon + 500 sur son axe) puis la serrer (`0x470dc`), 24 / 34 lacets alternes de 35 degres,
    2 virage puis postcombustion, 10 se placer devant la cible (11 etapes, finit en 14), 43 vol
    en formation a 900 devant la cible (`0x440ed` : consigne `0x44018`, roulis aligne `0x27f90`,
    axes recopies une fois en place), 21 fuite (ordre 5, `0x453a9`), 6 / 28 leurre (`0x2f67e`),
    22 missile (`0x46513`). Bizarreries reproduites : la 42 ne finit jamais (elle compare
    (etat == 0) a 9), la 43 engage comme manoeuvre le numero de son etape.
    Celles que le TrainSim ne choisit pas sont verifiees en les forcant : **`check_ia.py -m N`**
    (a chaque entree dans `0x477e8`, manoeuvre N a l'etape 0 si le vaisseau en a une autre ; les
    appels qui englobent un forcage ne sont pas compares). 22 manoeuvres x 2 adversaires, 400
    pas : **0 ecart**, chacune executee 70 a 133 fois. Branches non atteintes : 21 trouve
    toujours un type 13 (pas de fuite), 32 n'est jamais visee par un type 11 (fin immediate).
  - **Visee** (`0x28026`) : vecteur vers le point dans le repere de i ; lacet = -asin(x / |(x,
    z)|), tangage = asin(y / longueur) (inverses si le point est derriere), ramenes dans
    -180..180 et ranges dans les angles restant a tourner ; mode 1 (octet `B84A + i`) : azimut /
    elevation (`0x27262`). Residents : `0x8cd1` racine exacte de a^2 + b^2 (somme 64 bits ; compteur
    `3F52`), `0x8ba1` / `0x8bcb` arc sinus / arc cosinus par la table `3D48` (|x| > 1 : |x| rendu). Racine : reste
    garde 32 bits (grandes valeurs : 1 ou 2 d'ecart avec la racine exacte, verifie dans le banc).
  - **Tir** (`0x45c3f` -> `0x2ea1d`) : l'ailier designe (`662C`) ne tire pas quand le joueur est
    dans son axe. Emplacements d'armes `C472 + 0x33 i` (nombre, puis 5 octets : type, point de
    depart dans `DGROUP:6302`, pret) ; fiche de la classe `49DC + 0x6F x type` (+2 categorie, +0xA
    energie, +0xC duree / portee, +0x14 vitesse). Portee : (+0x14, diminue si la cible
    s'eloigne) x (+0xC). Canons (categorie 8) : delai `BB8E + 2 i` ecoule (12 pas apres un tir),
    cible a portee, cosinus > 70 / 80 / 85 / 10 selon le type 0x18-0x1B. Categorie 11 (types
    0x1C-0x1F, leurres, mines...) : une fois sur 20 (hasard(19) == 0) et hasard(7000) > distance,
    conditions de cosinus par type, retire de la liste apres le tir. **Missiles (categorie 10)
    : jamais lances par ce chemin** (le test exige cos_i >= -50 puis < -50 ; il lit aussi une
    variable locale non initialisee, sans effet). Projectile (`0x2f228`) : objet libre (10-60 ;
    type 11 : 1-9, equipe 2) initialise d'apres sa classe (`0x2cacc`), axes du tireur, au point
    de depart de l'arme, vitesse = vitesse du tireur projetee sur l'axe + vitesse propre, nez vers
    le point a portee devant le tireur ; bruitage `0x84b2` (volume selon la distance a la camera,
    rien sous 10). Le pilote du son `0xb343` reste hors modele (il n'ecrit que dans son etat,
    `7700-79FF`) : `check_ia.py` releve les poignees qu'il rend et les donne au modele (`m.sounds`).
  - Verification : 0 ecart sur les quatre adversaires, graines 1 a 26 selon les cas (500 pas
    chacune), environ 190 fonctions dont toute la chaine `0x4310f` -> tirs. Non modelises
    (comptes a part, jamais rencontres dans le TrainSim) : la memoire d'un type 13 rendue a sa
    fin (`0x70c4`), message radio de l'ailier (`0x24410`), ordres autres que 2 et 5.
  - **Missiles** : lances seulement par la manoeuvre 22 (`0x46884` : au-dela de 1 500, premiere
    arme de type 0x21, `0x46513`) -> `0x2f228` -> `0x2f782` : objet libre (10-60) de la classe,
    axes du tireur, au point de depart de l'arme, vitesse nulle, delai `BB8E` / octet `AE75` = 20
    pas, arme retiree de la liste. L'objet est anime (`0x2b534`, un pas a la creation puis a
    chaque mise a jour) : script de mots par classe (+0x18, un pas tous les +0x22) ; 0x9xxx
    saut (bruitage 0xD pour les classes 0x2B / 0x2C), 0xAxxx fin de l'objet (`0x286e6`) ; bits 10-11 taille `C6D2` +- taille / 64 x n, sinon image `BB02` = n ; bits 6-7
    -> drapeaux `B7CA`. Verifie avec `check_ia.py -m 22` (Gratha, graines 3, 5, 7 ; Dralthi) :
    3 lancements par partie, **0 ecart**. Classes de remplacement de `0x2cacc` (mot long +0x67
    nul) : 0x23 -> 0x22, 0x25 -> 0x24, 0x27 -> 0x26, 0x2B -> 0x29, 0x2C -> 0x2F, 0x31 et 0x32 ->
    0x30.
  - **Fin d'un objet** (`0x286e6`, appelee aussi hors animation : 180 a 400 fois par partie) :
    hors de l'ecran (`ACC4` = 0x8001), profondeur 0, retire de `DGROUP:7A6`, de l'ailier (`662C`)
    et de la table `6610` (20 octets) ; un objet 0-9 (vaisseau, leurre) : equipe 2, octets
    `D1A2` / `D236` = -1, manoeuvre -1, drapeaux effaces (`0x44e3f`), `BFE0` = -1 ; type 0, mot
    long `C754` = 0. Type 13 : sa memoire est rendue (`0x70c4`, allocateur, non modelise). 0 ecart
    (quatre adversaires graine 9, manoeuvre 22 forcee, fin d'un leurre comprise).
  - Ecrites mais pas encore rencontrees dans le TrainSim (perte de cible, equipes) : `0x42069`,
    `0x43e60`, `0x45a56`, `0x45cb9`, `0x45500`, `0x4546b`, `0x46388`, `0x45afa`, `0x457a6`,
    `0x457fa`, `0x44596`, `0x444c9`, `0x2f637`.

### Pas complet (2026-10-23) : `ia.F_5515`, 0 ecart
**Le modele rejoue toute la mise a jour du vol** (`0x5515`) et le segment des donnees entier
(hors pile et zones ecrites par les interruptions) est identique a l'original a chaque pas.
`check_ia.py [-t] [-c] [-m N] ADVERSAIRE STEP GRAINE 5515` (fonction racine seule : rapide).
- **Ordre du pas** : `0x55be` entretien (vue cockpit : les six voyants `A868 + 6 k` s'eteignent
  de 4 par pas, `0x5549`) ; `0x2acf9` duree de vie ; `0x2b06b` objets : menaces `9E2E` remises
  a -1 (`0x450da`), puis pour i = 0 a 60 (type > 3) : animation / fumee d'un vaisseau
  endommage (`0x2b67b`), et pour les types >= 8 : collisions (`0x2b89d`), rotations (`0x2b155`),
  sauf vaisseau en etat 9 : decision (`0x2c0d0` : 12 chasseur `0x4310f`, 10 missile `0x43536`,
  11 leurres tous les 4 pas : `0x435b0`, `0x436e0`, poursuite), actionneur (`0x2ceb6`), energie
  `BE3A` (`0x2fd92`) ; seconde passe : vitesse et position (`0x2b1e0`), boucliers (`0x2fcbe`),
  energie -5 si la consigne est positive (`0x2fc93`) ; `0x2988d` camera (objet 61 : vue 0 =
  le joueur ; vue 4 apres sa mort : vise l'objet `6600`, glisse en arriere de lui, roulis
  aligne par son propre actionneur `0x29800`) ; `0x8247` son ; compteur `C0B8` + 1.
- **Hors modele, releves puis rejoues** (presentation, a refaire a part sur le Falcon) : pilote
  du son (`0xb343`, poignees), directeur du son et de la musique (`0x8247` : bruitages des
  moteurs et des passages, choix du morceau), musique (`0x7eeb`), affichage du cockpit (texte,
  voyants, voix, selection d'arme), couleurs des voyants (appel indirect `[7A46]` du pilote
  graphique), test sur l'image d'un missile (`0x48610`). Un son ou un affichage appele par un
  autre est dans le releve de celui-ci.
- Fin de la postcombustion : poignee du son (`9152`) arretee et remise a 0 (`0x2b1e0`).
- Verifie : quatre adversaires, graines 3, 5, 9, 11, jusqu'a 800 pas, avec et sans tir du
  joueur et choc force, manoeuvre 22 forcee ; vue 4 comprise. Non modelises (jamais vus dans le
  TrainSim, comptes a part) : entretien hors TrainSim (`0x6e09`, `0x49196`), autres vues, types
  1 et 13. Etats : 5 derive (fin une fois sur 10), 6 freinage (vitesse ramenee a la consigne,
  fin a l'arret), 8 ebranle (actionneur suspendu ; reprise si drapeau 1, ou minuteur ecoule et
  tenue du pilote `0x46036`).

- **Tableaux par objet** (2026-10-24, portage 68030) : 64 entrees (objets 0-60, camera 61) :
  `POS + 64 x 12` = `ACC2`, `TYPE + 64 x 2` = `BD9A` (lacet)... ; ceux des vaisseaux, 10.
  **Debordements** : le pas relit et reecrit etat, minuteur, energie (`BE6C + 4 i`, mot long),
  manoeuvre... de tous les objets jusqu'a 60 : au-dela de 10, ces tableaux recouvrent leurs
  voisins (equipe, tangage, vecteur du choc, places en formation...) ; valeurs inchangees, donc
  sans effet. Lectures qui comptent : equipe de l'objet -1 (`BE92`, mot haut de l'energie du
  vaisseau 9 : tireur absent, `0x2d2b8`), equipe d'un objet 10-14 (`0x2e30a` : tireur d'origine
  qui est l'objet lui-meme, ex. une mine ; octets des etapes `BEA8`), mot long +0xC des classes
  lu en mot (minuteur des projectiles). `0x2c9c0`, liste de 10 armes : octet `b + 5 n + 5` ecrit
  dans la fiche d'armes du vaisseau suivant. Index -1 : position (`A9B6`), type (`BD18`), rayon
  (`C3AE`) de l'objet -1 (cible absente).

### Collisions et degats (2026-10-22, en cours)
Lu dans le code, a modeliser par morceaux (meme methode : `ia.py`, `check_ia.py`, 0 ecart).
- **Detection** (modelisee, 0 ecart) : `0x2b89d(i)` (boucle des objets, types >= 8) appelle
  `0x28434(i)` : premier objet s (0-60, type >= 8, s != i) tel que `0x8ee0(C6B2, r)` : vecteur
  i -> s (rangé en `C6B2`) plus court que r = somme des rayons (moitie entre deux types 12) ;
  `0x8ee0` : tests rapides sur |x| et |y| (l'original teste deux fois y, jamais z), puis longueur
  approchee (`0x8e41`) <= r x 256 ; r x 256 range en `4170`.
- **Reaction** (`0x2b89d`, aiguillage sur le type de i, table `cs:28C4`) : 8 tir -> `0x2b926`
  (cote touche pour les voyants du joueur `A868`-`A886` ; poussee et couple `0x28802` ; degats
  `0x2d349` ; le tir devient un impact, classe 0x33, taille x 2) ; 9 -> `0x2bbb6` ; 10 missile ->
  `0x2bade` (`0x48610` : test sur l'image du pilote graphique, hors de WC.EXE ; explosion
  `0x2e7c5`) ; 11 -> `0x2bb31` ; 12, 13 collision de vaisseaux -> `0x2bbef` (rebond des vitesses,
  couples `0x28ae9`, degats des deux cotes).
- **Tir qui touche** (modelise jusqu'au blindage, 0 ecart) : `0x2b89d` normalise `C6B2` et la
  direction (vitesse du tir - vitesse de la cible) ; tir (type 8) sur un objet de type >= 11 qui
  n'est pas son tireur : joueur touche -> voyant du cote touche (`A868`-`A886` = 0x38, selon
  l'azimut / elevation du tir vu de la camera) ; dernier attaquant (octet `CA3C`), compteur
  `C942` + 4 ; degats = `C17A` - minuteur / 2 ; force = vitesse du tir normalisee x degats.
  Puis le tir devient un impact (classe 0x33, taille x 2, vitesse de l'objet touche).
- **Poussee et couple** (`0x28802`) : force et point d'impact dans le repere de la cible ;
  vitesses de rotation (roulis `D1AC`, lacet `BD9A`, tangage `BF42`) += produit vectoriel /
  inertie (`C9BA` / rayon, dividende = dernier argument empile), bornees a +-30 (`0x28cc1`) ;
  vitesse += force x (0x16a - racine des deux autres composantes du point) / (masse `C0BA` x
  0x16a), composantes du repere de la cible ajoutees telles quelles a la vitesse (monde) ;
  type 12 : `0x2cfd7` (somme des |rotations| / classe +0x20 +0x22 +0x24 ; si la tenue du pilote,
  `0x45fcd` selon son niveau, ne depasse pas hasard(min(8, choc)) : etat 8, ebranle 5 a 11 pas).
  `0x28ae9` (collision de vaisseaux) : meme calcul, non modelise.
- **Degats** (`0x2d349(source, target, degats, direction)`) : rien sur le joueur si `BA` = 0
  (invulnerable) ; type 11 : compteur `C17A` jusqu'a la classe +0x10, puis destruction ;
  vaisseaux : joueur -> secousse (`0x5537`, `9EFC` = 0x30) ; bouclier avant (direction sur
  l'axe avant > 0) ou arriere (`C430 + 4 i`) : absorbe, bruitage 0xA ; perce, bruitage 9 puis
  blindage (`C85E + 8 i` : avant, arriere, gauche si direction sur l'axe droite < -0xB5, droite
  si > 0xB5) ; au-dela : debris (`0x2df6d`, 1 fois sur 2 si visible), puis 99 fois sur 100 les
  systemes (`0x2d78b`), 1 fois sur 100 la destruction directe (tir : `bp-0xa` lu non initialise,
  sans effet). Verifie : quatre adversaires, 0 ecart.
- **Systemes d'un ennemi** (`0x2d78b`, modelise, 0 ecart) : coups = degats / 6 (pilote nomme :
  min(3 ou 4 au hasard `0xae23`, degats / 40)), ajoutes a `C17A` ; pour chacun, hasard(9) (le
  dernier coup d'un pilote nomme : 4) : 0 pilote blesse (`0x2d5f5` : octet `C8B8` - 1 ;
  ebranle 30 a 50 pas si la tenue cede), 1 moteur (arriere : `0x26ba5`, octet `C3A0`, vitesse
  maximale `AE60` recalculee `0x26b0d`), 2 destruction (arriere), 3 boucliers a 0 (`C988`,
  `C430`), 4 structure (octet `D22C` + 1 ; au-dela de la classe +0x10 : destruction), 5 arme
  perdue (avant, `0x2c9c0`), 6 octet `BD0E` + 1 (avant, jusqu'a 5), 7 energie (arriere : mot
  long `BE6C` - classe +0xC / 4 ; destruction une fois sur deux ou si negative), 8 octet `BFD6`
  = -1 (avant) ; un cas qui ne convient pas au cote touche est retire au sort. Type 13 : non
  modelise.
- **Systemes du joueur** (`0x2db23`, modelise, 0 ecart) : zone selon le projectile (tir 0 / 2,
  type 9 ou vaisseau 4, autre 1 / 3 ; coups = degats / 16, 128 ou 32), table de 9 systemes
  par zone (`DGROUP:CB8`, 0x14 octets) ; pannes du cockpit `0x2238c(systeme, +n, max)` : niveau
  octet `D24C + systeme` ; panne visible si hasard(0..15) < niveau^2 (`0x222c0`) ; voyants,
  message selon le mode de l'ecran (`0x22029`). Systemes : pilote, moteur, destruction (1 fois
  sur 4) ou panne 1 jusqu'a 4, boucliers (`0x2daa3` : maximum diminue de la classe +0x5B / 4),
  structure, arme perdue (selection d'une autre au cockpit), `BD0E`, energie, `BFD6`.
  **Affichage hors modele** (comme le pilote du son) : texte (`0x2232d`), voyants (`0x222fa`),
  voix (`0x247fe`), selection d'arme (`0x24f77`, `0x24fad`, `0x221a9` ; overlay 10F0, releve au
  site d'appel) : `check_ia.py` releve leurs ecritures en memoire (un appel fait par un autre est
  dans le releve de celui-ci) et le modele les rejoue (`m.display`). Option **`-t`** : le
  joueur vise l'adversaire et tire (couvre les degats aux ennemis).
- **Nouvelle vague** (modelisee, 0 ecart) : quand plus aucun vaisseau de l'equipe 1 n'est en
  vol (`0x2e008`), `0x312dd` : TrainSim (`3077`) : musique (`0x7eeb`), `C4`, bonus de temps
  (`0x6b50` : mot long `9D9C`), temps de la vague (`0x6b9b` : `9D96` = 0x960 + 400 x `307B`) ;
  fiche de vague `DGROUP:682F + 0x4D x (660B + C178)` (octet +0x1E = numero attendu, sinon fin
  des vagues : `660B` = -1) : `0x30dfc` (affichage, escortes `0x30afb` / `0x307f9` non
  modelisees), puis jusqu'a 10 vaisseaux (`0x3166d`, fiches de pilote `DGROUP:6E80 + 0x2A p`) :
  disponibilite du pilote (`0x30538`), place 1-9 (`0x2c945`), classe (`0x2cacc` : boucliers,
  blindage, energie, armes de la classe, vitesse maximale), fiche (`0x314aa` : point de
  navigation + decalage, lacet, tangage, roulis, equipe, vitesse, niveau, ordre `0x4573c`,
  groupe, chef `C960`, formation predefinie `0x313b8` : table `DGROUP:FE4`, place dans `C1FA +
  6 i`), order de departure (`0x31763`), duration des decisions (`0x3160b` : `CA4C`, decalage
  `C9B0`) ; placement au hasard entre 5 000 et 10 000 du joueur, sans chevauchement
  (`0x312a4`, `0x3121b`).
  **Ordre 4, escorte** (`0x424f2`) : sans chef, ordre 0 ; chef perdu, le remplacer (`0x45f18`,
  `0x45eaa`) ; reprendre le mode du chef (4, 6 : `0x46337`) ; mode -1 -> 8 ; 4 / 6 combat
  (`0x42069`, `0x421ac`) ; **8 formation** (`0x44473` : place = celle du chef + decalage sur
  ses axes + 3 x sa vitesse ; `0x4432e` : rattraper, regler la vitesse `0x44018`, en place
  prendre les axes du chef, virages bornes, roulis aligne). **Modes 1 et 8 de l'ordre 2**
  (`0x42d29`) : rejoindre le chef (`0x42caa`) ; a moins de 5 000 : mode 4 (combat). Non
  modelises : ordre 4 de l'equipe 0 (`0x42466`), ordres de depart 7, 8, 10. Verifie : quatre
  adversaires (`-c`, `-c -t`), vague complete chaque fois.
- **Ordre 0, attaque** (2026-10-27 ; vagues des points de navigation de la campagne ; aiguillage
  `0x4310f` : table `cs:0x1473` = `0x431b3`, ordre + 1 ; 0 -> `0x427bb`) : selon le mode tactique
  (table `0x42817`) : -1 -> mode 5 et etape `C364` = 0xB ; 6 -> `0x42069` puis `0x421ac` ; 9 ->
  `0x421cd` ; 5 et 8 -> **`0x4264a`**, selon l'etape `C364 + 2 i` (table `0x427a1`) : 10 croisiere
  (`0x4593e`), ennemi a moins de 14 000 (`0x4260f` : `0x45a56` -> cible `C284`, etape 11), sinon a
  plus de 8 000 du point de l'ordre (`ADC4 + 0xC i`, `0x425f3`) -> 8 ; 8 : croisiere, ennemi ->
  11, sinon retour au point (viser, angles bornes a 7), a moins de 3 000 -> 10 ; 11 : vitesse
  maximale, cible perdue (`0x451dd`) -> nouvelle ou etape 10 (`0x45821`), a moins de 10 000 ->
  **le groupe s'egaille** (`0x4567e` : groupe `AE3C` = i puis ses ailiers `C960`, `0x455ef` ;
  centre `0x45629` ; pour chacun point de fuite `CA6A + 0xC s` = position + 10 x (position -
  centre), angles vises a 0, mode 9), sinon la viser quand les angles sont atteints ; -1 -> 11 ;
  autres -> mode -1 (`0x41e94`). **Mode 9** (`0x421cd`, ordres 0 et 4) : vitesse maximale, viser
  le vecteur `CA6A` (la position du point prise comme direction, comme l'original) quand les angles
  sont atteints ; compteur `C34E` > 9 -> combat (`0x46337` : mode 4 si ordre 2, sinon 6). Ordre 4,
  autres modes : mode -1. **Escortes rendues** (`0x30afb`, debut de vague `0x30dfc`) : classe de type
  0xD : images de ses vaisseaux (`0x307ab`) ; si chargees, pointeurs de la place `C13A + 0xD p` et
  de la fiche de la classe (+0x67, +0x18, +0x6B) remis a 0, vaisseaux de type >= 0xB de la classe ;
  classe 0x16 (asteroides) : non modelisee. Verifie (`check_ia.py -s`, campagne puis pilote
  automatique, touche A : arrivee a Nav 1 et sa vague) : 0 ecart (`0x427bb`, `0x4264a`, `0x4260f`,
  `0x425f3`, `0x45821`, `0x424f2`) ; `0x4567e` et `0x421cd` pas atteints dans l'original (le
  joueur repart, ou la vague attaque d'emblee en mode 6) : verifies seulement 68030 contre modele
  (aff68, joueur immobile au point), **a confirmer**.
- **Pilote automatique** (2026-10-27 ; touche A, `0x6347` : ecran de droite en navigation
  `0x24c6d(1, 5)`, puis `0x210be`, overlay 10C4) : refus annonce en bas de l'ecran de droite
  (`0x21c4e(1)` -> `0x21b81` : textes 0x814 point trop pres, 0x821 ennemi a moins de 16 000, 0x82C
  champ d'asteroides). Cible : point `D263 + 0x19 C462[C684]`. Ailier (`0x304a9`, mode 8) ; vaisseaux
  de l'equipe 0 : consigne et vitesse a 0 ; ceux de la liste de la mission (`0x315db`) sans ennemi a
  moins de 10 000 suivent (angles vises et vitesses de rotation a 0, etat -1, compte `704` hors
  ailier) ; les autres sont rendus (`0x286e6`) sauf si le point choisi est a l'arrivee de la vague
  (`68A7 + 0x4D C178` + 25). Joueur : cap sur la cible, consigne 60 (`0x20fb7` : vitesse = avant x
  consigne, `0x2d20f`). Suiveurs (> 20 000 : ailier du joueur 1, meme point que la cible 2, sinon 3 ;
  plus pres : ailier ou meme point 1, sinon 3) ; 1 : place pendant le saut (`0x20fe0` : formation
  `C1FA + 6 s` pour un ailier du joueur, sinon en file derriere, alternes a +-650 tous les 1 800,
  decales de 500 vers le haut s'ils genent l'ailier `662C`), axes, consigne et vitesse du joueur. AC
  = 4, **cinematique** (`0x20f70`) : vue 12 (`0x2a1bd` : vue 4 plein ecran 320 x 128 en y = 24 avec le
  cadre "WING / COMMANDER" COCKPIT.VGA bloc 6 si `2E06` = 1, camera a 500 a droite et 2 000 devant le
  joueur, immobile, nez sur lui ; chaque pas `0x2988d` vue 12 : elle glisse de 10 vers sa gauche et
  le suit), 120 pas (`0x5515`) affiches (`0x6ca0`, vue recopiee a l'ecran par TM [7A5A], `0x53bb`).
  Puis le **saut** : bonds de 400 vers la cible (`0x6e09`, `0x49196` : arrivee aux points, zones)
  jusqu'a moins de 1 000 de la cible, une zone, un vaisseau qui ne suit pas a moins de 4 000 ou
  `0x45299(1)` ; dernier bond annule ; vitesse commune = la croisiere la plus lente (+0x16 de la
  classe) ; suiveurs replaces (1, 2), ou a leur point s'ils en sont plus pres qu'au depart (3) ; un
  pas, vue du cockpit. **Verifie** contre l'original (`check_ia.py -a 20 -s`, A au pas 20 apres le
  decollage) : 179 appels de `0x6347` dont celui du pilote automatique (DGROUP entier compare apres
  les 120 pas et le saut), 0 ecart. En route : `0x286e6` rend les images de tout objet de type 13
  (`0x70c4`, meme pointeur nul).
- **Champs d'asteroides et de mines** (2026-10-27 ; overlay `0x48610`, talon `0x121b`, 23 fonctions ;
  `asteroids.py`, `src/asteroids.i`) : une fiche de vague de type 0x16 (asteroides) ou 0x17 (mines)
  ne cree pas de vaisseau mais une **zone** (`0x3166d` -> `0x49150` : table `CDF6`, 7 de 0x14 octets :
  type, centre = point de la vague + decalage de la fiche, rayon `+0x1C` + 3000 (deux fois), nombre
  `+0x20` ; compteur `BFF6`) ; `0x3166d` rend alors `di`, le registre de l'appelant (`0x312dd` : le
  numero de la fiche dans la vague), que `0x312a4` place comme un vaisseau (bizarrerie gardee).
  Tous les 16 pas hors TrainSim (`0x55be` -> `0x49196`) : joueur dans une zone (rayon + 0x10CC) ->
  `0x49123` (zone `C362`, objets des places 1 a 3 de `6610`), sorti -> `0x487be` (objets rendus).
  Dans une zone, le decor (`0x2a9a6`) efface la poussiere (`0x48f22`, objets 0x22-0x29) puis
  `0x490b7` : vitesse du joueur `39A2` ; chaque place suivie une image sur 20 (`C752 % 20`, `0x48fcb` :
  rendue au-dela du rayon de garde `0x48e80` (0x10CC, ou selon la vitesse hors ecran), mine lente a
  l'ecran -> cap sur le joueur `0x48f3e`) ; une place libre : nouvel objet si hasard(0xD7) < vitesse +
  30 (`0x48ed8`). **Place** (`0x48cb9`) : axes de l'objet 0x3F = ceux du joueur, tournes de
  hasard(+-20) et hasard(+-35) plus les vitesses de rotation (`0x46435`), point a 0xBEA devant, hors
  de 3000 du joueur et dans la zone ; "devant" (cone de la classe du joueur `39AA`, ou cadre 5-20, au
  hasard). **Objet** (`0x4897a`) : classe 0x22 + hasard(5) (asteroides) ou 0x21 (mine) ; devant : cap
  sur la position future du joueur, vitesse pour l'y rencontrer ; sinon cap vers le centre, axes
  permutes au hasard (`0x48818`), recule d'au plus 1000 ; immobile si un ennemi est a moins de
  16 000 ; mine : coordonnees (mots bas) multiples de 200. Images (`0x307f9`, classe 0x16) : OBJECTS.VGA
  (fichier 3) blocs 0xD (classe 0x28 : eclats), 0x10 (0x22, 0x24, 0x26), 0x11 (0x23, 0x25, 0x27 si
  `9D86` = 2) ; rendues par `0x30afb`. **Collisions** : asteroide contre asteroide (type 9, `0x2bbb6`) :
  hors ecran rendu, sinon `0x2b816(i, 0)` ; tir sur un asteroide : `0x2b816(j, 3)` : une chance sur n,
  2 ou 3 eclats (`0x4868f` : classe 0x28, au demi-rayon, cap tourne au hasard, vitesse de j + 0 a 5)
  puis explosion (`0x2e7c5`), sinon un eclat une fois sur 8. **Verifie** (`check_ia.py -s`, campagne,
  pilote automatique jusqu'au champ de Nav 2) : 1 500 pas dans le champ, 0 ecart (225 objets crees,
  31 062 collisions) ; entree dans la zone ; tirs (`-k`) : 20 asteroides touches, 4 eclats, 0 ecart.
  Mines (`0x48f3e`, `0x49033` : `660E`) : pas dans cette mission, non verifiees.
- **Mort du joueur** (2026-10-27 ; fin du vol `[AE]` = 4 : objet 0 detruit `0x2e449`, pilote tue
  `C8B8`, ou compteur `9D96` ; aiguillage `0x40514`, table `0x4084e` : 4 -> `0x3b300`, puis `0x3f63c`,
  funerailles `0x3a385(1)`) : `0x3b300` : AC = 1 ; images des escortes rendues (`0x30cea` : tampon de
  la vue `0xe101`, types 13 `0x30771`, `0x30afb` par place) ; **cockpit rendu** (`0x3f459`, si `2E10`
  : listes `2DD0` / `2DB2` par `0x3e946`, `75B`, `769`, `75F`, `926`, radio `0x25f61` / `0x31063`,
  table des vues `9EB2` = 0, `9D64` = classe + 0x11) ; musique (`0x7f11`, `0x7cc4`, `0x7eeb` : hors
  modele) ; son `0x536`. **Vue 9** (`0x2a1bd` -> `0x3ea73(6)` : geometrie 5, plein ecran 320 x 200 ;
  `0x2988d` : camera a la place du joueur, tournee vers l'arriere) : 8 pas, les 7 premiers avec la
  scene (`0x6d7d`) et le cockpit brise (fichier du cockpit, bloc 3), le 8e sur le fond `2E17` ; par
  dessus, le pilote qui se protege du souffle (PILOTANM.VGA bloc 0, images 0 a 7 en (160, 199)) ;
  vue recopiee (`0x53bb`). Puis images rechargees (`0x30d29`), **vue 4** (poursuite, camera 0x4B000
  derriere le joueur, nez sur lui) : 60 pas, le joueur explose au 3e (`0x2e449(0)`). Enfin
  `0x30cea`, ecran (9EA2) passe en **fondu** a la couleur `2E16` (`0xee9b(1, c, 9EA2)` : couleurs
  presentes a l'ecran `0xefd6` / `[7A3E]`, lues par `[7A42]` (3 mots de 6 bits), menees ensemble
  par `0xf039` (Bresenham : ecarts |d|, M le plus grand, erreurs M / 2, un cran quand l'erreur
  depasse M ; M pas) ; avant chaque pas une attente du retour de balayage `0xe19c` (port 3DA : 70 Hz)
  puis `[7A46]`), ecran rempli de `2E16`, palette rendue de son ombre (`0xcc00`). Une touche abrege la
  cinematique (hors modele). **Verifie** : contre l'original (`check_ia.py -g -q`, scenario de
  campagne ou le joueur meurt) : `0x30cea`, `0x3f459`, 0 ecart (le releve de `0x23aa2` reste ouvert :
  la suite n'est pas rejouable par l'outil) ; le fondu : les 3 appels du banc (deux dans
  l'introduction, la mort ; 63 pas chacun, fondu au noir) identiques pas a pas au modele
  (`mission.fade`).
- **Ejection** (2026-10-27 ; **Ctrl E**, `0x64c0` dans `0x6347` : nouvel appui, Ctrl tenu, siege
  (systeme 7, `D253`) pas detruit (4) ; tirage `0xae23(D253, 0)` : 0 -> `AE = 2`, sinon le son de
  l'echec `0x2229e`). Aiguillage `0x40514` : `0x3b960`, puis `0x249ea` (campagne : vague du joueur
  `6EA6 + 0x2A [8CF4]` dans l'etat 3, porte-avions detruit, et pas d'ennemi a moins de 30 000
  (`0x45afa`) -> `AE = 3`) ; `AE = 3` : `0x3be82` (pilote perdu) ; sinon recupere (`AE = 0`, `2FFE`
  = 1, `C27C` = max(`C27C` - 1, 0), `C27A` + 1 (ejections ; a la 1re `3006` = 3), `2FFA` = 1, puis la
  fin de mission). **`0x3b960`** : images des escortes et cockpit rendus, sons de la carte
  (`0x3f764`), musique ; **vue 9** : 10 pas, cockpit sans verriere (fichier du cockpit, bloc 3) et le
  pilote qui monte (PILOTANM.VGA bloc 1 : images `[2530 + 2k]`, `[253A + 2k]` si != -1, puis 5 en y + 1 ;
  k = min(pas, 4) ; y = 199, puis -4, -8... (20 au plus) a partir du 3e pas) ; table des vues de la
  capsule (COCKPIT.VGA, bloc 8 : `0x76e1`, taille `0x113e1`, malloc `0x4adf`, lecture `0x71f0` ->
  `9EB2`), `628B` = PILOTANM bloc 2 ; **capsule** : objet `6628` (`0x286b8`), classe `0x38`
  (`0x2cacc`), `BB8E` = `0x7D00`, axes et position du joueur, vitesse = haut x -5 + celle du joueur ;
  **vue 10** (`0x3ea73(7)` : COCKPIT.VGA bloc 7 plein ecran, geometrie 0 de la table de la capsule ;
  camera = l'objet 6600) : 10 pas, le cockpit de la capsule (blocs 0 et 5) qui descend ; camera : axes
  du joueur tournes (avant = son haut, haut = -son avant), 600 sous la capsule ; **camera scriptee**
  (overlay `0x4a3b0` ; `0x4a6e5` : `3BCE` = 1, `C42A` = 100 ; script en `2544` : `3 11`, `0xE 70`,
  `3 10`, `0xE 80`, `3 4`, `-1` ; commandes : -1 fin (`3BCC` = -1, `3BCE` = 0), `0xE n` attente de n
  pas (`BC08`, `0x4a68d` a chaque pas depuis `0x2988d`), 3 v : vue v sur `3BCC` (`0x2a1a4`), 0xD fin du
  lot ; les autres commandes (0-0x10 : position, rotations, vitesses de la camera...) ne servent pas
  ici) ; **vue 11** (`0x3ea73(4)`, rotations de la camera nulles ; la camera vise l'objet 6600 et se
  replace a 600 de lui s'il est plus pres, puis avance de sa vitesse) ; 201 pas au plus (fin de la
  musique `0x7f2e`), la capsule tourne (tangage 4, `0x27d1f`), au 10e le chasseur abandonne explose
  (`0x2e449(0)`, son `0x536`) ; fondu a `2E16`, ecran rempli, palette, musique arretee.
  **`0x3be82`** (pilote perdu) : AC = 1, cockpit rendu, **vue 13** (`0x3ea73(4)` ; joueur et `662C`
  immobiles ; camera aux axes de 6600, nez sur le chef de la vague (`0x45353`), 10 dessous et 400
  derriere, reculant de 35 par pas, nez sur le joueur), `9D60` = TITLE.VGA bloc 1 ; 400 pas, du 160e
  le texte `[255A]` ("With your carrier destroyed, you drift endlessly through the void..."), du 300e
  `0x25B1` ("THE END") : **`0x3e665`** (lignes de 16 centrees dans 320 x 128, l'argument y n'est pas
  lu ; lettres sans echelle, image = lettre - 'A', '.' `0x3A`, ',' `0x3B` ; pas = etendue droite
  (`0xd565` -> `0xd306`) + 2 ; espace 6) ; fondu. **Verifie** contre l'original (`check_ia.py -g -q -e
  20`, campagne, Ctrl E au step 20 : pilote recupere) : `0x6347`, `0x2a1bd` / `0x2a1a4`, `0x2988d`
  (vues 10 et 11), `0x4a6e5`, `0x4a68d` (152 appels), `0x5515`, `0x286b8`, `0x2cacc`, `0x249ea`,
  `0x30cea`, `0x3f459`, `0x30d29`, `0x45353` : 0 ecart. Le pilote perdu (porte-avions detruit) ne se
  produit pas dans la mission 1 : `0x3be82`, la vue 13 et `0x3e665` ne sont pas verifies contre
  l'original (68030 = modele : aff68).
- **Appontage** (2026-10-28 ; `AE = 1` : `0x2acf9`, porte-avions (classe 8) a moins de 700 de sa coque
  devant le joueur, `COS_I` > 75 (le joueur lui fait face), `COS_J` > 70 (son nez vers le joueur),
  `B8` et `C9C` ; aiguillage `0x40514` : `0x3f459`, `0x3c22e(662E)`, `0x3f63c`, puis le debriefing
  `0x39c55(0x6f38())`). **`0x3c22e`** : `2E06` = 0, images des escortes rendues (`0x30afb(1-3)`),
  vaisseaux 0-9 retires (`0x30d62` : `0x286e6`), musique ; SCRAMBLE.VGA blocs 8 (pont du porte-avions
  vu de dessus, 4 images) et 4 (hangar) ; chasseur = image de la classe `C242` (`4A43 + 0x6F c`) ;
  `9AAE` = A812 ; camera scriptee (script `264A` : 12 position de 3BCC, 11 ses axes, 1
  rotations (90, 90, 0), 9 objet 63 aux axes de la camera tourne de -90, vitesse + son avant x 20,
  3 15 : **vue 15** (`0x3ea73(4)`, rotations nulles ; camera : position + vitesse, `0x2b155`,
  `0x29800`), -1). **100 pas** faits par la cinematique (`0x2988d`, compteur `B0` / `B2`, `0x556c`,
  `0x5415`, `0x2acf9`, `0x2b06b`, `0x28d7b`, `0x2a9a6`, `0x8818`, `0x8939`, `0x53bb`) : objets 0
  (chasseur) et s (pont : image 3, `C754 + 4s` = SCRAMBLE bloc 8) dessines a des places imposees
  (`ACC4` / `AD44` ; type 12 le temps du dessin), echelle du chasseur `B8F6` = (`C6D2` << 4) / n
  (n = 20, + 2 par pas), son y et son image (`BB02`) par les tables `25C2` / `25F2` (24 pas aller, 24
  retour), le pont glisse (`9AE6` - 2 par pas). Puis camera sur le porte-avions ; **lutins** (overlay
  `0x38ea0` : `0x39424` pose, `0x392a5` dessine ; table `2042`, 0x16 octets : x, y, dx, dy, base, image,
  script (`+B` : un octet par mot, 0x00-0x3F suivante, 0x40 recul, 0x80 | n saut), image (`+D`), angle,
  echelle, drapeaux ; SUPERTM `[7A8A]` sur `[9AAE]`, a (`9AE6`, `9AE8`) pres) : 0, 1, 3, 4 (hangar) ;
  **35 pas** (`0x6d7d` ; camera en lacet -1 ; chasseur a l'echelle 0x6000 / n, n de 100 a 66), puis
  **50 pas** d'arrivee (tables `260A` / `261C`), sons `0x5a6`, `0x56e`, `0x5ae` ; fin : musique arretee,
  `0x30afb(0)`, `3BCE` = 0, `2E06` = 1. **Verifie** contre l'original (`check_ia.py -g -q -l 20` :
  joueur place devant le porte-avions) : `0x392a5` (580 appels), `0x39424`, `0x30d62`, `0x2988d` (vue
  15), `0x2acf9`, `0x2a1bd`, `0x3f459` : 0 ecart ; 68030 contre modele (`LANDING=30 aff68.py c 100`) :
  185 images, 0 differente.
- **Debriefing** (2026-10-28 ; apres l'appontage : `AE` = 0, `662E` = -1, `0x3f63c` (fin de la
  mission : a faire), puis `0x39c55(0x6f38())`). **`0x6f38`** : etat du chasseur 0 a 3 (pannes `C17A`
  x 5, + carburant perdu `D22C` x 30 / classe `+0x10`, + 2 x somme des 4 blindages perdus (`C85E`...)
  x 4 / max (classe `+0x5F`...) ; seuils 5, 40, 70). **`0x39c55(g)`** : musique ; `0x542b` (ecran
  efface, decoupe lignes 24-151, tampon de la scene `9ED6` 320 x 128 alloue, `0xdc35`) ; `[2330 + 2 g]`
  degats (0, 8, 16, 24) tires au hasard parmi 32 sans doublon (`0xae23(31, 0)`, `9A90`) ; images :
  fichier du cockpit bloc 8 (chasseur, `9AD8`), SCRAMBLE.VGA blocs 1 (hangar), 3 (support), 4 (lutins),
  9 (degats), 5 (mecanicien), 6 (bouche) ; `0x54aa` (contexte des sous-titres `A82A` : `A98E` = ecran
  a partir de la ligne 152, police 0 par `0x74e5`, couleurs `2E17` / `2E16`) ; lutins 3, 4, 0, 2 ;
  places selon la classe `C242` (chasseur `9AB8` / `9ABA`, verriere `9ACC` / `9ACE`, angle `9AEA`).
  **30 images** (`0x394d3` : une image tous les `B2` pas ; hangar, lutins, support, chasseur, verriere
  (classe 0 : tournee par SUPERTM), degats (table `20B0 + 0xA0 c + 5 d` : image, dx, dy), mecanicien,
  bouche ; recopie `0x54f8`) : le chasseur avance (y - 2) ; **30 images** : le mecanicien entre (x - 4,
  y - 1), la verriere s'ouvre, la bouche suit `[237B + 2 g]` (octets, 0x40 a la fin) a partir de la
  8e ; sous-titre `[2338 + 2 g]` ("You got away pretty clean, sir!", "Looks like it got a little hot
  [quote of the game's text removed]
  par `0x109b2` ("%X%Y%F%s%P" : x 0, y 160, couleur `2E18`) ; attente `0x7adb(300)` (ticks de 60 Hz, ou
  une touche) ; images rendues, `0x5490`. **Verifie** : contre l'original (`check_ia.py -g -q -l 20`) :
  `0x6f38` (23 appels) et les lutins (`0x392a5`, 580 appels avec l'appontage) : 0 ecart ; `0x394d3`,
  `0x54aa`, `0x74e5` : pas releves par l'outil (appels proches de frontieres, `0x74e5` -> `0x72db` ;
  `0x54f8`) ; 68030 contre modele (`LANDING=30 aff68.py c 100`) : appontage et debriefing, 245 images,
  0 differente, ecran final (sous-titre) identique ; images semblables aux captures du banc.
- **Fin de la mission** (2026-10-28). **`0x3f63c`** (avant le debriefing, si `2E12`) : tampon de la vue,
  decor (`0x3ef82` : `9F46`, objets `2E08` par `0x3eeb7`), asteroides (`0x487be`), objets 0 a 63
  (`0x286e6`), images des listes `2CDA` / `2D22`, escorte 3, pointeurs d'images des classes remis
  (`0x3f66b`). Apres le debriefing (`0x406d8`) : **`0x40143`** : fiche du joueur (`C240`, fiches de
  0x26 octets en `9912` : +0x1E grade, +0x20 missions, +0x22 victoires) : seuils de 5 et 25 victoires
  (`C250`, `C251`), classe pilotee (`C24C`), missions 1, 5, 10, 15 (`C24B`, `C252`-`C254`), victoires
  + `9E12`, palier de 5 -> `C27C` + 1 ; ailiers 0-7 (`98CA`) : celui de la mission (`662C`, `D1A2`) une
  mission et `9E16` victoires, les autres vivants (`C260`) 0 a 2 missions et 0 a `9E12` victoires au
  hasard (`0x40120`). **`0x40301`** : date (`12E6`) ; points de la mission (`0x402af` : objectifs
  remplis, `0x227ac` : `D25E + 0x19 i` bit 1 ; `0x4026e` : tous ; egaux -> `C27C` + 1) cumules dans
  `C280` ; mission suivante (`C255`) ; fin de la serie (fiche de la serie `9A88 + 0x5A (C256 - 1)` :
  +2 missions, +3 seuil, +5 cinematique `3008`, +6/+7 serie et classe si le seuil est atteint, +8/+9
  sinon, `300A`) : series faites (`C258`, `C257`), changement de chasseur (`3000`, `2FFA`) ; medaille
  (`3006`) si le seuil de la mission (+2) est au plus `9D94` (= `C27E` - 15, au moins 0, si `9E42`).
  Table des series : CAMP.000 bloc 1 (13 series de 0x5A octets ; missions en +0xA + 0x14 k), en `DFCE`
  dans l'original (tas proche). Ensuite (`0x406e0`) : serie et mission d'avant remises, promotion
  (`C27C`, `2FFC`, grade +0x1E), `0x35cf8`, ceremonies (`0x33511`), cinematiques de fin (`0x3d7fc`,
  `0x3de42`, `0x4847b`, `0x3e189`), funerailles (`0x3a385` : fait), `0x35e33`, `0x40473`, retour au bar
  (`0x40c66`) : a faire.
- **Debriefing du commandant** (2026-10-28 ; `0x406e0` : serie et mission de la mission remises, sans
  ejection : promotion (`0x406fa` : tirage 0-5, `C27C` + tirage > 7 -> `C27C` = 0, `2FFC` si le grade
  (+0x1E) est sous 3 (`9D90` nul) ou sous 4 (`9D90` positif), `2FFA`), **`0x35cf8(a, b)`**, grade + 1
  si `2FFC`). `0x35cf8` : musique 0x21 si aucun point ou plus de 70 % des points, sinon 0x22 ; donnees
  de la mission (`0x3601a`), scene (`0x542b`, `0x54aa`, `A98E` efface) ; `0x35f33` : BRIEFING.000 bloc
  4 a + b, ses 10 parties (briefing `976A` / `9766`, **debriefing `9762` / `9756`**, conversations du
  bar...) ; salle du debriefing BRIEFING.VGA bloc 6 (`[988C]`) ; repliques jouees par **`0x34b2e(1,
  ...)`** ; images rendues. **Conditions des replies** (word +5 de la reply : decalage d'une string ;
  `0x3455c`) : operations (octet) suivies de nombres decimaux termines par ',' ou ')' (`0x34518`, atoi
  `0x29ad`), le dernier etant la replique visee ; la premiere operation vraie fait sauter a cette
  replique (sans jouer celle-ci), sinon la replique est jouee. 1 aller ; 2 / 3 `C27E` < / >= a ; 4 / 5
  / 29 / 30 etat de l'ailier a (`0x344c2` : `C260 + 2 a` = mission de sa mort (4 serie + mission), 0
  vivant : 3 ; cette mission : 1 ; avant : 2 ; apres : l'original rend `C255`) != 3 / == 3 / == 2 / ==
  1 ; 6 / 7 `9E12` nul / non ; 8 / 9 `9E16` ; 10 `2FFA` nul ; 11 / 12 objectif a (`D25E + 0x19 a`) bit 1
  non / oui ; 27 / 28 bit 2 oui / non ; 13 `976E` == 4, 14 < 3, 15 == 3 ; 16 `2FFC` != 1 ; 17 `2FFE`
  nul ; 18 `2FFE` == 1 et `C27A` == 1 ; 26 `C27A` > 1 ; 19 `3000` != 1 ; 20-23 `C242` != 0, 2, 3, 1 ;
  24 `C242` != 1 et < `3002` ; 25 l'inverse ; 31-34 drapeaux de `C270 + a` (bit 0 non, oui ; bits 1 et
  0 non ; bit 1) ; 35 / 36 points remplis == / < possibles ; 37 / 38 tous les objectifs remplis
  (`0x34494`) / non. **Scenes du debriefing** : 10 (`0x3436e`) : travelling de la salle, 48 trames
  (fond images 2 et 3, plans 4/5, 8, 7, l'ailier de la serie `D90` (image `D90` + 9, et 6) s'il est
  vivant ; positions `164F`-`1657` diminuees de max(t + k, 0), t = table `161D`) ; 11 (`0x36424(11)`) :
  gestes du commandant (phonetique) dans cette salle (image geste + 0x11 en (`[1657]`, 0x35)).
  **Verifie** contre l'original (`check_briefing.py -d`, appontage force) : ordre des repliques
  (conditions) et 13 sous-titres sur 13 identiques ; 68030 contre modele (`LANDING=30 aff68.py c 100`) :
  repliques choisies par le 68030 identiques, 1 841 images, 0 ecart ; fin de serie gagnee (`SERIES_END=3000` :
  Enyo 2, autres branches), 1 237 images, 0 ecart.
- **Funerailles** (2026-10-28 ; `0x3a385(p)` : p = 1 le joueur, apres `0x3b300` et `0x3f63c` ; p = 0 un
  ailier mort pendant la mission, `9E42`, apres `0x35cf8` si la serie suivante n'est pas -1 (`0x407e1`),
  avant `0x4082a`) : musique 0x20 (`0x3f764`, `0x7eeb`), `7732` = 1 ; eloges : BRIEFING.000 (fichier
  `[1E6A + 2 [9D90]]`) bloc 0 : joueur : decalages `4 (k + 2)` / `4 (k + 3)` de l'en-tete, k = 2 `[239D
  + 2 [C256]]`, puis 0 / 4 (adieu en gros plan, c = 6 : before-plans 10 et 11 de `[9AE0]`, le salut) ;
  ailier : 0x30 / 0x34 (le commandant ; operation 30 : l'eloge de l'ailier mort), puis 0x28 / 0x2C
  (l'adieu du joueur, scene 29) ; joueur : `9D60` = fichier 9 bloc 1 (lettres). Scene `0x542b`,
  etat (`9AA8` `9AAA` cercueil, `9AB2` son echelle 0x7000 / v, `9A8C` `9A8E` baie, `9B16` `9B18`
  images 7 et 6, `9B0C` echelle des traits 0x1000 / v, `9AF0` 7 traits, `9AB6` / `9AB0` garde
  d'honneur) ; `0x54aa`, `0x3eeda(0)`, `[9AE0]` = BRIEFING.VGA bloc 9 ; champ d'etoiles
  `0x3af36(9ED6, -1, 16)` : 10 fixes (images 0x20-0x25 de `[9F46]`), 16 mobiles (sorte k = 0-15 :
  vitesse `[24D2 + 2k]` x sens, image `[24F2 + 2k]` + 0-3 ; `0x3b07b` : x + dx, image suivante parmi 4,
  sortie : nouvelle sorte de l'autre cote). Puis `0x34b2e(3, ...)` (premier eloge ; mode 3 : fond des
  gros plans 2E25) ; 10 images (`0x3a15e`), "Company..." (`0x109b2`, 2E18), 15 ; "Atten-SHUN!" (son
  0x636), 10 ; `9AB6` = 3, 10 ; "Prepare arms!", 10 ; `9AB0` = 5 (son 0x60e), 10 ; second eloge ;
  trois salves : "Fire!", 10 images, traits (`2383` + baie, son 0x5fe), 24 images, le cercueil s'eloigne
  a partir de la deuxieme ; enfin `0xc942`, le cercueil s'eloigne jusqu'a la fin de la musique
  (`0x7f2e`) ou, sans musique (`772C` 0 ou 3, `652` nul), 160 images ; joueur : "THE END" (`0x3e665`,
  `23B9`) a partir de la 110e. Fin : images rendues, `0x3ef82`, `0x5490`, fondu (`0xee9b`), `7732` = 0.
  Image `0x3a15e` (B0 / B2) : etoiles, baie (0), cercueil (8, `0x7a8a`), garde (1, `9AB6`, `9AB0`),
  traits (9, - 6 par image), images 7 et 6, "THE END" ; `0x54f8`. Scene 17 du moteur (`0x3a314`) :
  sous-titre (`0x109b2` "%X%Y%F%s%P", couleur `[9886]`), images de la ceremonie jusqu'a la minuterie.
  Scenes au-dela de 0x3b (255) : pas de preparation, l'animation de la precedente continue ; parleur
  0xff : couleur precedente (`9886`). Apres celles du joueur, l'original passe a l'introduction.
- **Collisions** (modelisees, 0 ecart ; `0x2b89d` selon le type de i) : **leurre** (11,
  `0x2bb31`) : sauf contre son tireur pendant son delai, poussee = vitesse x masse (`0x28802`),
  puis explosion, vitesse nulle. **Missile** (10, `0x2bade`) : test sur l'image (`0x48610`,
  pilote graphique hors de WC.EXE : releve au site d'appel et rejoue), fin ou explosion.
  **Vaisseaux** (12, 13, `0x2bbef`) : un type 9 ou un missile sans tireur touche -> fin (test
  sur l'image) ; contre un vaisseau, une fois par contact (octets `C078`) : bruitage 0x1C, j
  repousse a la somme des rayons le long de `C6B2` (rapport borne a 0x7D000), vitesses le long
  du choc (`0x27613`) : i += D x clamp((mi - mj) / (mi + mj)) + Cj, j += D x clamp(2 mi / (mi
  + mj)) + Cj (sic : 2 mi), rapports bornes a [0x40, 0x400] ; couple `0x28ae9` (inertie
  `C9BA` / (rayon x 0x123c), force = composante transverse x (|nouvelle vitesse| x masse x 6 +
  10)) et degats (|vitesse relative|^2 / 2, `0x2d349`) de chaque cote ; contre un type 13, i
  recule et prend sa vitesse. Verifie : quatre adversaires (seize parties sans forcage ; option
  **`-c`** : l'adversaire place contre le joueur tous les 60 pas, 28 chocs) ; collision d'un
  missile ecrite, sa frappe non confirmee dans les parties (manoeuvre 22 forcee).
- **Destruction d'un vaisseau** (modelisee, 0 ecart ; `0x2e7c5`) : pilote nomme (octet `D1A2` >
  8) dont le drapeau 0x20 est leve (`C270 + pilote - 9`) : il s'echappe une fois (drapeau
  baisse, agressivite -25, manoeuvre 0x15, structure `D22C` / 2, radio 6) ; autres pilotes
  nommes : une fois sur deux rien. Victoire (`0x2e30a`, tireur d'origine `0x2e647`) : musique
  (`0x7fff` -> `0x7eeb`, hors modele) ; adversaires : radio 5, points (`0x2e295` -> `0x2e213` :
  par classe 9-21, rangs 1-8 -> 7 a 75 points, `C27E` ; joueur : `9D94`, mot long `9D98` x 10),
  compteurs `9E12` (joueur) / `9E16` (ailier). Explosion (`0x2e449`, types 12) : radio 7
  (pilote nomme, chef du groupe, ou 3 %), mort d'un pilote (`0x30447` : equipier, ou pilote
  nomme `0x44d53`), perte de l'ailier (`9E42`), etat 9, minuteur 8, groupe (`6EA6 + 0x2A x
  C974`) = 3, boule de fire (`0x2e36e` : ship_class 0x31 a la place, size x size / 256), souffle
  (`0x2e67f` : au-dela de 1 point, poussee force / masse `0x287b1` et degats, au plus 100, du
  tireur d'origine), bruitage 4. **Radio** (`0x24410`, modelisee) : numero du message range dans
  l'octet `D236 + i` (dit ensuite par le cockpit) pour les vaisseaux 0-9 a pilote nomme, de
  classe 8, du groupe du joueur ou de l'equipe 1 ; ailier muet (`ADE`) : -1. Verifie : `-t`,
  quatre adversaires, 1 500 pas ; victoires sur les quatre (Dralthi 5 et 7, Krant 3 et 5,
  Salthi 13, Gratha 15), explosions de vaisseaux, mort du joueur. Non
  modelises : type 13, nouvelle vague du TrainSim apres une victoire (creation d'un vaisseau,
  ordre 4, mode 1). Pilotes nommes : aucun dans le TrainSim (ejection non exercee).
- **Duree de vie** (modelisee, 0 ecart ; `0x2acf9`, chaque pas, objets 0-60 ; minuteur `BB8E`
  decompte par `0x2acd2` jusqu'a -1) : tir (8) a 0 -> fin (`0x286e6`), ou explosion pour la
  classe 0x1B ; missile (10) : octet `AE75` decompte, a 0 -> `0x2e7c5` ; leurre (11) : etat
  `C364` 1 -> 4 a l'echeance (minuteur recharge de la classe +0xC ; classe 0x1C : vitesse
  projetee sur l'avant), puis explosion ; decors 4 (classe 0x3C) et 6 : fin quand le minuteur
  passe a -1 hors de l'ecran, 7 (classes 0x1B, 0x37) : fin immediate ; vaisseaux (12, 13) : a 0,
  etat 9 -> mort `0x2e03b`, manoeuvre 0 -> fin ou nouvelle classe (octet `C8AE`), 1 -> fin ;
  classe 8 proche et devant le joueur -> `662E`, `AE` = 1.
  **Explosion d'un projectile** (`0x2e7c5` -> `0x2e449`) : classe 0x30 (tir 0x1B, type 9) ou
  0x32, souffle `0x2e67f` (vaisseaux 0-9 a moins de 1 000 : degats = puissance (classe +0x12)
  / k^2, k = 40, 30, ou 8 a 25 selon la distance ; joueur x 3/4 ; au-dela de 1 : `0x2d349`, non
  modelise), bruitage 4. **Mort d'un vaisseau** (`0x2e03b`) : 7 debris (classes `DGROUP:D1C`,
  une serie sur 4) et 8 eclats (type 4, classe 0x3C), positions et vitesses au hasard (+ la
  vitesse du vaisseau / 2), 40 pas ; **troisieme generateur** `0xae06` (etat `7728` / `772A`,
  dans la zone du pilote de musique : e = 3 e + (bas << 16), rend le haut ; `0xae23(a, b)` :
  entier entre a et b). Verifie : quatre adversaires, graines 3, 5, 9 ; manoeuvre 22 forcee
  (fin des missiles) ; une mort de vaisseau (Gratha, graine 9). Non modelises : souffle qui
  touche un vaisseau, explosion d'un vaisseau (`0x2e449`, types >= 12), victoire (`0x2e30a`),
  agonie d'un type 13.
- Frequence (TrainSim, 500 pas) : Gratha 9 coups (8 sur le joueur), Salthi 4.

## Debut du jeu : main, titre, menu, nouvelle campagne (2026-10-28)
Releve du code et du banc (`bench.py -s` : Echap x 3, "Start Vega Campaign", nom, indicatif, Entree ;
captures toutes les 60 ticks).
- **main** (image, `0x4fe0`-`0x5344`) : options de la ligne de commande (`argv` en `DGROUP:89C6` :
  `-?`, `-m`, `Z`n (`9A8A` = 1, `9D92` = n), `E` / `V` / `T` (`2E14`), `R` / `A` / `P` (`772C` :
  carte son), nombres par `0x17ad` = atoi ; serie et mission en `C256` / `C255`, `17DE` / `17DD`),
  `0x3fa91` (une fois), puis **la boucle** : `0x492c0` (l'introduction : le chef d'orchestre ;
  sautee si une touche l'a deja interrompue, `0xcfc:23`), `0x104e8(0)`, `3004` = 1, **`0x3cb5a`**
  (titre et menu) -> 0 : `0x404c3(0)` (campagne de Vega), 2 : `0x404c3(1)` (Secret Missions), 1
  (Continue) : rien ; puis **`0x40514` tant qu'elle rend non nul** (une mission par appel).
- **Titre `0x3cb5a`** (overlay `0x3ca60`, 0xC1E octets) :
  - **Demo d'attente** (sautee si `0xcfc:23`) : musique 0x17, `AC` = 2, lettres (fichier 9 bloc 1
    en `9D60`), images de la liste `27BF` (`0x3e96f`, budget `9D7E` + 0x55F0 sans carte son), puis
    en boucle : objets 32-45 liberes (`6EA6`), vague 0x10 (`0x30e9f`), fichier 9 bloc 0 en `9D5C`,
    camera scriptee (`0x4a6e5(664C)`) ; 25 pas (`0x5515` + `0x6b06`) avec le texte `[2666]` ("In
    [quote of the game's text removed]
    (`0x6ca0`), 100 pas avec le logo WING COMMANDER zoome (`0x3ca60` : echelle de 0xC8 a 0x10, -4
    par image) ; vague 0x11, `0x49123(0)`, 12 textes du generique `[277F + 2k]` (70 pas avec le
    texte, 40 sans) ; puis jusqu'a la fin de la musique (`0x7f2e`). Une touche (`0x7944`) arrete
    tout : images rendues, `0x3f63c`, musique rendue.
  - **Menu** (fait : `title_menu.py`, au pixel pres ; details : `docs/decisions.md`) : `0x4a2df`
    une fois (`27D1` ; lit la date du DOS, tire jour et mois au hasard si elle est invalide ; ses
    appels suivants sont neutralises (NOP) dans cette version : sans effet avec une date valide) ; boutons : fichier 9 bloc 4, images 0 "Start Vega
    Campaign", 1 "Continue Campaign", 2 "Start Secret Missions" ; `0x37c7e` (partie sauvee ?) :
    boutons (0, 1, 2), sinon (0, 2) ; places dans la table `2797` (10 octets par bouton : valeur,
    x, y, ... ; fin -1), zones de clic `0xd306`, dessin en `9EA2` (`[7A4A]`) ; curseur de la souris
    (`8501` = 9EA2, `0xea79(0x245, 0x168)`, `0xca76(0x64, 0xa0)` : position de depart). Boucle des
    evenements (`0xe990` : 2 clic, 3 et 5 touche, 13 souris deplacee) : touches de la table
    cs:0xBF2 (Entree, S, J, C, Espace) : S -> bouton 0, C -> bouton 1 (s'il y en a trois), Entree et
    Espace : comme un clic ; J : calibrage du joystick (textes `2A8F`, `2AB9`, `2AFA`, `76D6`...) ;
    autres touches (M compris) : `0x7ba1`. Clic : bouton sous la souris (`0x3693e` / `0xd4f6`,
    bornes comprises) ; curseur : image 1 sur un bouton (`0x3cb0c`), 0 ailleurs. `0x37c7e` :
    `9A8A` (option `z` / `Z`n : Secret Missions installees) -> vrai ; sinon une des 8 parties de
    SAVEGAME.WLD (0x33C octets, octet +0x11 non nul) -> vrai, et `9A8A` = 1 si son mot -0x192 est
    positif.
    Secret Missions sans `9A8A` : message `2B3C` (avec `2668`) jusqu'a une touche, menu redessine.
    Fin : images rendues, souris coupee, fondu a 2E16 (`0xee9b`), ecran rempli, palette rendue ->
    rend le bouton choisi.
- **Nouvelle campagne `0x404c3(p)`** : `300C` = 1, `0x37869` (etat de la campagne remis a zero :
  copies `0x49c7`, `0x40ba8`), `3004` = 1, **`0x419ee`** (le TrainSim : avec `3004`, pas de choix de
  l'adversaire : etape 2 (`3079`), score 4 000 (`9D98`) ; "Get Ready", vague gagnee (`0x3b5c1` :
  bonus), le joueur detruit (`0x3b755` : explosion `0x2e449`, "Game Over") ; puis le meilleur score :
  nom et indicatif dans le cockpit, tableau des scores), `3004` = 0 ; `9D90` = `C282` = p ; table des
  series (fichier `[1E66 + 2 p]` bloc 1 en `[9A88]`, `0x71f0`) ; `9D92` = -1, `1BB6` = 0.
- **Le TrainSim `0x419ee`** (nouvelle campagne et bar) : `307B` = `3079` = 0, curseur, ecran 9EA2 et
  `301E` gardes (locaux), `BFF4` = 4 (cockpit du TrainSim), `9D64` = 0x15, score `9D98` = 0, `C4` = 0 ;
  hors `3004` : choix de l'adversaire (`0x412d2` puis `0x415d2(3079)`, 0 : retour) ; avec `3004` :
  **etape 2** (`3079`), **score 4 000**. Musiques 0x14-0x16, `0x2ccfe(9EE6)`, `C282` / `9D90` gardes
  puis mis a 0 ; **etapes** jusqu'a `3079` = 4 : `3077` = 1, `0x6b9b`, `0x305c7(0, 3079)`, lancement
  `0x3b4ee` ; avec `3004` : temps `9D96` = 100, `D22C` = octet `[49EC + 0x6F [BFF8]]` + 1, `D24E` = 4,
  `C430` = `C988` = `C432` = `C98A` = 0, `660B` = 2, `0x312dd` (vague suivante imposee), temps = 25 ;
  `0x221a9(0)`, `(1)`, boucle `0x6e29([307B])` : 1 (vague gagnee) -> `307B` = 0 avant l'etape 3,
  sinon **"Victory"** (`0x3b5c1`) ; `3079` + 1 ; autre (perdue) -> `AE` = 4, **"Game Over"**
  (`0x3b755`), `3079` = 4. Puis `C282`, `9D90` remis, `0x30cea`, `0x3f459`, `0x3f63c`, musiques
  rendues, **meilleur score** `0x4120e(9D98)`, tableau `0x412d2`, `3077` = 0. Nouvelle campagne
  (banc) : "Get Ready", vague gagnee (bonus), puis le temps ecoule : le joueur detruit, "Game Over".
  - **"Victory" `0x3b5c1`** : feu d'artifice (`0x3ade0` : 30 etincelles en `9B1E`, 12 octets : trame
    (-1 : libre), x, y, couleur 0-2, poignee du son) ; TITLE.VGA bloc 0x11 en `9B1A`, lettres (bloc 1)
    en `9D60` ; 80 pas (`0x6d7d`) : une chance sur 8 (`0x86b6(7)`) une etincelle nait (apres la
    premiere image), au hasard dans la vue (`A81A`, `A81C`), couleur 0-2 ; image : `0x3ae00(A812,
    0x1E)` (image trame + 8 colour ; trame 1 : sound, place selon x (`0x478d`) ; 7 : done, sound
    rendu `0x8494`) ; "Victory" (`0x251E`) grossissant (`0x3e516`, echelle 0xC800 / di, di de 500
    a 100 par 10), `0x53bb`. Une touche abrege.
  - **"Game Over" `0x3b755`** : lettres en `9D60`, le joueur explose (`0x2e449(0)` -> `6600`), vue 4
    (`6624`), `C42A` = 100 ; camera : position du debris + son avant x -0x2C00 (`0x2707f`, `0x26faa`),
    axes recopies (`B1B6` -> `B492`), `B792` ; `0x27c33(0x3D)`, `0x26f4a(CDBE)`, `0x2988d`, `0x2a893`,
    musique 0x16 ; 80 pas, a partir du 21e "Game Over" (`0x2526`) grossissant (di de 700 a 100).
  - **Meilleur score `0x4120e(score)`** : place dans la table (`0x40b42(8)`, `0x40b68`), avec `3004`
    : `0x411be` (saisie du nom et de l'indicatif dans le cockpit : le pilote du joueur) ; sinon
    `0x41116`, message (`0x3113` : la place, ou `0x3157` : le score) `0x4118e`, attente `0x79fe`.
  - **Saisie `0x410cf(y, x, invite, field, n)`** : invite (`0x10990`), champ vide (`0x30AA`), puis
    `0x40e8a(field, n, mode)` jusqu'a ce qu'elle rende 1 : editeur de ligne dans le contexte courant
    (copie locale de son descripteur, effacee a la couleur 2) ; curseur : un espace aux couleurs
    inversees (`0x40da3`), efface par `0x40df6` ; touches (`0x9ff2`) : Entree (texte non vide) -> 1,
    Echap (texte non vide) -> 0 (champ remis a vide par l'appelant), Retour arriere (`0xcc53` :
    derniere lettre effacee), caracteres : alphanumeriques (table des types `0x304f`), espace sauf en
    premier, n au plus ; mode 1 : majuscules (`0x281a`), 2 : chiffres. `0x411be` : nom (13, en
    `[C240]`) a y + 2, indicatif (13, en `[C240]` + 0xE) a y + 0xA, apres "CONGRATULATIONS!..."
    (`0x30AE`) dans la zone `300E` (`0x41116` : copie de 9EA2 decoupee en `301E`, remplie de 2E16 ;
    contexte `9DA0` police 1, couleurs 2E22 / 2E16).
  - **Remise a zero de la campagne `0x37869`** : fiche du joueur (`C240` <- `17C8`, 0x44 octets),
    fiches des pilotes (`9912` <- `180C`, 9 x 0x26), table des scores (`0x40ba8` : base 10 000 +
    `0x86b6(2000)` ; 5 pilotes tires (`0xae23(14)`, pas 8, pas deja pris), score - (100 +
    `0x86b6(1500)`) a chaque ; 6e : le joueur (8), 0), pointeurs (`0x367a0` : `98CA + 2k` -> `9912 +
    0x26 k`, `C240` = `9A42`, `9558`, `9556`). Noms du tableau : pilote <= 8 : `9920 + 0x26 id`, sinon
    `[3027 + 2 id]`.
  - **Tableau `0x412d2`** : ecran efface, cockpit du TrainSim (fichier `[9D64]` bloc 0) ; contexte
    `9DA0` (police 1, couleurs 2E22 / 2E16) ; "HIGH SCORES" (`0x3026`) dans une zone (`300E`, `0xdc35`)
    au milieu de l'ecran de la vue, a une hauteur au hasard (`0xae23(0x4e)` + 0x1D) ; 6 lignes
    (`0x40c49`, `0x40a52`, `0x40a1f` : nom, score ; formats `0x319E`, `0x31A3`) ; attente
    (`0x408e8`, `0x40955`) ; zones rendues (`0xe101`).
- **Gros plans (`0x357c2`, `0x35b0c`, `0x3595f`), complements vus au bar** : la scene d'une replique
  est son octet masque sur 6 bits (`[bp-0xa]`), le bit 0x40 met `1661` (accessoire : `[9890]`,
  TALKING.VGA bloc 0xB, image max(`165B`, 1), dessinee apres la bouche) ; 0xFF : `1661` inchange. Fonds
  `1659` = 2 (`165D` = 0 ; `0x3eeda(0)`, `9D46` = `9ED6` coupe en y 0x4C, etoiles `0x3af36(9D46, -1,
  0x10)`) et 8 (`165D` = 1, stars inside toute la scene) : `165F` = 1, les stars avancent (`0x3b07b`)
  avant chaque image du gros plan ; a la fin de `0x34b2e`, `165F` : `0x3ef82`, `165F` = 0. `0x3595f` :
  une image tous les `[B2]` pas (`B0` = 1 au debut ; `B2` = 1 dans le banc) ; une touche (`0x7944`)
  abrege la replique (le clic du banc, encore tenu, abrege la premiere conversation).
- **Une mission `0x40514`** (debut) : `0x104e8(0)` ; tant qu'aucune mission n'est choisie :
  drapeaux de la fin de mission remis (`3006`, `3008` = -1, `2FFA`-`3000` = 0) ; hors `3004` : **le
  bar `0x36a71`** (rend 5 : le TrainSim `0x419ee`) ; sinon **la chambree `0x38a1d`** (6 : retour au
  menu, `0x40514` rend 0 ; 7 : la mission ; 8 : le bar de nouveau ; `3004` remis a 0). Puis la mission (`0x305c7`, lancement, vol, fin : deja
  faits).

## Le bar et la chambree (2026-10-29, analyse)
- **Bar `0x36a71`** (overlay `0x367a0`, 0x10FB octets) -> rend la zone choisie : 4 la porte (chambree
  `0x38a1d`), 5 le TrainSim (`0x419ee`). Musique 0x1E ; `0x35f33(C256, C255)` : conversations du bar de
  la mission (BRIEFING.000, parties des conversations ; listes en `9A6A` / `9A76`, 4 octets par
  personnage) ; table de la serie (`[1E66 + 2 [9D90]]` bloc 2 en `9A86` : par serie et mission, 2
  octets : les deux pilotes au bar, FF : aucun ; leurs images : fichier 5 bloc pilote + 3, s'ils sont
  vivants `C260`) ; Shotglass : fichier 5 bloc 0xB (`98EA`) ; noms : "Talk to %s." (`0x1C9A`) avec
  l'indicatif (`[98CA + 2 p]` + 0xE) dans `[1B9A]` / `[1B9C]`. Zones (table `1B52`, 5 mots : valeur,
  x0, y0, x1, y1 ; fin -1) : 0 (94, 59, 130, 95) Shotglass, 1 (161, 79, 180, 95) et 2 (210, 79, 240, 95)
  les pilotes, 3 (180, 50, 250, 75) le tableau des victoires, 4 (275, 50, 319, 135) la porte, 5 (0,
  100, 120, 190) le TrainSim ; places des images (`1B42` : (94, 59), (161, 79), (202, 79), (158,
  28)). Decor : fichier 5 bloc 0 (`9A82`) ; scene `9ED6` plein ecran, tampons `98B8` (`0x36973`,
  `0xdc35`), `98A8`, curseur `98DA` ; champ d'etoiles derriere la vitre (`0x3af36(9D46, -1, 6)`,
  rectangle (54, 35)-(146, 72)). Boucle : toutes les n ticks (`0xee5e` / `0xe1b6`), les trois
  personnages animes (scripts d'octets : `[1B28 + 2 k]`, image par octet, FF : fin -> geste d'attente
  tire au hasard : 9 + `0xae23(3)`), les etoiles (`0x3b07b`), recopie ; evenements (`0xe990`) : clic,
  Entree, Espace -> zone sous la souris (`0x3693e`) : 0-2 conversation, si le personnage est la
  (`[98EA + 4 k]`) (faite : `bar.talk`, identique image par image a l'original : `check_anim.py -b k`) :
  etoiles (`0x3ef82`) et decor rendus, scene `9ED6` coupee en y 0x7F et recopiee en y 0x18 (`9EA8`,
  `9EAC`), sous-titres `0x54aa`, ecran rempli de 2E16, RECROOM.VGA bloc 1 (fonds des gros plans) en
  `988C`, **`0x34b2e(2, [9A6A + 4 k], [9A76 + 4 k])`** (repliques : BRIEFING.000 parties 4 Shotglass,
  8 le pilote 1, 6 le pilote 2 ; `0x35f33`) ; ensuite `988C` rendu, decoupe de l'ecran entier, vitre et
  ses etoiles (6), decor recharge, ecran rempli de 2E16, le pas suivant redessine tout (`[bp-0x17]`) ;
  3 : **tableau des victoires `0x375d5`** (fait : `bar.killboard`, au pixel pres contre l'original, avec
  un ailier mort), si plus de `[84C0]` ticks (delai du double clic, 20) ont passe depuis le dernier :
  ordre `1BBC` (9 pilotes, 8 = le joueur) trie (cle : victoires `+0x22` x 1000 + 1 - sorties `+0x20`
  de la fiche `9912 + 0x26 p` ; chaque pilote echange avec un suivant de cle plus grande) ; `1BB8` = le
  long en `[9558]` (la date) ; RECROOM.VGA bloc 2 a l'ecran (A83C) ; contexte local (police 3, couleurs
  2E17 / FF, paragraphe 2) : "CARRIER - TIGER'S CLAW" centre en y 0xA, "PILOT" (0x3C, 0x18), "SORTIES
  KILLS" (0xB9, 0x18) ; par pilote, de y 0x2E par 0x10 : grade (`[17BE + 2 rank]`) et nom en
  majuscules (`0x3d35`) en x 0xA, sorties en 0xE6 et victoires en 0x118, ou "KIA" (ailier mort,
  `C260`) ; police rendue, attente d'une touche (`0x79fe`) ; puis 9ED6 rempli de 2E16, le pas suivant
  redessine tout ; 4, 5 : sortie. Fin : images rendues, decor (`0x3ef82`), police, fondu, musique.
- **Chambree `0x38a1d`** (overlay `0x379c0`, 0x13B2 octets ; faite : `barracks.py`, au pixel pres
  contre le banc, 748 pas sur 749 : le seul ecart est le curseur au premier pas) -> rend 7 (la mission :
  "Mission Hangar"), 8 ("Return to the Bar" : `0x40514` refait le bar) ou 6 (menu ; une partie
  chargee, `0x38943` : a faire). Musique 0x23 ; scene `9ED6` plein ecran (`0x36973`, comme le bar) ;
  decor : fichier 5 bloc 0xC (image 0) ; ligne d'etat (`0x368e0` : zones `1D12`, textes `1E0C`, 2 par
  emplacement puis 16-19 : "Mission Hangar", "Return to the Bar", "Exit to DOS", "View your
  medals") ; SAVEGAME.WLD (`0x37d38` : refait par `0x37cc8`, 8 emplacements vides "game %d", si sa
  taille n'est pas 0x19E0) ; etat local (`bp-0x80`, `0x37d83`) : par emplacement 10 octets (occupe,
  compteur `0xae23(13)`, periode 13 + `0xae23(12)`, dernier t / 4), puis la goutte (y long `+0x52`,
  -99 : aucune ; vitesse `+0x56` ; attente `+0x50` = 20), l'eclaboussure (`+0x5A`, 0x31 : finie), la
  lampe (`+0x5C` compteur, `+0x5E` allumee), le dernier t (`+0x60`), le dernier texte (`+0x62`).
  `0x38385` : emplacement occupe (`0x381e3` : octet +0x11 de ses 0x33C octets) ; textes : vide ->
  `[1E04]` ("Save this campaign  ") pour ses deux zones. Scene (`0x38429`) : decor ; par emplacement
  occupe son image i + 1 en `[1DE4 + 4 i]` et voyant 9, sinon 0xA, en (0x8F + (i % 2) 0x1F, 0xA7 +
  (i / 2) 5). Boucle : tous les 2 ticks de 60 Hz (`0xee5e(2)`), `0x389f0` : panneau 0x19 en (0x93,
  0xA7), mur du robinet 0x24 en (0x130, 0x90) ; t = `[84B4]` / 3 ; voyants (occupe : compteur + 1
  quand t / 4 change, remis a 0 a chaque periode ; image 0x18 - compteur, 0x18 au-dela de 12 ; vide :
  0xB) en (0x94 + (i % 2) 0xE, 0xA6 + (i / 2) 5) ; quand t change (son mot garde, etendu en signe :
  au-dela de 0x7FFF, a chaque pas) : attente - 1, a 0 la goutte part (y -5, v 3), y += v, v + 1,
  au-dela de 0x73 : son 0x62E, eclaboussure 0x25, attente 20 ; goutte 0x1B + y / 40 en (0x12A, y) et
  robinet 0x23 en (0x131, 0x2E) ; eclaboussure 0x25-0x30 en (0x12A, 0x8B), une image par pas ;
  lampe : compteur non nul -> allumee inversee, a 0 : `0xae23(100)` < 90 -> allumee ; sinon une
  chance sur 71 (`0xae23(70)` = 0) : compteur 2-17 ; image 0x31 (allumee) ou 0x1A en (0x2D, 0) ;
  texte change : fond de la ligne d'etat (image 0x32 en (0x13F, 0xC7)) ; texte (`0x36875`).
  Evenements (`0xe990`, table cs:0x139A) : souris deplacee -> `0x7038` (texte) ; clic, Entree, Espace
  -> zone (`0x3693e`) : 0-15 `0x38943` (sauver / charger) ; 16 (`300C` : une partie) -> 7, 17 -> 8,
  sinon `0x38061` ("Load a game first." `1F1A`, attente) ; 18 : confirmation `0x38812`, puis sortie
  [quote of the game's text removed]
  `[84C0]` ticks ont passe). Fin : textes des emplacements rendus (`0x37eae`), decor, police, musique.

## Formats restant a etudier
- Blocs non graphiques (`SHIPTYPE` bloc 2, `PCSHIP` bloc 6, `COCKPIT` bloc 8, `MIDGAME` 1/2/5),
  `BRIEFING.00n` / `CAMP` / `MODULE` (scripts de campagne et de missions, texte), `FONTS.FNT`,
  `MUSIC.MID` (41 blocs : format MIDI d'Origin ? et `SUPERTM.DRV` / `TM.DRV` = pilotes de musique ?),
  `*.WLD` (sauvegardes), `INTRO*.DAT`, `WINGLDR.TIM`.

## Routines
| adresse | nom | role |
|---|---|---|
