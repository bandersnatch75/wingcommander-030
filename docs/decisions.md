# Journal des decisions

Chaque decision structurante, datee, avec ses raisons et les mesures qui l'ont motivee (et les
essais abandonnes : ils evitent de refaire le meme chemin). Les plus importantes sont reprises
dans `CLAUDE.md` (Decisions d'architecture).

## AAAA-MM-JJ : titre
- Contexte :
- Options mesurees :
- Decision :
- Consequences / portes laissees ouvertes :

## 2026-10-20 : creation du projet
- Contexte : nouveau portage, cree par `new-port.sh` (kit v0.2), outils copies de
  `tempest-falcon` ; programme `WINGCOM.PRG` (7 lettres : nom court, cf. piege TOS 1.62 des
  chemins longs) ; squelette verifie (`DEMO.PRG` a 400 VBL : degrade + carre).
- Ouvert (au proprietaire) : version de reference (PC DOS ou Amiga CD32, voir `docs/analysis.md`),
  copie de l'original dans `orig/`, moteur (8 bits plans + chunky->plans, ou true color 16 bits :
  a mesurer sur un prototype du combat), cadence de la logique (l'original PC n'a peut-etre pas
  d'horloge fixe).

## 2026-10-20 : version PC (GOG) de reference, le joueur apporte sa copie
- Contexte : choix du proprietaire. Contrairement aux portages precedents (donnees converties sur le
  Mac et livrees avec le jeu, donc non distribuables), le portage doit pouvoir se diffuser : **le
  programme ne contient aucune donnee ni aucun code de l'original** ; le joueur copie sa version
  achetee sur GOG sur le disque du Falcon et le programme en tire ce qu'il lui faut (modele de
  ScummVM, OpenRCT2, devilutionX). Ce n'est pas un avis juridique : c'est le modele courant de ces
  projets ; noms et logos d'Origin/EA a ne pas reprendre dans nos ecrans.
