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
- `WC.EXE` : 304 976 octets, md5 `c1813884f96f0554d69e66477dd8eed9` ; executable MZ (0x20
  paragraphes d'en-tete) ; compresse ou non (EXEPACK, LZEXE ?) : **a confirmer**.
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

## Chargement
- (a etudier)

## Boucle principale et cadence
- (a etudier : horloge du PC, cadence des combats, attente du retour de balayage VGA ?)

## Formats
- (a etudier : `.VGA`, `.Vnn`, `.PAL`, `.FNT`, `.WLD`, `CAMP`, `MODULE`)

## Routines
| adresse | nom | role |
|---|---|---|
