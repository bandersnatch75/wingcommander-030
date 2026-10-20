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
  octets) : `data/gog_manifeste.txt`. Tous les noms sont en 8.3 (copiables tels quels sur le Falcon).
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
- Adresses de l'image : `offset fichier - 0x1200` ; appels lointains `9A off seg` avec des segments
  non relogees (base 0) : `seg:off` = fichier `seg*16 + off + 0x1200`. DGROUP = `0x1231` (vu dans un
  gestionnaire d'interruption). Desassemblage : `tools-py/wc/x86.py FICHIER DEBUT LONGUEUR`.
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
`tools-py/wc/overlays.py` (liste), `tools-py/wc/appels.py ADRESSE` (appelants : appels lointains,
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

## Conteneur des fichiers de donnees (observe, tous les fichiers de GAMEDAT, 2026-10-20)
`tools-py/wc/conteneur.py` (resume, `-x` : extraction des blocs).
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
`tools-py/wc/images.py FICHIER [planche.png]` : ~1 700 images decodees, 0 erreur, planches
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

## Formats restant a etudier
- Blocs non graphiques (`SHIPTYPE` bloc 2, `PCSHIP` bloc 6, `COCKPIT` bloc 8, `MIDGAME` 1/2/5),
  `BRIEFING.00n` / `CAMP` / `MODULE` (scripts de campagne et de missions, texte), `FONTS.FNT`,
  `MUSIC.MID` (41 blocs : format MIDI d'Origin ? et `SUPERTM.DRV` / `TM.DRV` = pilotes de musique ?),
  `*.WLD` (sauvegardes), `INTRO*.DAT`, `WINGLDR.TIM`.

## Routines
| adresse | nom | role |
|---|---|---|