- Ce que fournit le joueur : le dossier `game` de GOG (`WC.EXE`, `SM2.EXE`, `GAMEDAT\` : 85
  fichiers, 6,9 Mo, noms 8.3), copie tel quel a cote de `WINGCOM.PRG` (proposition, a confirmer).
- Consequences :
  1. **Reconnaissance de la version** : manifeste versionne `data/gog_manifeste.txt` (nom, taille,
     md5 : des empreintes, pas de donnees ; `tools-py/wc/manifeste.py`). Sur le Falcon : tailles +
     somme de controle rapide (md5 trop lent sur 6,9 Mo ? a mesurer), table generee depuis le
     manifeste ; version inconnue -> message clair, pas de plantage. `SAVEGAME.WLD` et les `.CFG`
     changent chez le joueur : hors verification.
  2. **Conversion sur le Falcon** : ce que le kit fait d'habitude en Python (`make_assets.py` ->
     `.DAT`) doit tourner en 68030, au premier lancement (installation qui ecrit nos `.DAT`
     compresses, avec un ecran de progression) ou au chargement. Le Python reste le **modele de
     reference** : le convertisseur 68030 doit produire des fichiers identiques octet pour octet
     (comparaison md5 sous Hatari, comme le journal du replay de Tempest).
  3. **Tables du jeu** (caracteristiques des vaisseaux, textes, IA...) : lues dans les fichiers du
     joueur (y compris `WC.EXE` si elles y sont), jamais recopiees dans nos sources ; nos sources
     n'ont que des offsets et des formats.
  4. **Logique reecrite** d'apres l'analyse (le code x86 ne peut pas tourner sur le 68030) ; pas de
     transcription du desassemblage dans les sources distribuees : on decrit le comportement dans
     `docs/analysis.md`, on le reimplemente.
  5. **Version Amiga (CD32)** : aide a l'analyse seulement (code 68000 plus lisible pour nous, a
     verifier : memes formats de donnees ? memes algorithmes ?), jamais executee ni livree, puisque
     le joueur fournit la version PC.
  6. Diffusion : le kit (`scripts/kit-test.sh`) et l'archive ne contiennent que nos programmes ;
     `readme.txt` explique ou trouver les fichiers (installation GOG Windows ou Mac,
     `innoextract` pour l'installeur hors ligne : a verifier).
  7. Memoire : 6,9 Mo bruts ; la variante 4 Mo impose de lire les donnees a la demande (le PC le
     faisait aussi, sur 640 Ko).
- Ouvert : moteur (prototype du combat), cadence de la logique (horloge du PC a trouver).

## 2026-10-21 : cadence du vol, 25 pas/s fixes
- Contexte : la boucle du vol de l'original (`0x6ec3`, `docs/analysis.md` "Boucle du vol") avance
  d'un pas par image, sans attente ni horloge : sa vitesse depend du processeur. Mesure dans le
  DOSBox de GOG a `cycles=4000` (reglage de GOG, ~ un PC de 1990) : 11 a 35 pas/s selon la charge,
  ~23 en moyenne (compteur Time du simulateur, `tools-py/wc/zmbv.py`) ; a 8000 cycles le jeu va
  nettement plus vite (observe par le proprietaire). Il n'y a donc pas de cadence "officielle".
- Options : un pas par tick (50 pas/s : deux fois trop rapide) ; un pas tous les 2 ticks (25 pas/s) ;
  tous les 3 ticks (16,7 pas/s : plus lent que la moyenne) ; cadence variable imitant l'original
  (contraire a la decision 1, irreguliere).
- **Decision (proprietaire) : 25 pas/s fixes, un pas tous les 2 ticks de 50 Hz.** Proche de la
  moyenne mesuree, regulier (pas de ralentissement dans les melees, ou l'original descendait a
  11-20 pas/s) ; compatible avec la decision 1 (logique sur `clock50`).
- Consequences :
  - valeurs par pas de l'original reprises telles quelles (vitesses, rotations, durees comptees en
    pas, compteur Time du simulateur) ;
  - durees de l'original comptees en ticks de 60 Hz (compteur `[0x84B4]`/`[0x84B8]` : interface,
    messages, clignotements a 20 Hz, double clic de 20 ticks) : converties en ticks de 50 Hz
    (x 5/6) pour garder leur duree reelle ;
  - rendu : 25 img/s vises (une image par pas) ; si le Falcon ne tient pas, la logique reste a
    25 pas/s et le rendu saute des images (decision 2) ; une variante 50 img/s pourrait interpoler
    plus tard ;
  - le "Quality" de reference = l'original a 25 pas/s : les captures figees (`-DFREEZE`) comptent en
    pas.

## 2026-10-21 : prototype du moteur du vol (decision en attente du vrai Falcon)
- Contexte : pire ecran du vol (cockpit avant, 6 vaisseaux dont un a l'echelle 2,2 qui remplit la
  vue, 100 etoiles ; bande des vitres de 320x105 redessinee a chaque image), budget 40 ms
  (25 img/s). Details et chiffres : `docs/prototype.md`.
- Mesure (Hatari, pire pas) : 8 bits + conversion en plans 83,4 ms (la conversion seule : 66 ms) ;
  **true color 16 bits direct 25,4 ms** ; chunky + conversion 16 bits 31,6 ms.
- Ecarte : le 8 bits en plans avec conversion complete (12 img/s au pire).
- Recommande (a valider) : true color 16 bits en dessin direct, la variante chunky gardee pour le
  TT (plans) et la CT60 ; **a confirmer sur vrai Falcon** (`docs/hardware-tests.md` P1-P5) :
  Hatari n'emule pas le vol de bus du Videl, plus lourd en true color.

## 2026-10-21 : moteur du vol en true color 16 bits (decision provisoire)
- Decision du proprietaire, sans vrai Falcon pour l'instant : **true color 16 bits (RGB565),
  dessin direct** dans l'ecran (`MOTEUR=16` du prototype ; 25,4 ms au pire pas sous Hatari).
- **Provisoire** : a revoir des que les tests P1-P5 (`docs/hardware-tests.md`) auront ete faits sur
  un vrai Falcon (vol de bus du Videl en true color, non emule par Hatari). Si la marge disparait :
  nouveau prototype 8 bits sans conversion complete (`docs/prototype.md`, Recommandation).
- Portes laissees ouvertes : le dessin garde une variante chunky (index dans un tampon : option
  `CHUNKY`) pour le TT (pas de true color : plans) et la CT60 (tampon en memoire rapide) ; donnees
  en index de palette (couleurs converties par une table de 256 mots au dessin).

## 2026-10-23 : portage de la logique du vol en 68030, verifie contre le modele Python
- Contexte : le modele Python (`tools-py/wc/vol.py`, `ia.py`) rejoue le pas complet de l'original
  (`0x5515`) au bit pres (`docs/analysis.md` "Pas complet") ; il devient la reference du portage.
- **Etat du vol** : un bloc de 64 Ko aux memes adresses que le segment des donnees de l'original
  (DGROUP), en ordre 68000 (grand-boutiste). Le code 68030 suit le modele adresse par adresse ;
  `tools-py/wc/etat68.py` convertit un DGROUP de l'original (carte des tailles des champs, a
  completer au fil du portage). Tables (cosinus, arc cosinus, arbre des hypotenuses : 90 noeuds)
  lues dans le `WC.EXE` du joueur, jamais diffusees.
- **Exactitude** : chaque routine reproduit l'algorithme de l'original, debordements compris (ex. :
  division longue de `0x89ec`, reste de 32 bits de la racine `0x8cd1`). Pas d'instruction absente
  du 68060 (produits 64 bits en mots de 16 bits, divisions bit a bit).
- **Cadence** : inchangee (decision du 2026-10-21) : la logique tourne sur `clock50`, un pas de
  l'original tous les 2 ticks (25 pas/s), separee du rendu.
- **Verification** : `scripts/vol68_test.sh [N [GRAINE]]` : Python tire N cas par routine
  (`build/data/volt.bin`), `VOLT.PRG` les calcule dans Hatari, Python compare au modele. Premiere
  etape (`src/vol.i`) : fmul, fdiv, facteur d'hypotenuse, longueur, hasard, racine, cosinus /
  sinus, arc cosinus / sinus, produits scalaire et vectoriel, normalisation : 33 000 cas, 0 ecart.
- Effet de bord utile : le test a montre que le modele Python de `0x8cd1` (racine exacte) se
  trompait de 1 ou 2 sur les grandes valeurs ; l'original, appele dans le banc, donne les valeurs
  du 68030 (reste de 32 bits). Modele corrige ; pas complet toujours a 0 ecart.
- Deuxieme etape (meme jour) : **fonctions d'un objet** (`src/vol.i`) : rotations (`0x2b155`),
  mouvement (`0x2b1e0`, etats 1, 3, 5, 6 ; son de la postcombustion, pas d'acceleration du
  joueur), actionneur (`0x2ceb6`, etat 8), consigne (`0x2d09b`, `0x2d124`), postcombustion
  (`0x2f80d`). Verifiees sur des **etats de parties reelles** : `scripts/vol68_objet.sh [GRAINE]`
  (`ETATS=n` : n instantanes par adversaire captures dans le banc, le joueur tirant) ; chaque
  fonction appliquee a chaque objet concerne, plus des variantes forcees (etat, minuteur, roulis,
  `C364`) pour les branches rares ; champs de l'objet et etat global touches compares : 48 etats,
  2 378 cas, 0 ecart.
- Carte de l'etat (`etat68.py`) : copie brute du segment (octets justes), puis mots et mots longs
  retournes ; **taille de chaque tableau** a respecter (62 objets, camera comprise ; 10 pour les
  tableaux des vaisseaux : etat, minuteur, angles vises, drapeaux, vitesse maximale, pilote,
  energie, `C364`) : un tableau trop long retourne deux fois le debut du suivant.
- Pieges du 68030 rencontres : index mot (`.w`) etendu en signe (adresses >= 0x8000 : index en mot
  long) ; `vol_fmul` detruit d2-d6 (compteurs de boucle en d7).
- Troisieme etape (2026-10-24) : **IA et combats** (`src/ia.i`, `src/combat.i`) : tout `ia.py`
  utilise par le pas du vol : perception, menaces, cibles, situation, choix et execution des 47
  manoeuvres, ordres 2, 4, 5, formations, tirs, missiles, leurres, collisions, degats (boucliers,
  blindage, systemes des ennemis et du joueur), destruction, victoire, debris, duree de vie,
  nouvelle vague, camera, et le **pas complet `0x5515`**.
  - Conventions : arguments dans d0-d3 (objets : mots signes, -1 compris), a0-a1 (vecteurs) ;
    d4-d7, a2-a4, a6 gardes ; variables locales dans la pile (`link a6`), car degats, explosions
    et collisions s'appellent en cascade. Primitives de `vol.i` enveloppees (`m_fmul`...).
  - Hors modele, par crochets du programme : pilote du son (son, objet, priorite, volume ->
    poignee), affichages du cockpit (offset de la fonction de l'original -> valeur), branches
    non modelisees (`vol_non_modelise` : code, retour a `nm_retour`, pile `nm_sp`).
  - Verification : `scripts/ia68_test.sh [GRAINE [OPS]]` : 133 etats (16 parties du banc,
    `capture_combat.py`, dont la moitie avec chocs forces, plus un quart de ceux de VOLO), 20
    operations (racines, sous-fonctions, pas complet) ; etats reels et variantes forcees avec les
    fonctions du modele (vaisseaux clones : escortes, chef, ailier, poursuite ; objets crees :
    tirs, missiles, leurres, mines, epaves ; mode de visee, pilotes, generateurs au hasard...),
    toujours coherentes avec l'original (un forcage impossible fait deborder des tableaux) ;
    cas que le modele ne termine pas ecartes. Compares : DGROUP entier, valeur rendue, sons,
    affichages, branche non modelisee. Graines 1 et 2 : ~30 000 cas chacune, 0 ecart.
    Couverture du modele : toutes les lignes utilisees par le pas sauf une quinzaine (bornes
    d'arc cosinus hors table, distance exactement egale...) ; inaccessibles dans l'original
    (`0x444c9` au-dela des vaisseaux, manoeuvre 39 sans cible) ou non modelisees : notees.
  - Lots : les etats (64 Ko) et les cas ne tiennent pas en memoire en une fois : un lot de 6 Mo au
    plus par lancement de Hatari, qui s'arrete a la fin (NatFeats `NF_SHUTDOWN`, `--natfeats on`,
    `-DARRET_HATARI`) : ~8 min pour 30 000 cas.
- **Carte de l'etat** refaite (`etat68.py`) : **tableaux par objet de 64 entrees** (pas 62 : la
  table suivante commence a `base + 64 x taille`), 10 pour les vaisseaux ; scripts d'animation
  (pointes par le champ +0x18 des classes, lus dans WC.EXE) ; fiches des classes, des pilotes
  (0x2A) et des vagues / points de navigation (0x4D) ; variables. Construite sans chevauchement.
  `test_ia68.py` verifie que chaque mot et mot long lu ou ecrit par le modele y est.
- **Debordements de l'original** (`docs/analysis.md`, "Pas complet") : sans effet en ordre 68000
  quand la valeur ne change pas (relectures du modele), reproduits sinon : mot bas du mot long
  +0xC des classes lu en mot (+0xE en 68000) ; equipe de l'objet -1 (mot haut de l'energie du
  vaisseau 9) ; equipe des objets 10-14 (octets des etapes des manoeuvres, lus a l'envers) ;
  octet ecrit apres une liste de 10 armes (dans le vaisseau suivant).
- Quatrieme etape (2026-10-24) : **pas complet en continu** (operation 21 de IAT.PRG) : depuis
  chaque etat reel, 500 pas `0x5515` d'affilee en 68030, chaque pas enregistre (changements du
  DGROUP, affichages, sons) et compare au modele qui joue la meme partie : 133 etats, avec et sans
  generateurs au hasard modifies, 266 parties, **132 262 pas, 0 ecart** (`PAS=500
  scripts/ia68_test.sh 1 21`, ~16 min ; `PAS=n` : longueur). Une branche non modelisee arrete la
  partie des deux cotes (3 parties). Sans rendu ni commandes : le joueur vole droit, les champs
  ecrits par le dessin (position a l'ecran `ACC4`, vecteurs vus de la camera `CE9A`) gardent leur
  valeur de depart. Trouve : un tir qui touche le joueur avec un vecteur camera nul (`0x27262`
  n'ecrit alors ni azimut ni elevation : variables non initialisees de l'original) : branche non
  modelisee, dans le modele comme en 68030.
- Suite : brancher la logique sur la boucle du jeu (cadence, commandes du joueur, rendu qui tient
  a jour `ACC4` et `CE9A`).

## 2026-10-24 : boucle du vol en 68030 sur le Falcon (VOL.PRG)

- **Boucle** (`src/boucle.i`, memes noms que le modele `ia.py`) : tour `0x6ec3` = commandes
  `0x6347` (file d'evenements `0x5aed`, manche clavier `0x5725` et souris, vitesses de rotation
  `0x5a2e`, tir `0x59ea` / `0x2f726`, consigne `0x2fe2e`, postcombustion `0x2fe88`, leurre), pas
  `0x5515`, rendu minimal `0x6ca0` / `0x6b06` (secousse `0x556c`, projection `0x28d7b` : `ACC4`,
  `AD44`, `CE9A`, `B862`, `B8F6`, vues des vaisseaux `0x29178` / `0x29246`), temps du TrainSim
  `0x6bfa`. Hors modele, par crochets : module d'entrees (`crochet_entree`), dessin et cockpit,
  sons. Poussiere d'espace et flammes des moteurs (`0x2a9a6`, `0x2f8ea`, `0x2fab7`) lisent des
  donnees hors du DGROUP : restent des frontieres, a faire avec le vrai rendu.
- **Leurre du joueur** et **choix de l'arme** (`0x2244c`, `0x24fad`) modelises (ils etaient
  hors modele) : 0 ecart contre l'original (`verif_ia.py -k`, 3 adversaires ; le 4e, Dralthi,
  s'arrete dans le banc, avec ou sans eux, sur un saut hors du code a ff40:0b60 : cause a chercher).
- **Verification** (operation 22 de IAT.PRG) : chaque etat reel joue N tours d'affilee avec des
  entrees scriptees (souris dans et hors de la vue, boutons, double clics, touches du vol tenues et
  relachees, Ctrl / Alt / Maj, etats des commandes), DGROUP entier, valeur, sons et affichages
  compares au modele a chaque tour : 133 parties x 50 tours, **6 650 tours, 0 ecart**, aucune
  branche non modelisee ; suite complete (graine 1) : 133 parties x 300 tours, **39 900 tours, 0
  ecart**, et toutes les autres operations a 0 ecart (~20 min). Le module d'entrees, lui, est
  une frontiere (le script remplace celui de l'original des deux cotes).
- **Module d'entrees du Falcon** (`src/entrees.i`) : refait la file a chaque tour comme `0xcfc`
  (desassemble, `docs/analysis.md`) depuis `keys` et la souris d'`ikbd.i` (paquets relatifs,
  `activer_souris` : la commande joystick `$14` coupe la souris). Codes du PC = codes Atari pour
  les touches du vol, sauf le pave numerique (table `pc_atari`). Temps a 60 tops/s (horloge50 x
  6 / 5 : delai du double clic). Joystick (classe 6) : pas encore.
- **Cadence** : un tour tous les deux ticks de `clock50` (25 pas/s, decision du 2026-10-21), 4
  tours rattrapes au plus ; rendu a chaque VBL, separe (il lit `ACC4`, `AD44`, `B8F6`, le manche,
  le temps). Etat de depart : un etat du TrainSim capture dans l'original (`make_vol.py`) ; plus
  tard : l'etat construit par le lancement du jeu.
- Mesures (Hatari) : `VOLA.PRG` joue 400 tours (tir, manche, vitesse, roulis), Echap au tour 400
  : "Fin du vol : AE = 5, tours : 401" ; touches verifiees par `keytest.sh` (temoin A : manche au
  centre ; haut : tangage 9 ; droite : lacet 8 ; Suppr : roulis). Souris : essayee a la main
  dans Hatari en fenetre (`scripts/run.sh VOL.PRG`) par le proprietaire : correcte ; reste la vraie machine
  (`docs/hardware-tests.md` F4).

## 2026-10-24 : preparation d'une mission du TrainSim modelisee (etape A)

- But : que le Falcon construise l'etat du premier tour au lieu d'un etat capture. Etape A :
  modele Python (`tools-py/wc/mission.py`) de ce que l'original fait de la tete d'une etape du
  TrainSim (`0x41adb`) au premier tour de la boucle : preparation (`0x305c7` : fichier des
  missions, objets remis a zero, vaisseaux, points de navigation), lancement (`0x3b4ee`, 40 pas),
  debut de la boucle (`0x30e9f`, vue `0x2a1bd`, decor `0x2a893`). `docs/analysis.md`.
- **Frontieres** (ecritures relevees sur l'original puis rejouees, comme les affichages) :
  chargement des blocs des fichiers (`0x72db`, `0x10612`), images des classes et du cockpit
  (`0x307f9`, `0x30afb`, `0x3eeda`, `0x3f587`, `0x3e96f`, `0x3f068`, `0x3ea73`), memoire
  (`0x70c4`), ecran (`0x5415`, `0x3e516`), son (`0x83f6`), carte de navigation (`0x229d5`). Le
  modele lit les donnees de la mission dans le fichier du joueur (`GAMEDAT/MODULE.000`).
- **Verification** (`verif_ia.py -p`) : les crochets sont poses avant le clic sur l'adversaire.
  Les overlays se chargent et se deplacent pendant la preparation : leurs fonctions y sont
  reconnues a chaque instruction (24 octets, sans le segment des appels lointains, reloge), et
  leurs retours au pointeur de pile (l'adresse de retour est corrigee quand l'overlay bouge).
  Controle d'ensemble : DGROUP a la tete de l'etape et au premier tour, compare au modele joue
  d'un bloc (`mission.F_etape_trainsim`). **0 octet d'ecart contre les 4 adversaires** ; chaque
  fonction aussi (`0x305c7`, `0x3601a`, `0x3f51e`, `0x30627`, `0x31c3e`, `0x3b4ee`, 40 x `0x6d7d`,
  `0x30e9f`, `0x2a1bd`, `0x2a893`).
- `ia.F_30dfc` (debut d'une vague, en vol aussi) : les escortes ne sont plus une branche non
  modelisee (dechargement `0x30afb`, chargement `0x307f9` : frontieres).
- Reste : seule la premiere etape est controlee (les suivantes demandent de gagner la
  precedente) ; etape B : l'etat d'avant le choix de l'adversaire (menus, vol du debut de
  campagne) ; etape C : portage 68030, et les champs des frontieres lus par la boucle (vue,
  cockpit, images des classes) a fournir par le Falcon.

## 2026-10-24 : etat d'avant l'etape du TrainSim (etape B)

- Question : de l'etat laisse par les menus et le vol du debut de campagne, que lisent la
  preparation de la mission et la boucle ? Mesure (`tools-py/wc/etat_depart.py`, etat de la tete
  de l'etape releve par `ETAPE=f.pkl verif_ia.py -p`) : le modele joue l'etape puis 400 tours
  (entrees scriptees) dans une memoire qui note chaque octet **lu avant d'avoir ete ecrit** :
  3 710 octets, dont 3 287 egaux au DGROUP de WC.EXE (fichier ; zone non initialisee `D6B0..` a
  0 ; aucune relocation en jeu), 423 differents.
- Les 423, essayes famille par famille (remis a leur valeur du fichier, partie rejouee) :
  - **sans effet** sur 300 a 400 tours : restes d'anciens objets, `8A82`, `AE60`, `B84C`,
    `BB90`, `C310`... ;
  - **`8CF4`** seulement : `0x30627` cherche la premiere fiche de pilote de type 8 au-dela des 32
    de la mission (debordement de l'original) ; sans usage dans le TrainSim ;
  - **dependants de ce qui a ete joue avant** : vecteurs de vue de l'image precedente
    (`9F5A..A52A`, lus par `0x29246`), reste de la racine (`3F4A..`) : ils donnent l'angle d'image
    `BEB2` d'un vaisseau, qui entre ensuite dans son vol (Krant : ecart au tour ~357, Gratha
    ~49). L'original depend ici du vol scripte du debut de campagne (ou d'une mission jouee
    avant). **Decision : pris a 0**, comme dans un programme qui vient d'etre charge ; la
    logique reste exacte, seul le point de depart differe ;
  - **necessaires** : l'adversaire choisi (`3079` : 0 Salthi, 1 Dralthi, 2 Krant, 3 Gratha ; une
    etape gagnee passe au suivant), les graines des trois generateurs au hasard (`3BD0`, `7728`,
    `87F2` : libres), et sept valeurs du PC, du module d'entrees et du cockpit : mode video
    `80F8` = 0x13, delai du double clic `84C0` = 20, manette absente `76D6` = -1, echelle de
    projection `3BE0` = 0xE8, rectangle de la vue `A816..A81C` = (0, 0, 231, 80), decalage du
    cockpit `8DE6` / `8DE8` = (0x30, 0x8E), mode de l'ecran `BF32` = 1 (les quatre dernieres sont
    ecrites par les fonctions du cockpit `0x3ea73` / `0x3f068` : a calculer par le Falcon,
    etape C) ; plus le nom du fichier des missions (le Falcon lit `MODULE.000` lui-meme).
- **Controle** : `etat_depart.etat_initial(exe, adversaire, graines)` (WC.EXE + ces champs) contre
  l'original dont les restes d'historique sont remis a 0 : aucun octet lu avant ecriture ne
  differe, memes parties (401, 401, 401, 315 tours ; les 4 adversaires) ; seuls different, au
  tour 0, des octets pas encore reecrits.
- Suite : etape C, le portage 68030 (etat initial depuis WC.EXE, preparation, lancement), et les
  valeurs du cockpit calculees au lieu d'etre relevees.

## 2026-10-24 : l'etape du TrainSim construite et jouee par le Falcon (etape C)

- **Poussiere d'espace** (`0x2a9a6`, a chaque image rendue) : elle tire au hasard (generateurs
  `3BD0`, `7728`) et replace les objets de decor 0x22-0x30 ; laissee en frontiere, le hasard du
  Falcon divergeait des le premier tour. Modelisee (`ia.F_2a9a6`, avec `0x2a78b` et le decor
  initial `0x2a893`) : 0 ecart contre l'original (4 adversaires, ~3 600 appels en vol, 640 au
  lancement), puis en 68030 (`boucle.i`).
- **Frontieres a la maniere du Falcon** (`tools-py/wc/frontieres.py`, `src/mission.i`) : les
  fonctions d'images, de cockpit et de fichiers font ce dont la logique a besoin. Pointeurs
  lointains du PC (images chargees) -> poignees non nulles (fichier << 16 | bloc + 1) : la
  logique ne fait que les tester a zero (`0x2cacc` : classe voisine si l'image manque) et les
  recopier. Les images de la liste `2D22` sont chargees dans la limite de la memoire libre du PC
  (`[9D7E]` = 36 555 octets dans le DOSBox de GOG) : seules les deux premieres (classes 57, 49)
  tiennent ; reproduit tel quel (constante de la machine de reference, comme le mode video).
  Geometrie de la vue (`3BE0`.., rectangle `A816`..) lue dans la table des vues du cockpit
  (`PCSHIP.V04`, bloc 6, `0x87c1`), depart des armes (`8DE6`) depuis les tables `470C` / `64CE`,
  modes des ecrans (`0x3efc2`).
- **Etat initial** (`etat_depart.etat_falcon`) : le DGROUP de WC.EXE, l'adversaire, les graines,
  et quatre constantes de la machine de reference (mode video, double clic, pas de manette,
  memoire libre). Controle : l'etape et 400 tours joues par le modele depuis cet etat, avec ces
  frontieres, contre l'original (restes d'historique a 0) : memes parties (4 adversaires, memes
  longueurs), memes champs de logique ; seuls different les pointeurs, l'affichage et l'etat
  propre au module d'entrees.
- **Ecart assume** : `8CF4` (premiere fiche de pilote de type 8) : l'original la cherche au-dela
  des 32 fiches de la mission, jusqu'a faire le tour du segment (des milliers de mots, dont
  l'ordre des octets differe entre le PC et le 68030) ; sans usage dans le TrainSim. Le Falcon la
  cherche parmi les 32 (-1 sinon).
- **68030** (`src/mission.i`, donnees `make_mission.py` -> `build/data/mission.bin` : les blocs
  de MODULE.000 des 4 missions, la table des vues, la taille des blocs d'images, deja dans l'ordre
  du 68000) : operation 23 de IAT.PRG (etat construit depuis WC.EXE, 4 adversaires x 2 graines :
  l'etape puis des tours de boucle, DGROUP entier compare au modele a chaque tour) : 0 ecart.
- **VOL.PRG** part de cet etat (`make_vol.py`), adversaire choisi par 1 a 4 au lancement,
  preparation, lancement de 40 pas montre (un par tour), puis la boucle.

## 2026-10-24 : affichage de l'original en 68030 dans VOL.PRG (R3)
- **Rendu en index comme le PC** : vue (232 x 81) et ecran (320 x 200) en tampons d'un octet par
  pixel, lignes de 320 octets, memes descripteurs, tables de lignes et pointeurs lointains que
  l'original (segments du PC traduits par `loin_adr` : A000 -> ecran, VUE_SEG -> vue, 8000-8FFF
  -> tas lointain, DGROUP -> a5, poignees -> images.bin). Les routines de l'affichage sont des
  ports des fonctions de WC.EXE et des pilotes (SUPERTM, TM), au pixel pres, sur l'etat du jeu en
  ordre 68000 ; un mot du PC lu a une adresse quelconque (cos / sin hors de leur table, comme
  l'original) passe par `pc_mot` et la carte des octets.
- **Reference** : le monde du Falcon en Python (`monde.py`, lui-meme egal a l'original dans le
  banc) ; le 68030 lui est compare dans Unicorn (`aff68.py`), etat entier et pixels, a chaque tour.
- **Affichage true color** par conversion des lignes marquees (copie d'ombre, palette du DAC),
  un seul ecran comme le VGA ; recopie de la vue limitee aux lignes changees. 39 ms par tour sous
  Hatari (budget 40) : marge a confirmer sur vrai Falcon (test V1 ; si elle manque : ecran 8 bits,
  `docs/prototype.md`).

## 2026-10-24 : images sautees quand le dessin ne tient pas (VOL.PRG)
- Vrai 68030 : ~81 ms par tour dessine pour 40 ms (25 tours par seconde) ; 68060 : ~28 ms. Choix
  du proprietaire : la logique garde ses 25 tours par seconde, l'image est sautee si besoin (le
  68030 « acceptable », le 68060 reference haute), puis on optimise le dessin.
- Quand plusieurs tours sont dus (`voljeu.s`, jusqu'a `TOURS_MAX` = 8), tous sauf le dernier
  passent sans image (`aff_sauter`, `cockpit.i` / `aff_crochet`) : les affichages qui ne font que
  dessiner sont sautes (vue, objets, etoiles, textes, recopie, bande) ; trois affichages changent
  pourtant l'etat du jeu et en gardent cette part : les instruments `0x24bba` (choix de la cible
  `0x240b1`, pannes `0x2deda`, qui tirent au hasard) et `0x23c9e` (verrouillage du missile
  `0x234a7` : minuterie `6638`, perception qui laisse `G_COS_J` lu ensuite par la logique).
- Verifie : `monde.py` (`m.sauter`) 1 000 tours, 4 adversaires, une image sur 2, 3 ou 4 : etat du
  jeu identique aux tours tous dessines ; `aff68.py` avec `SAUT=n` : 68030 = Python. A l'ecran
  (`-DIMAGE_SUR=n` : une image tous les n tours, imposee), cockpit correct ; meme fin de partie.

## 2026-10-25 : etat de depart d'une mission de la campagne (Enyo 1)

- Meme methode que l'etape B du TrainSim : etat de la tete releve sur l'original
  (`ETAPE=emu/etapes/campagne_1_0.pkl verif_ia.py -p -s tools-py/wc/scripts/campagne.txt 1` : la tete
  est l'entree de `0x305c7(1, 0)`, appelee par `0x40514`), puis `etat_depart.py` : la preparation, le
  lancement (`0x3c0bb`), le debut de la boucle et 400 tours (entrees scriptees : 2 000 tours jouent
  sans branche non modelisee) lisent avant de l'ecrire 2 328 octets, dont 204 different du WC.EXE
  charge. Essayes famille par famille (remis a la valeur du fichier, 1 000 tours, 2 graines) :
  - **sans effet** : restes de la racine (3F53), 660B, 8A82, restes d'anciens objets (AE60..,
    B8FC, B9FB.., BE22, C3B4.., C68C, C6D7..) ;
  - **restes du jeu d'avant** (le vol scripte du debut de campagne) : vecteurs de vue de l'image
    precedente (9F5A..A52A) et delais de tir des objets 1 a 4 (BB8E + 2 i) : **pris a 0**, comme pour
    le TrainSim ;
  - **necessaires** : les graines, les constantes de la machine (`MACHINE`), la table des fichiers ;
    la mission (serie, numero) est un argument de `mission.F_mission`, pas un champ de l'etat.
  `etat_depart.etat_falcon(exe, None, graines)` : la tete d'une mission de la campagne.
- **Nouveau pour le Falcon** (fait par l'original dans des fonctions hors modele) : les objets de
  decor de la serie (`0x3eeda` en campagne : jusqu'a 4 planetes / soleils, table de CAMP.000 bloc 0,
  chargee par l'original dans le tas proche ; `frontieres.f_3eeda`, `f_3ede9` : memes ecritures que
  l'original, aux pointeurs d'images pres) ; le choix du point de navigation (`0x229d5`,
  `0x228ee`, `0x230d2`) passe dans le modele (`mission.py`), verifie contre l'original par l'etape
  (0 octet d'ecart).
- **Controle** (`tools-py/wc/controle_falcon.py ETAPE.pkl [TOURS]`) : l'original (restes a 0,
  frontieres relevees) et le Falcon (frontieres du Falcon, affichages muets) jouent les memes 400
  tours, mais le Falcon diverge des le premier pas du lancement : en campagne, des fonctions
  d'affichage ecrivent dans l'etat du jeu (instruments `0x24bba` : hasard des pannes a chaque pas ;
  verrouillage `0x23aa2` : objet 7A6 ; etoiles `0x8818` : 3C25). Le Falcon les fait (monde.py,
  instruments.i...), le controle d'ensemble se fera donc avec le monde du Falcon et ses affichages
  de la campagne. IAT (68030 contre le modele, affichages simules) n'en depend pas.

## 2026-10-26 : la mission 1 de la campagne en 68030 (logique, IAT)

- **68030** : `mission.i` : `F_mission` (`0x305c7(a, b)` pour toute mission des donnees, lancement
  `F_3c0bb`, debut de la boucle) ; objets de decor de la serie (`f_3eeda`, `f_3ede9`) ; choix du
  point de navigation (`F_229d5`, `F_228ee`, `F_230d2`) ; table des vues du cockpit selon la classe
  (`vues_cockpit` : Hornet, PCSHIP.V00, 3 704 octets ; aussi pour `depart.i`). `ia.i` : ailier
  (ordre 4 de l'equipe 0 : `F_42466`, formation `F_422ac`, virage `F_423f4`, `F_42261`, `F_27f36`),
  ordre 3 (`F_42ee7`, `F_42ea2`, `F_45d23`, `F_4590e`, `F_282c9`), messages radio de la situation,
  grands vaisseaux (`F_4334e`). `combat.i` : entretien `F_6e09` (debut d'une vague a l'approche).
  `boucle.i` : touches de la campagne (`F_6347`), images d'un grand vaisseau (`images_type13`).
- **Donnees** (`make_mission.py`) : missions reperees par (serie, numero) : les 4 du TrainSim et
  Enyo 1 ; tables des vues des deux cockpits ; objets de decor (CAMP.000, bloc 0).
- **Carte de l'etat** (`etat68.py`) : les fiches des points de navigation (9156) ne sont des mots
  qu'en +0 et +2 (le texte suit : retourne en mots, il etait melange en 68030) ; champ +0x2B des
  vagues ; table des vues du Hornet selon le cockpit charge ; cache d'images des classes (D94) ;
  2E08, C686, 9D58, C0, 7680, 6645, droite de l'objet -1. **Piege** : le nombre de points de
  navigation est l'octet BD18 de l'original, dans le mot BD18 (type de l'objet -1) : en 68030,
  l'octet bas est en BD19 (`NAV_N`).
- **Verification** : IAT, operation 24 (mission depuis WC.EXE, puis 300 tours, 2 graines) : 602 pas,
  **0 ecart** ; etats du vol de la campagne joues par le modele (`etats_campagne`, 10 instantanes)
  avec des cas forces de l'ailier (modes 8 et 9, compte, rupture, pilotes), de l'ordre 3 (modes,
  vaisseau designe, compteur) et des grands vaisseaux : suite complete, 35 808 cas et toutes les
  parties, **0 ecart** ; TrainSim inchange (operation 23 ; aff68 : 0 ecart).
- **VOL.PRG** (suite, meme jour) : touche 5 au demarrage (ou `-DCAMPAGNE`, variante `VOLAC.PRG`
  avec les commandes simulees) : la mission 1 de la campagne jouee sur le Falcon, lancement montre
  pas a pas comme celui du TrainSim (`F_mission_debut`, `F_3c0bb_pas` x 25, `F_mission_fin` ;
  `F_mission`, `F_3c0bb` en sont faits) ; Hatari : tube de lancement, puis vol dans le cockpit du
  Hornet, COMP NAVIGATION vers Nav 1, distance qui decroit, Tiger's Claw. aff68 (c, 300 tours ; 0,
  200 tours) : 0 ecart apres le decoupage.
- Reste (avant la ligne VOL.PRG ci-dessus) : le monde du Falcon et ses affichages de la campagne
  (cockpit du Hornet, ecran de navigation, radio ; les instruments tirent au hasard et ecrivent
  dans l'etat du jeu : `controle_falcon.py`), puis VOL.PRG avec la mission ; un briefing minimal ;
  la suite de la mission (pilote automatique, carte, points de navigation, appontage).

## 2026-10-26 : arrivee aux points de navigation et messages radio (modele, 68030, VOL.PRG)

- **Modele** (`instruments.py`, `cockpit.py` ; detail : `docs/analysis.md`, "Points de navigation et
  radio") : arrivee `0x22bb7` (messages "Objective Reached", "Already Visited", "Wait for ...",
  objectif suivant `0x22ab4`, `0x22a5f`), messages des ecrans du cockpit (`0x219d1`, `0x21aa4`,
  `0x21b11` ; le message du verrouillage `77D`, avant hors modele, en profite), radio `0x26230`
  (texte de `COMMUNIC.DAT`, codes `$C $N $P $R`, texte coupe dans la vue `0x235b0`, fin `0x26004`,
  effacement `0x2372e`). Contre l'original : `verif_pc.py -n -r` (nouveaux forcages : joueur au
  point, message en attente), 600 pas de campagne et 600 de TrainSim avec tir : **0 ecart**.
- **68030** : `cockpit.i` (`msg_*`, `radio_*`), `instruments.i` (`nav_22bb7`, `nav_22ab4`...),
  `depart.i` (`textes_radio` : `COMMUNIC.DAT` dans `mission.bin`, 5e partie ; textes dans le tas
  lointain). Variables locales de l'original : zone `LOCAUX` = `FC00` du DGROUP, dans la carte de
  l'etat (contexte, cadre). `aff68.py` : `NAV=n`, `RADIO=n` (forcages), `CAS_NAV=n` (arrivees
  forcees appelees directement, puis les ecrans) ; horloge 84B4 comme VOL.PRG. Campagne 1 000 tours
  (avec radio, une image sur 2), 2 000 arrivees forcees, TrainSim 4 adversaires : **0 ecart**.
- **Etat de depart** (`etat_depart.fiche_joueur`) : fiches des 8 pilotes (fichier `180C` -> `9912`,
  `98CA`) et du joueur (`C240` = `9A42` : nom et indicatif par defaut de l'original, "Blair" /
  "Maverick" ; dans l'original, le joueur les donne a la fin du premier simulateur de vol) ; aussi dans l'etat du TrainSim (VOL.PRG en part pour
  la campagne). Sans elles, `$R` lisait un grade quelconque et la copie sans fin ecrasait le DGROUP.
- **Horloge 84B4** (ticks de 60 Hz, interruption de l'original : clignotements) : VOL.PRG la tient
  a tours x 12 / 5 (25 tours/s).
- **Corrections trouvees en route** : `F_46068` (68030 : mot haut de d2 non efface, adresse
  fausse si l'appelant y laissait quelque chose ; meme motif corrige plus bas dans `mission.i`) ;
  **tampon de la vue de VOL.PRG** (`vue_idx`) de 81 lignes : la vue du Hornet en a 105, son
  remplissage debordait sur le tas lointain (sauvegardes du cockpit, puis textes radio).
- **VOL.PRG** (`VOLAC.PRG`) : message radio force au tour 100 ("SPIRIT: My honor is to obey." en
  haut de la vue), joueur place au point au tour 300 ("Objective Reached", destination Nav 2).
  Juste apres, la vague du point commence et s'arrete sur les images des escortes (`0x30afb`,
  NONMOD 124) : prochain morceau de la campagne.
- Reste : vagues des points de navigation (`0x30afb`, `0x307f9`), visages de la radio, defilement
  d'un message trop long (`0xd996`), pilote automatique, carte, touches de la radio, appontage.

## 2026-10-26 : briefing minimal de la mission (VOL.PRG)

- **Choix** : les repliques de `BRIEFING.000` en sous-titres sur un ecran noir, sans les scenes
  (salle, plan de navigation, visages animes) ; le sous-titre est celui de l'original au pixel pres
  (`verif_briefing.py` : 24 sur 24 dans le banc, codes `$C $T $D` compris), la cadence est approchee
  (max(duree du fichier, 2 ticks de 60 Hz par lettre de la phonetique), x 5/6 en VBL de 50 Hz) ;
  Espace : replique suivante, Echap : fin du briefing. Detail : `docs/analysis.md`, "Briefing".
- **Modele** `tools-py/wc/briefing.py` ; **68030** `src/briefing.i` (`brief_mission`,
  `brief_sous_titre`, `brief_codes` : codes A et W non modelises) ; donnees : `mission.bin`, 6e partie
  (repliques et textes des missions de la campagne, duree calculee par `briefing.duree`) ; VOL.PRG :
  `briefing_jouer` avant la mission de la campagne (touche 5) ; `VOLBR.PRG` : avec `-DAUTOTEST`
  (VOLAC sans briefing, ses reperes de temps inchanges). `aff68.py` `BRIEFING=1` : 24 repliques,
  **0 ecart** ; Hatari : titre "Mission Briefing, Enyo System, 06:00 hours, 2654.110.", "Maverick,
  you're leading Alpha wing.", fin, puis le vol.
- **Etat de depart** : date et heure de la campagne (fichier `17FC` -> `C274`, pointeurs `9556`,
  `9558`).
- Reste du briefing : scenes et visages (images de `BRIEFING.VGA`... a etudier), plan de navigation
  ("Briefing Nav Map"), cadence exacte (animation des levres).

## 2026-10-26 : scenes du briefing, premiere image (etape A)

- **Choix** : chaque scene du briefing montree par sa premiere image, fixe (les animations : ecran
  mural, tetes du public, gestes, yeux et bouches, travelling, viendront ensuite) ; elle est
  redessinee quand la scene change, comme le fait le repartiteur de l'original. Salle et public (0, 1,
  5), commandant devant l'ecran (2, 3), gros plans (20-30) : **16 scenes sur 16 identiques a
  l'original** (`verif_scenes.py`, pixels dessines). Plan de navigation (4) : etape B (l'image d'avant
  reste).
- **Falcon** : tampon de la scene = l'ecran a partir de la ligne 24 (descripteur 9ED6 : table des
  lignes `TABLE_VGA + 48`) au lieu d'un tampon hors ecran recopie ; images dans `images.bin`
  (BRIEFING.VGA blocs 0, 1, 2, 4, 5 ; TALKING.VGA 0, 1, 9) ; tetes du public par `su_dessiner`
  (SUPERTM, echelle et angle). `pilotes.i` : marques des lignes a convertir decalees de la premiere
  ligne de la table d'une surface de l'ecran (`s_dy`), sinon les lignes 128-151 restaient sans
  conversion en true color. `aff68.py BRIEFING=1` (scenes et sous-titres) : 0 ecart ;
  `BRIEFING_PNG=dossier` : l'ecran du 68030 par replique.

## 2026-10-26 : plan de navigation du briefing (etape B)

- **Modele** `tools-py/wc/carte.py` (overlay `0x31940` : echelle, zones des vagues, symboles des
  points, noms sans chevauchement, panneau) et ellipse de TM.DRV (`pilotes.tm_ellipse`) :
  **identique a l'original au pixel pres** (`verif_carte.py`). Le meme code fera la carte en vol.
- **68030** : `src/carte.i`, `pilotes.i` (`tm_ellipse`) ; `briefing.i` : `brief_plan` (scene 4,
  redessinee a chaque replique : le point choisi suit `[1659]`), `brief_preparer` (comme l'original au
  debut du briefing : mission `0x3601a` et points de navigation `0x31c3e`, que le plan montre ; la
  preparation de la mission les refait ensuite). Le plan est dessine a l'ecran a partir de la ligne 4
  (l'original : tampon hors ecran recopie en y = 4) ; le remplissage final du tampon de la scene par
  l'original n'est pas refait (il effacerait le plan a l'ecran). `aff68.py BRIEFING=1` : 24
  repliques (scenes, plan, sous-titres), **0 ecart** ; Hatari : les trois etats du plan (Nav 1, aucun
  point, Tiger's Claw) comme l'original.
- Reste du briefing : animations (ecran mural, tetes du public, gestes, yeux et bouches, travelling),
  cadence exacte (levres), gros plans avec zoom ou accessoire (`[1659]` = 2, 8 ; `1661`).

## 2026-10-26 : animations du briefing

- **Choix** : les animations de l'original pas a pas : ecran mural et tetes du public (scene 0),
  gestes du commandant (2), travelling (3), public qui se leve (5), bouches et yeux des gros plans
  (20-30) ; **identiques a l'original image par image** (`verif_anim.py` : 21 repliques, 2 557
  images). Un pas de l'original est un retour de balayage du VGA (70 Hz) ; les durees des repliques
  sont des ticks de 60 Hz, convertis en pas (x 7 / 6) : la logique reste a cadence fixe.
- **Falcon** : `brief_pas` (`briefing.i`) fait un pas -> image, pas sans image, ou fin ; VOL.PRG
  (`briefing_jouer`) en fait 7 toutes les 5 VBL (`clock50`, credit de pas ; rattrapage de 10 VBL
  au plus) et montre l'ecran apres les pas d'une VBL s'il a change (le dernier etat ; les gestes du
  commandant se cumulent sur l'ecran, chaque pas est donc execute). Remplace la cadence approchee
  (`briefing.duree`, retiree). `mission.bin` : repliques de 12 octets (texte, phonetique,
  animation) ; `images.bin` : BRIEFING.VGA bloc 3 (gestes). `aff68.py BRIEFING=1` : 24 repliques,
  2 390 images, **0 ecart** (meme suite de pas). Hatari (`VOLBR.PRG`) : briefing complet anime en
  ~3 400 VBL (~7 % de plus que les 4 381 pas x 5 / 7 du modele : rattrapage plafonne pendant les
  chargements et les pas couteux) ; une capture prise pendant la conversion de l'ecran montre deux
  images (un seul ecran, comme en vol).

## 2026-10-27 : vagues des points de navigation (escortes, ordre 0)

- **Fait** : escortes rendues au debut d'une vague (`0x30afb`, `f_30afb`), ordre 0 de l'IA (attaque :
  `0x427bb`, patrouille et attaque `0x4264a`, le groupe s'egaille `0x4567e`, mode 9 `0x421cd`, aussi
  pour l'ordre 4). Modele `ia.py`, `frontieres.py` ; 68030 `ia.i`, `mission.i`. Contre l'original
  (`verif_ia.py -s`, parcours de la campagne avec le pilote automatique : `A` apres le decollage) :
  0 ecart ; `0x4567e` / `0x421cd` jamais atteints par l'original dans ces parcours, a confirmer.
  `aff68.py c NAV=50` : 0 ecart jusqu'au tour 102 (deux arrivees et leurs vagues, groupe qui
  s'egaille) ; `VOLAC.PRG` : passe "Objective Reached" jusqu'a la fin prevue (Echap, tour 400).
- **En route** : `_fiche_vaisseau` (modele) recopiait les armes de la classe par une tranche : au-dela
  de 0xFFFF la source etait vide et la memoire raccourcie (cas de vague de l'IAT, masques jusqu'ici
  par le NONMOD de `0x30afb`) : recopie sur 16 bits. Classe hors de la table (>= 0x3A, etat68) dans
  `0x307f9` / `0x30afb` : non modelisee des deux cotes (NONMOD 143 ; cas forces de l'IAT seulement).
  IAT : 24 operations, 0 ecart.
- **Suite** : le champ d'asteroides (classe 0x16, `0x307f9` : images du fichier 3, objets 10 a 60 de
  type 9), au tour 103 de `aff68.py c` (NAV=50).

## 2026-10-27 : champs d'asteroides

- **Fait** : zones de la vague (`0x49150`), entree et sortie (`0x49196`), objets crees et suivis
  autour du joueur (`0x490b7` et l'overlay `0x48610`), eclats et collisions (`0x2b816`, `0x4868f`,
  type 9), images de la classe 0x16 (`0x307f9`, `0x30afb`). Modele `tools-py/wc/asteroides.py` (aussi
  `0x487be` / `0x4879a`, auparavant dans `mission.py`) ; 68030 `src/asteroides.i` (inclus par VOL.PRG,
  IAT.PRG, aff68). Carte 68000 : zones `CDF6`, vitesse `39A2`.
- **Verifie** contre l'original (`verif_ia.py -s`, campagne avec pilote automatique jusqu'a Nav 2) :
  0 ecart sur 1 500 pas dans le champ, entree dans la zone, tirs (`-k`) ; `aff68.py c 1000` (NAV=50) :
  326 tours, 0 ecart, du decollage a la destruction du joueur (AE = 4). Mines (`0x48f3e`) et `660E`
  (`0x49033`, NONMOD 144) : pas rencontres, a confirmer.

## 2026-10-27 : pilote automatique (touche A) et ordre de depart 8

- **Fait** : le pilote automatique (`0x210be`, `tools-py/wc/ia.py` ; 68030 `src/autopilote.i`,
  avec AFFICHAGE : VOL.PRG, aff68) : refus et son message, suiveurs, cinematique de 120 pas en vue 12
  (vue 4 plein ecran, cadre "WING / COMMANDER"), saut, arrivee ; ordre de depart 8 (vaisseaux
  scriptes, `0x3e769`) et 7, 10 (`0x31763`). Detail : `docs/analysis.md`, "Pilote automatique".
- **Falcon** : la cinematique tourne a l'interieur d'un tour de boucle, comme l'original ; apres
  chaque image, `crochet_image` (VOL.PRG : `image_cine`, voljeu.s) convertit et montre l'ecran et
  attend son tick (un pas tous les deux ticks de 50 Hz), puis la boucle repart de maintenant ;
  pendant la cinematique toutes les images sont dessinees (`aff_sauter` / `sauter` a 0, modele et
  68030). Vue plein ecran : tampon de la vue de 128 lignes (`vue_idx`, table FF00), recopie par
  `tm_copie` (TM [7A5A], pilotes.i / pilotes.py). Carte 68000 : tables 3BEF / 3BFF (geometrie des vues
  4 et 5), `2E06`, `9D76`, table des lignes de la vue sur 128 mots.
- **Verifie** : contre l'original, 0 ecart (`verif_ia.py -a 20`, voir analyse) ; `AUTO=30 aff68.py c
  300` : 300 tours, 0 ecart, et les 120 images de la cinematique identiques au modele (aff68 compare
  maintenant l'ecran a chaque image d'une cinematique ; `CINE=dossier` : une sur dix en PNG). Hatari :
  `VOLAU.PRG` (touche A au tour 30). Correction en route : ordre 0, etape 11, cible perdue sans
  nouvelle cible : le 68030 engageait la manoeuvre 10 au lieu de finir la manoeuvre (0x45821).
- **Suite** : les cinematiques en `[AC]` = 2 (`0x3cb5a`, `0x3d7fc`, `0x3de42`) et leurs vaisseaux
  scriptes (`0x3e81e`).

## 2026-10-27 : mort du joueur (cinematique 0x3b300, jusqu'a l'ecran noir)

- **Fait** : `0x3b300` et ses dependances (cockpit rendu `0x3f459`, images des escortes `0x30cea` /
  `0x30d29`, vues 9 et 4 de `0x2a1bd` / `0x2988d`, fondu `0xee9b`) : modele `mission.F_3b300`,
  `mission.fondu` ; 68030 `src/mort.i` (avec AFFICHAGE). VOL.PRG : en campagne, a la fin du vol avec
  AE = 4, la cinematique puis l'ecran noir, avant le message de sortie. Detail : `docs/analysis.md`,
  "Mort du joueur".
- **Falcon** : images montrees par `crochet_image` (comme le pilote automatique) ; le fondu
  (`crochet_fondu` : `fondu_ecran`, voljeu.s) fait les pas de l'original (attente du retour de
  balayage du VGA, 70 Hz) a 7 pas tous les 5 ticks de 50 Hz, l'ecran converti et montre apres ceux de
  chaque tick ; il travaille sur `aff_dac` (gardee, puis rendue a la fin : `0xcc00`). Vue plein ecran
  de 200 lignes : la table des lignes de la vue passe de FF00 (128 lignes) a **FE70** (200 lignes,
  jusqu'a FFFF : en FF00, les lignes 128 et suivantes revenaient en DS:0 dans le modele, comme sur le
  8086, et sortaient du DGROUP sur le 68030) ; `vue_idx` 320 x 200. `images.bin` : PILOTANM.VGA
  bloc 0 (2,19 Mo ; aff68 : script deplace en $600000, il recouvrait la fin des images).
- **Verifie** : `NAV=50 aff68.py c 1000` (le joueur meurt au tour 325) : la mort, 68 images identiques
  au modele, l'etat ensuite, et les 63 pas du fondu du 68030 compares a `mission.fondu` (lui-meme
  identique a l'original pas a pas, banc) : 0 ecart. Hatari : `VOLMO.PRG` (AE = 4 force au tour 200 ;
  `scripts/series.sh VOLMO.PRG 600 24 25`) : cockpit, pilote, poursuite et explosion, fondu, ecran noir.
  La table des vues du Hornet rendue par `0x3f459` reste en place dans l'ordre du 68030 :
  `etat68.convertir(vues=True)` pour la comparer apres la mort.
- **Suite** : l'ejection (touche E), l'appontage (AE = 1 : `0x3c22e`, debriefing `0x39c55`), la fin
  de mission et les funerailles (`0x3a385`).

## 2026-10-27 : ejection (Ctrl E), capsule, pilote perdu

- **Fait** : Ctrl E (`0x64c0`), l'ejection `0x3b960`, `0x249ea`, le pilote perdu `0x3be82` et leurs
  dependances (camera scriptee `0x4a3b0` / `0x4a6e5` / `0x4a68d`, vues 10, 11, 13 de `0x2a1bd` /
  `0x2988d`, vue 7 du cockpit, texte centre `0x3e665`) : modele `mission.F_3b960`, `F_249ea`,
  `F_3be82`, `ia.F_4a6e5`... ; 68030 `src/ejection.i` (cinematiques), `combat.i` (camera scriptee,
  vues), `boucle.i` (Ctrl E), `depart.i` (vue 7). VOL.PRG : en campagne, AE = 2 -> ejection, puis
  `0x249ea`, et AE = 3 -> pilote perdu, avant le message de sortie. Detail : `docs/analysis.md`,
  "Ejection".
- **Appels lointains des overlays** : leurs segments sont des selecteurs (table des segments de
  l'en-tete FBOV) : `overlays.py WC.EXE appels ADR` les resout tous (avant : relevees dynamiques).
- **Falcon** : la table des vues de la capsule (COCKPIT.VGA bloc 8, 938 octets, des mots) est dans
  `mission.bin` (cle 0x108, avec les tables des cockpits) et copiee dans le tas proche (`alloc_proche`,
  comme le malloc `0x4adf` de l'original) ; `etat68` : tables du pilote (`2530`, `253A`), script de la
  camera (`2544`), `255A`, `9E9E`, `3BCC`, `6628`, `9D7A` en ordre 68000 (sans cela : indices
  d'images faux, NONMOD 60). `images.bin` : PILOTANM blocs 1 (pilote) et 2 (capsule).
- **Verifie** : contre l'original (`verif_ia.py -g -q -e 20`, nouvelle option `-e N` : Ctrl E au pas
  N) : 0 ecart sur toutes les fonctions de l'ejection (pilote recupere). 68030 contre modele
  (`EJECT=30 aff68.py c 100` ; `PERDU=1` : AE = 3 force apres `0x249ea`) : 221 images (621 avec le
  pilote perdu), 0 differente, etat identique. Hatari : `VOLEJ.PRG` (AE = 2 force au tour 200 ;
  `scripts/series.sh VOLEJ.PRG 600 48 40`) : pilote, Hornet abandonne qui explose, capsule ("BEACON
  ACTIVE"), poursuite, fondu, "Fin du vol : AE = 2".
- **Non verifie contre l'original** : le pilote perdu (il faut le porte-avions detruit) ; une touche
  pendant la cinematique (l'abrege : hors modele, comme la mort).
- **Suite** : l'appontage (AE = 1 : `0x3c22e`, debriefing `0x39c55`), la fin de mission (et ce qui
  suit le pilote recupere), les funerailles (`0x3a385`).

## 2026-10-28 : appontage (AE = 1)

- **Fait** : `0x3c22e` (approche au-dessus du pont, hangar), lutins des scenes (`0x39424`, `0x392a5`),
  `0x30d62`, commandes 0, 1, 2, 9-12 de la camera scriptee, vue 15 : modele `mission.F_3c22e`...,
  68030 `src/appontage.i`, `combat.i` (commandes, vue 15), `mission.i`. VOL.PRG : en campagne, AE = 1
  -> `0x3f459`, `0x3c22e`, avant le message de sortie (le debriefing `0x39c55` : a faire).
- **Echelle (68030)** : les tables d'axes des angles droits (`echelle_droit.i`, `dr_tx`...) avaient
  256 entrees ; le pont (SCRAMBLE.VGA bloc 8 : 296 et 320 pixels de large) debordait d'une table sur
  l'autre (morceau du pont a gauche de l'ecran) : 512 entrees. `echelle68.py` (2 000 cas) : 0 ecart.
- **VOL.PRG** : au debut d'une cinematique de fin de vol, premiere image convertie en entier
  (`aff_dac_change`) : l'ombre de la conversion pouvait differer de l'ecran montre (bande de l'ancien
  cockpit au-dessus de la vue de l'appontage, sous Hatari ; le DGROUP et l'ecran du PC etaient justes).
- **etat68** : lutins (`2042`, 5 x 0x16), `9AAE`, `9AE6`, `9AE8`, tables `25C2`, `260A`-`2649` (260A et
  261C se recouvrent : une seule plage), script `264A`.
- **Verifie** : contre l'original (`verif_ia.py -g -q -l 20`, nouvelle option `-l N` : joueur devant
  le porte-avions au pas N) : 0 ecart sur les fonctions de l'appontage ; 68030 contre modele
  (`APPONT=30 aff68.py c 100`) : 185 images, 0 differente, etat identique. Hatari : `VOLAN.PRG`
  (`scripts/series.sh VOLAN.PRG 600 40 40`) : approche au-dessus du pont, hangar, "Fin du vol : AE = 1".
- **Suite** : le debriefing (`0x39c55` : scene du hangar, "You got away pretty clean, sir!"), la fin
  de mission, les funerailles (`0x3a385`).

## 2026-10-28 : debriefing dans le hangar

- **Fait** : `0x39c55`, `0x394d3`, `0x6f38`, `0x54aa`, `0x74e5` : modele `mission.F_39c55`... ; 68030
  `src/debriefing.i` ; VOL.PRG : apres l'appontage, AE = 0, `662E` = -1, debriefing (`F_appontage`).
  `0x3f63c` (fin de la mission, avant le debriefing dans l'original) : a faire.
- **Falcon** : comme le briefing, le tampon de la scene (`9ED6`) est l'ecran a partir de la ligne 24
  (l'original : tampon hors ecran recopie par `0x54f8` ; `monde.py` : `0x542b`, `0x54f8`, `0x5490`) ;
  attente `0x7adb` : `crochet_attente` (voljeu.s : `attente_db`, 300 ticks de 60 Hz ou une touche
  nouvellement appuyee : les touches tenues, ou celles de l'autotest, ne comptent pas). `etat68` :
  `A98E`, `A82A`, places du debriefing, images, tables `2330`, `2338`, `237B`, degats (`20B0`).
  `images.bin` : SCRAMBLE.VGA blocs 1, 3, 5, 6, 9.
- **Verifie** : contre l'original : `0x6f38` et les lutins, 0 ecart ; `0x394d3`, `0x54aa`, `0x74e5`
  non releves par `verif_ia` (appels proches de frontieres) : verifies par les images (banc) et
  aff68. 68030 contre modele (`APPONT=30 aff68.py c 100`) : 245 images (appontage et
  debriefing), 0 differente, etat et ecran final identiques. Hatari : `VOLAN.PRG` (`scripts/series.sh
  VOLAN.PRG 1500 16 40`) : hangar, mecanicien, sous-titre 5 s, comme l'original (banc).
- **Suite** : la fin de mission (`0x3f63c`, ce qui suit le debriefing), les funerailles (`0x3a385`).

## 2026-10-28 : fin de la mission (liberation, fiches, bilan)

- **Fait** : `0x3f63c` (avant le debriefing, comme l'original : l'etat du chasseur `0x6f38` est lu
  apres), `0x40143`, `0x40301` : modele `mission.F_3f63c`, `F_40143`, `F_40301`... ; 68030
  `src/fin_mission.i` ; VOL.PRG : appontage, liberation, debriefing, fiches, bilan.
- **Etat de la campagne** : l'original charge la table des series (CAMP.000 bloc 1) dans le tas proche
  (`DFCE`, `9A88`) au debut de la partie, hors du vol ; ici `campagne_etat` (`mission.py`, `mission.i`)
  la pose au debut de la mission (`mission.bin`, cle 0x200, deja dans l'ordre du 68000), avec `C256`
  (serie) et `C255` (mission). `etat68` : fiches des pilotes (+0x1E, +0x20, +0x22), `9A88`, `C280`,
  `2FFA`-`2FFE`, `3000`/`3002`, `3006`-`300A`, champs de la table des series.
- **Verifie** : contre l'original (`verif_ia.py -g -q -l 20`) : `0x40143`, `0x40120` (8 appels),
  `0x40301`, `0x4026e`, `0x402af` : 0 ecart ; `0x3f63c` non releve (ses appels a `0x70c4` ne se
  rejouent pas ; `0x286e6`, `0x487be` verifies par ailleurs). 68030 contre modele (`APPONT=30 aff68.py
  c 100` ; `FIN_SERIE=n` : derniere mission de la serie, n points) : mission suivante, serie perdue
  (serie 3), serie gagnee (serie 2, classe 2) : 0 ecart.
- **Suite** : les scenes apres le bilan (`0x35cf8`, ceremonies `0x33511`, cinematiques de fin,
  funerailles `0x3a385`, retour au bar `0x40c66`).

## 2026-10-28 : debriefing du commandant (conditions des repliques)

- **Fait** : promotion (`0x406fa`), `0x35cf8`, conditions des repliques (`0x3455c`), scenes 10 et 11 du
  debriefing : modele `briefing.condition`, `suite`, `debriefing_debut` / `_fin`, `promotion`,
  `mission.fin_avant_debrief` / `fin_apres_debrief` ; 68030 `briefing.i` (`brief_condition`,
  `debrief_debut`, `debrief_replique`, `debrief_fin`, scenes 10 et 11 dans `brief_pas`),
  `fin_mission.i` (`fm_avant_debrief`, `fm_apres_debrief`), `voljeu.s` (`repliques_boucle` commune
  au briefing et au debriefing, `debriefing_cdt` apres l'appontage).
- **Donnees** : `mission.bin` : missions de la serie 1 (Enyo 1 et 2) ; repliques de 14 octets (+ decalage de la condition), septieme partie
  : les debriefings (`debrief_mission`) ; `images.bin` : BRIEFING.VGA bloc 6. La scene precedente d'une
  replique est celle de la derniere jouee (`br_dern` : les conditions sautent des repliques).
- **Verifie** : contre l'original : ordre des repliques et 13 sous-titres sur 13 (`verif_briefing.py
  -d`, nouvelle option) ; 68030 contre modele (`APPONT=30 aff68.py c 100`) : 1 841 images, 0 ecart ;
  Hatari (`VOLAN.PRG`, `scripts/series.sh VOLAN.PRG 1900 32 120`) : salle, gros plans, sous-titres,
  comme l'original.
- **Suite** : ceremonies (`0x33511`), cinematiques de fin de campagne, funerailles (`0x3a385`),
  retour au bar (`0x40c66`).

## 2026-10-28 : funerailles (0x3a385)

- **Fait** : funerailles du joueur (apres la mort : `0x3b300`, `0x3f63c`, `0x3a385(1)`) et d'un ailier
  mort pendant la mission (`9E42`, apres le debriefing du commandant, si la campagne continue :
  `0x3a385(0)`) : modele `tools-py/wc/funerailles.py` (champ d'etoiles `0x3af36` / `0x3b07b`, image de
  la ceremonie `0x3a15e`, deroulement), `briefing.py` (scene 17 `0x3a314` ; scene au-dela de 0x3b, 255 :
  la precedente continue ; couleur du parleur gardee en `9886`, 0xff : celle du precedent) ; 68030
  `src/funerailles.i`, `briefing.i` (`brief_jouer`, `brief_sous_titre`, scene 17 dans `brief_pas`),
  `voljeu.s` (`funerailles` : eloges par `repliques_boucle`). `ej_texte` prend le tampon (d1) :
  "THE END" dans la scene.
- **Ordre de la fin de mission** : la serie et la mission suivantes ne sont remises (`0x4082a`) qu'apres
  les funerailles de l'ailier, dont les conditions (operation 30 : ailier mort pendant cette mission)
  lisent celles de la mission jouee : `fm_apres_debrief` (grade) et `fm_suivante` / `mission.fin_suivante`
  (remise) separes.
- **Donnees** : `mission.bin`, 8e partie : les 7 listes d'eloges de BRIEFING.000 bloc 0 (cle (0, i) :
  decalages 8 i et 8 i + 4 de l'en-tete ; joueur : 1 + [239D + 2 serie], puis 0 ; ailier : 6, puis 5) ;
  `images.bin` : BRIEFING.VGA bloc 9. `etat68` : tables `2383`, `24D2`-`2512`, etoiles `9C86`, `9D06`,
  etat de la ceremonie (`9A8C`... `9B18`), `23B9`, `7732`, `652`, `9886`.
- **Falcon** : `772C` = 0 (pas de carte son) : la derniere boucle finit apres 160 images, comme l'original
  sans musique (avec musique : a la fin de celle-ci, `0x7f2e` : NONMOD 203). L'original passe ensuite a
  l'introduction et au generique ; VOL.PRG revient au bureau.
- **Verifie** : contre l'original (captures du banc, scenario de la mort) : les sous-titres sans nom
  propre ("It is always sad...", "He died...", "Fire!"...) identiques au pixel, les autres ne different
  que par le nom du pilote ; deroulement et images conformes. 68030 contre modele : `NAV=50 aff68.py c
  1000` (mort au tour 325, puis funerailles du joueur : 1 476 images, fondu 63 pas) et `APPONT=30
  AILIER_MORT=1 aff68.py c 100` (funerailles de Hunter : eloge 5 a 8 et son adieu) : 0 ecart. Hatari :
  `scripts/series.sh VOLMO.PRG 900 40 50` : mort, ceremonie, eloges, salut, salves, "THE END", fondu.
- **Suite** : ceremonies (`0x33511`), `0x35e33`, cinematiques de fin de campagne, retour au bar (`0x40c66`).

## 2026-10-28 : menu du titre (0x3cb5a, seconde partie)

- **Fait** : le menu (boutons de TITLE.VGA bloc 4, curseur de la souris d'ARROW.VGA bloc 0 : image 1
  sur un bouton, choix par clic, S, C, Entree, Espace ; message des Secret Missions) : modele
  `tools-py/wc/title_menu.py`, 68030 `src/title_menu.i` (premier code ecrit en anglais), boucle
  interactive `title_menu` dans `voljeu.s` : VOL.PRG demarre sur le menu (avec l'affichage, hors
  AUTOTEST) ; "Start Vega Campaign" -> la mission 1 d'Enyo (briefing) ; touches 1 a 4 -> le
  TrainSim contre l'adversaire n (essai, en attendant le bar) ; Echap : sortie.
- **Choix** : sans sauvegarde (pas encore de sauvegarde sur le Falcon), deux boutons ; les Secret
  Missions ne sont pas portees : `9A8A` = 0, leur message, comme l'original sans l'option `z` de
  WINGCMDR.CFG (celle de GOG : "v a904 z" -> trois boutons, "Continue" meme sans sauvegarde). La
  demo d'attente avant le menu (combat scripte, logo, generique) et le calibrage du joystick (touche
  J) : pas faits.
- **Falcon** : curseur dessine sur une copie propre de l'ecran, montre quand il bouge ; souris
  relative d'`ikbd.i` (un pixel par unite) ; une touche compte a l'appui (tenue avant : non).
- **Banc** : `BANC_SANS=F1,F2` (fichiers retires de GAMEDAT), `BANC_CFG="v a904"` (WINGCMDR.CFG
  remplace).
- **Verifie** : contre l'original (banc) : menu a trois boutons et curseur, menu a deux boutons, message
  des Secret Missions, menu redessine : identiques au pixel. 68030 contre modele (`MENU=1 aff68.py`) :
  quatre cas (Start, Continue, Secret Missions installees ou non : message ; touches et clics hors
  boutons ; fondu de 63 pas) : 0 ecart (le texte du message, 280 octets, deborde du tampon A8A6 sur
  A98E... comme dans l'original). Hatari (`scripts/shot.sh VOL.PRG 500`, `keytest.sh VOL.PRG 31 / 57
  / 30`) : menu, campagne, message, sans effet.
- **Suite** : la nouvelle campagne (`0x404c3` : TrainSim scripte, Game Over, nom, scores), le bar et la
  chambree.

## 2026-10-28 : score du TrainSim au-dessus de la vue dans toutes les versions

- **Decision** (proprietaire) : la variante Performance du score du TrainSim (2026-10-25,
  `docs/prototype.md` : "Score / Time / 1 UP" sur le mur au-dessus de la vue, seules les fins changees
  refaites ; ~44 -> ~40 ms par tour dessine, estime) devient le defaut de VOL.PRG et de toutes ses
  variantes : `SCORE_ECRAN` pose par `voljeu.s` ; `-DSCORE_VUE` : dans la vue, comme l'original
  (`VOLBV.PRG`, la mesure de reference du test V8). Rien n'est perdu en fidelite : meme texte, meme
  police, juste au-dessus du cadre. VOLP / VOLAP / VOLBP retires (VOL / VOLA / VOLB le sont).
- aff68 et memprof68 assemblent les modules sans `voljeu.s` : rendu de reference (score dans la vue),
  compare au modele ; `DEFS=SCORE_ECRAN` pour la variante.
- **Verifie** : Hatari `VOLA.PRG` (score au-dessus du cockpit), `VOLAC.PRG` (campagne : inchangee).

## 2026-10-28 : nouvelle campagne, debut (TrainSim impose, Game Over) - en cours

- **Fait (modele)** : `tools-py/wc/trainsim.py` : vague imposee de la nouvelle campagne (`3004`, appelee
  par `mission.F_etape_trainsim`), "Victory" (`0x3b5c1`, feu d'artifice `0x3ade0` / `0x3ae00`), "Game
  Over" (`0x3b755`). Analyse de la saisie du nom et du tableau des scores : `docs/analysis.md`.
- **verif_ia** : un releve ouvert dont l'appel est fini (pile remontee au-dessus de son entree ; un
  site, appel du pilote graphique, d'un pas precedent) est purge : sinon, un retour manque (overlay
  deplace) cachait toutes les frontieres suivantes. `ia.Mem.affichage` : le message dit la frontiere
  attendue par le releve.
- **Verifie** contre l'original (`verif_ia.py -g -q -s nc.txt 400 1 ...`, parcours : Echap x 3, "Start
  Vega Campaign") : `0x312dd` (vague imposee) et `0x3b755` (Game Over, 80 pas) : 0 ecart. "Victory" :
  pas sur ce parcours (le temps s'ecoule a l'etape 3), a verifier.
- **Fait ensuite (modele)** : remise a zero de la campagne (`0x37869`, table initiale `0x40ba8`, place du
  score `0x40b68`...), saisie du nom et de l'indicatif (`name_entry` : `0x411be`, `0x410cf`, editeur
  `0x40e8a`), ecran des scores (`hs_start`, `hs_table`, `hs_scroll_start`, `hs_scroll_step`, `hs_end` :
  `0x412d2`, `0x408e8`, `0x40955`). L'original dessine le tableau et la bande "SQUADRON: TRAINSIM" dans
  des tampons hors ecran (`0xdc35`) recopies dans la zone de texte du cockpit (`301E`) ; ici, dessines
  directement a l'ecran decoupe a cette zone (memes pixels ; descripteurs `9E02`, `9DE2` : l'ecran
  decoupe) ; tampons de travail en `FC80` / `FC90` / `FCA0` (l'original : sa pile).
- **Verifie** contre l'original : fonctions de la table (verif_ia) : 0 ecart ; saisie (frappe, nom valide,
  indicatif, Retour arriere) : zone identique au pixel (banc, captures) ; tableau : ecran entier identique ;
  defilement de la bande : identique a deux instants (pas 32 et 46).
- **Fait (68030)** : `src/trainsim.i` (Victory, Game Over, table des scores, remise a zero, saisie par
  touches : `ts_ne_start` puis `ts_ne_key`, ecran des scores : `ts_hs_*`), `ts_forced_wave` dans
  `mission.i` ; VOL.PRG : la boucle du vol en sous-routine (`fly`) ; "Start Vega Campaign" ->
  `new_campaign` : remise a zero, etapes du TrainSim (lancement, vol), "Victory" / "Game Over", fin
  des etapes (0x30cea, 0x3f459, 0x3f63c), score place, nom et indicatif au clavier (caracteres :
  tables du clavier du TOS, Keytbl), ecran des scores (12 s, puis la bande toutes les 3 ticks de 60
  Hz, jusqu'a une touche), puis la campagne (briefing d'Enyo 1, en attendant le bar).
- **C178 = 0x10** au debut de la nouvelle campagne : l'original y a la valeur laissee par l'ecran du
  titre (`0x30e9f(0x10)`) ; la vague imposee (`0x312dd`, fiche 660B + C178) ne trouve alors pas de
  vague et le temps s'ecoule jusqu'a la mort (banc : vague finie au pas 101, mort au pas 125) ; avec 0,
  la vague 2 viendrait et l'etape serait gagnee. Avec 0x10 : identique (aff68 : AE = 4 en 55 tours).
- **Falcon** : apres une cinematique, ecran converti en entier (`aff_dac_change`) : la vue y est
  montree directement en true color. `images.bin` : TITLE.VGA bloc 0x11 (feu d'artifice).
  `etat68` : champs de la table des scores (mots longs a des adresses impaires), contextes 9DA0 /
  9DD0, descripteurs, etincelles, pointeurs des noms des pilotes 9-14 (3039...), `MIRRORS` : modeles
  recopies (17C8 -> C240, 180C -> 9912) cartographies comme leur copie.
- **Verifie** : 68030 contre modele (aff68) : `NEW_CAMPAIGN=1` (remise a zero, place du score, saisie
  touche par touche avec Retour arriere, Echap, espace ; ecran des scores, 91 pas de la bande) ;
  `FORCED=1` (etape 2 imposee) ; `FORCED=1 TS_END=victory` / `game_over` (80 images chacune) : 0
  ecart. Hatari (`scripts/keyseq.sh VOL.PRG "12:31 30:46 ..." 500 26 100 shots/nc`, nouveau script :
  touches a des instants donnes) : menu, Get Ready, Game Over, saisie, scores, briefing. "Victory"
  contre l'original : toujours pas verifie (une etape 3 gagnee).
- **Suite** : le bar et la chambree (`0x36a71`, `0x38a1d`) ; l'ecran des scores hors nouvelle campagne
  (message `0x3113` / `0x3157`).

## 2026-10-29 : le bar, la scene et ses sorties (modele)

- **Fait (modele)** : `tools-py/wc/bar.py` : `start` (0x36a71 jusqu'a sa boucle), `step` (un pas de
  l'animation, toutes les 9 ticks de 60 Hz : partie des pilotes redessinee, Shotglass avec les
  etoiles derriere la vitre, les pilotes ; scripts d'octets, gestes d'attente de Shotglass tires au
  hasard), `status` (ligne d'etat : texte de la zone sous la souris, comme 0x7038, sinon " "),
  `click` (porte 4, TrainSim 5 ; Shotglass, pilotes, scores : plus tard), `finish`. L'original dessine
  dans un tampon hors ecran (9ED6, `0xdc35`) et en recopie des morceaux ; ici la scene est l'ecran
  (memes dessins, memes decoupes). Les deux pilotes du bar : lus dans CAMP.000 bloc 2 (l'original le
  charge en `9A86` dans le tas proche et le rend aussitot ; le monde du Falcon ne rend pas son tas).
- `pilotes.tm_image` : image au-dela du bloc (une etoile de sorte 15 : `[24F2 + 2 x 15]` lit la table
  voisine) : rien, comme `image_adr` du 68030 (le modele s'arretait).
- **Verifie** contre l'original (banc : nouvelle campagne puis Entree au tableau des scores ; etat du
  banc donne au modele) : six images de l'animation identiques au pixel (curseur compris) ; survol
  (TrainSim, porte, tableau des victoires : texte d'etat, curseur) identique.
- **Fait (68030)** : `src/bar.i` (`bar_start`, `bar_step`, `bar_status`, `bar_click`, `bar_finish`) ;
  VOL.PRG : `bar_play` (un pas toutes les 9 ticks de 60 Hz, souris : ligne d'etat et curseur, clic,
  Entree, Espace ; Echap : sortie) apres la nouvelle campagne ; la porte -> la mission (en attendant
  la chambree), le TrainSim -> un vol contre le premier adversaire (en attendant son choix).
  `mission.bin`, 9e partie : CAMP.000 bloc 2 ; `images.bin` : RECROOM.VGA blocs 0, 3-11.
- Modele corrige : la fin d'un script (octet 0xFF) n'etait jamais vue (`m.b` signe).
- **Verifie** : 68030 contre modele (`BAR=1 aff68.py`) : depart, 40 pas (souris sur chaque zone, gestes
  tires au hasard), clics, fin : 0 ecart ; contre l'original (banc) : 58 pas identiques au pixel ;
  Hatari (`keyseq.sh`) : nouvelle campagne puis le bar anime.
- **Suite** : la chambree et "Mission Hangar" (`0x38a1d`).

## 2026-10-29 : la chambree (0x38a1d)
- Modele `tools-py/wc/barracks.py` (nouveau code en anglais) : `start` (decor RECROOM.VGA bloc 0xC,
  emplacements, ligne d'etat, etat de l'animation tire au hasard comme `0x37d83`), `step` (`0x389f0` :
  voyants, goutte du robinet, eclaboussure, lampe, ligne d'etat ; horloge `[84B4]`), `status`,
  `click` (7 "Mission Hangar", 8 "Return to the Bar", "Exit to DOS" : sortie ; emplacements,
  medailles, "Load a game first." : plus tard), `finish`. Pas encore de parties sauvees sur le
  Falcon : les 8 emplacements sont vides (comme le SAVEGAME.WLD que l'original fabrique s'il manque).
- **Verifie** contre l'original (banc : `campagne.txt` jusqu'a la porte du bar ; DGROUP du banc a
  l'entree de `0x38a1d` donne au modele ; a chaque `0x389f0` l'horloge relevee, l'ecran pris a sa
  fin) : 748 pas sur 749 identiques au pixel, la souris passant sur toutes les zones (textes d'etat) ;
  le seul ecart : le curseur au premier pas (le Falcon dessine le sien). Piege du banc : un crochet a
  l'adresse d'un overlay se declenche aussi quand un autre overlay occupe la place (octets controles).
- **Fait (68030)** : `src/barracks.i` (`barracks_start`, `barracks_step`, `barracks_status`,
  `barracks_click`) ; `bar.i` : `zone_at_a0` et `status_text` partages. VOL.PRG : `scene_play`
  (boucle commune du bar et de la chambree : table de routines et periode ; horloge `84B4` tiree de
  `clock50` avant chaque pas) ; la porte du bar -> la chambree -> "Mission Hangar" : briefing et
  mission ; "Return to the Bar" : le bar ; "Exit to DOS", Echap : sortie. `300C` = 1 a la nouvelle
  campagne (comme `0x404c3`). Curseur : seules ses lignes sont sauvees, remises et reconverties (avant :
  l'ecran entier a chaque pas ; la chambree fait 30 pas/s). `-DSTART_BARRACKS` : VOL.PRG commence
  dans la chambree (test sous Hatari). `etat68` : zones `1D12`, places `1DE4`, textes `1E04`-`1E5B`,
  `300C`. `images.bin` : RECROOM.VGA bloc 0xC.
- **Verifie** : 68030 contre modele (`BARRACKS=1 aff68.py`) : depart, 400 pas (horloge + 2 ticks par
  pas, souris sur chaque zone), clics avec et sans partie : 0 ecart ; Hatari (`-DSTART_BARRACKS`) :
  scene animee (goutte, eclaboussure, lampe), environ 25 changements d'ecran par seconde.
- **Suite** : conversations du bar (`0x34b2e` mode 2), tableau des victoires (`0x375d5`), parties
  sauvees (`0x38943`, SAVEGAME.WLD), medailles.

## 2026-10-29 : conversations du bar (0x34b2e mode 2)
- Le moteur des repliques (briefing.py / briefing.i, deja verifie sur le briefing et les funerailles)
  joue aussi les conversations du bar ; complements : scene masquee sur 6 bits, accessoire (bit 0x40,
  `1661`), fonds 2 et 8 des gros plans (champ d'etoiles derriere le personnage, `165F`), compteur
  `B0` / `B2` des gros plans (`0x3595f`). Modele `bar.talk` (`talk_start`, `talk_end`).
- **Verifie** contre l'original : `verif_anim.py -b k` (banc : `campagne.txt` jusqu'au bar, clic sur
  le personnage ; l'etat de l'original pris a l'appel de `0x3af36` par la scene, pour comparer aussi sa
  mise en place) : Shotglass 8 repliques sur 8, pilote 1 10 sur 10, pilote 2 7 sur 7 identiques image
  par image ; le briefing toujours 21 sur 21. Pieges de l'outil : les repliques se numerotent depuis le
  debut de la liste (`[9A6A + 4 k]`), pas depuis la premiere vue (le clic du banc abrege la premiere) ;
  la recopie doit etre accrochee avant le clic.
- **Fait (68030)** : briefing.i (memes complements), bar.i (`bar_talk_start`, `bar_talk_end`,
  `bar_3ef82`, `bar_click` rend 0-2), `mission.bin` parties 9-11 (les trois listes, format des
  briefings), `images.bin` : RECROOM.VGA bloc 1, TALKING.VGA en entier. VOL.PRG : `scene_play` appelle
  la routine de la scene pour les resultats 0-2 (`bar_talk` : `repliques_boucle` avec les conditions,
  Espace : replique suivante) puis reprend. `-DSTART_BAR` : VOL.PRG commence au bar (serie 1, mission
  0), souris sur Shotglass (Hatari : Entree lance la conversation). aff68 : SCRIPT deplace en
  0xA00000 (images.bin depasse 3 Mo).
- **Verifie** : `BAR=1 aff68.py` : les trois conversations pas a pas (4 824 images), la fin et un pas
  du bar : 0 ecart ; Hatari : conversation de Shotglass, Espace, retour au bar anime. Echap envoye par
  `keyseq.sh` n'a pas arrete la conversation (Espace, oui) : a essayer a la main.
- **Suite** : tableau des victoires (`0x375d5`), parties sauvees (`0x38943`), medailles.

## 2026-10-29 : tableau des victoires du bar (0x375d5)
- Modele `bar.killboard` / `killboard_end` : tri de l'ordre `1BBC` (persistant, comme l'original),
  tableau noir (RECROOM.VGA bloc 2), police 3, grades, noms en majuscules, sorties et victoires ou
  "KIA" ; delai du double clic (`[84C0]`) entre deux affichages. Contexte de texte : LOCAUX (FC00 ;
  l'original : sa pile).
- **Verifie** contre l'original (banc : `campagne.txt` jusqu'au bar, clic sur le tableau ; etat du banc
  donne au modele) : identique au pixel, et avec un ailier marque mort (`C260`) : "KIA" identique.
- **Fait (68030)** : `bar_killboard`, `bar_killboard_end` (bar.i) ; VOL.PRG : un clic sur le tableau
  l'affiche jusqu'a une touche ou un clic nouveaux, puis le bar reprend. `images.bin` : RECROOM.VGA
  blocs 0-12. `etat68` : `1BB8`, `1BBC`. `-DSTART_BOARD` (avec `-DSTART_BAR`) : souris sur le tableau.
- **Verifie** : `BAR=1 aff68.py` (fiches tirees au hasard, un ailier mort, deux appels dont le second
  trop tot, la fin et un pas du bar) : 0 ecart ; Hatari : tableau, Espace, retour au bar.
- **Suite** : parties sauvees (`0x38943`, SAVEGAME.WLD), medailles, retour au bar apres les missions.

## 2026-10-29 : la radio (VID-COM, touches C et 1-9)
- Modele `tools-py/wc/radio.py` : piles des modes des ecrans, `0x24c6d(1, 4)`, menu (destinataire,
  message : `0x25aea`, `0x25bdc`, `0x25dc4`, `0x25e36`, `0x25ed8`), effet des messages (`0x267f7`) ;
  `ia.F_6347` : C et 1-9 ; `instruments.F_24a1f` : mode 4 de l'ecran de droite ; dans le monde du
  Falcon, `0x24c6d` n'agit que pour (1, 4) (les autres modes : sans effet, comme avant). Non faits
  (branches non modelisees) : panne de la radio (`0x222fa`), demande d'appontage (`0x26470`),
  retour a la base pour le role 9, et l'ailier qui rentre ensuite (`0x41ea8`).
- **Verifie** contre l'original : `verif_ia.py -q -s campagne.txt -r "pas:touche,..."` (nouvelle
  option -r : touches au pas N) : `0x25ed8`, `0x267f7`, `0x6347` sans ecart au decollage (4 messages)
  et en combat (pilote automatique, cible). Un ecart trouve et corrige : apres "Break and attack",
  `6645` reste a 1.
- **Fait (68030)** : `src/radio.i` ; boucle.i (`F_6347` : C, 1-9, avec AFFICHAGE), instruments.i
  (mode 4 ; tours sans image : menu refait). `etat68` : `8EC8`, `8E4A`, `AD8`-`ADB`, `AE1` (noms des
  as), `AE9` (textes des messages). Les descripteurs de travail du bar et du TrainSim passent de
  FC80 / FC90 a FD40 / FD50 : FC80 est dans la copie du texte du cockpit (`LOCAUX + 0x74`), que la
  reponse radio ecrit.
- **Verifie** : aff68 (`KEYS="t:code,..."`, nouvelle variable : touches au tour t) en campagne, avec
  le joueur aux points de navigation : 420 tours, messages 10, 7, 11, 9, 7 : 0 ecart ; Hatari
  (`-DSTART_MISSION` : la mission 1 sans briefing) : menu "VID-COM SYSTEM / To: SPIRIT", choix, reponse
  de Spirit dans la vue. Piege : `keyseq.sh` (hatari-event keydown) envoie la touche suivante pour 1-9
  (et Echap : rien) ; releve en memoire (`$3e0`) pour le voir.
- **Suite** : les autres touches de la campagne (vues F1-F9, carte N, S, H, V, B, M, F12).
