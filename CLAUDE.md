# Wing Commander -> Atari Falcon030 / TT030

Portage personnel (non distribue) de Wing Commander (PC DOS VGA, Origin Systems 1990 ; reference : la version GOG) vers
l'Atari Falcon030 (puis TT030, CT60), teste sous Hatari sur macOS. Projet construit avec
l'atari-port-kit (/Users/laurent/Projets/atari-port-kit) : la methode est dans `/Users/laurent/Projets/atari-port-kit/FRAMEWORK.md`. Expliquer les choix, en
francais.

## Commandes
- `make` : assemble `src/*.s` -> `build/WINGCOM.PRG` (le jeu) et `build/tests/*.PRG` (variantes
  de test, outils), donnees generees dans `build/data/` ; tout est copie dans `emu/hd/` (= disque
  C: du Falcon, a plat).
- `scripts/run.sh [PROG.PRG]` : Hatari en fenetre (usage interactif) ; `JOYPAD=1` : joypad A
  emule au clavier.
- `scripts/shot.sh [PROG.PRG] [VBL] [out.png]` : capture sans fenetre apres N VBL (50/s), dans
  `shots/`. **Toujours l'utiliser pour verifier un changement visuel**, puis lire le PNG. Le boot
  EmuTOS prend >200 VBL : capturer a 400 minimum.
- `scripts/series.sh PROG.PRG VBL NOMBRE [PAS]` : serie de captures (animation image par image,
  avec une variante AUTOTEST).
- `scripts/keyseq.sh PROG.PRG "t:code ..." VBL N PAS DOSSIER` : touches appuyees a t secondes (temps
  reel), N captures toutes les PAS VBL (ex. la nouvelle campagne : "12:31 30:46 ...").
- `scripts/keytest.sh PROG.PRG CODE` : maintient une touche (code ST decimal, 77 = droite) et
  capture 2 images. Toujours faire un temoin avec une touche sans effet (30 = A).
- `scripts/freeze.sh [dossier]` : captures de reference (`-DFREEZE=n`) ; `tools-py/compare_png.py ref
  autre` : rendu identique au pixel pres ?
- `scripts/bench.sh PROG.PRG` : mesure ecrite sur la console TOS (Hatari `--conout 2`).
  **Profiler avant d'optimiser.**
- `scripts/sound.sh PROG.PRG [VBL] [out.wav]` : enregistre le son (AVI de Hatari -> WAV).
- `scripts/memtrace.sh PROG.PRG VBL...` : memoire `$3e0-$3ff` d'une version `-DDEBUG_MEM`.
- `scripts/kit-test.sh` : dossier WING du kit commun `~/Projets/kit-test/` (tout le kit : `~/Projets/kit-test.sh`, a exporter en une fois) ; **tests sur vrai materiel :
  `docs/hardware-tests.md`, a enrichir a chaque fonction qui depend du materiel**.
- `scripts/amiga.sh` : l'original dans FS-UAE (si Amiga) ; F12 > Save state pour l'analyse.
- `scripts/setup-tools.sh` : reinstalle les outils (vasm, vlink, a56, EmuTOS, venv Python).
- `scripts/gog_hd.sh [dossier]` : installe la copie GOG (`orig/gog` par defaut) dans `emu/hd`, comme
  le joueur (`WC.EXE`, `SM2.EXE`, `GAMEDAT\` a cote du programme).
- `scripts/dosbox.sh [CYCLES] [wc|sm2]` : l'original dans le DOSBox de GOG, en fenetre (defaut 4000 cycles,
  comme GOG) ; C: = `emu/dosbox/c` (copie de travail), captures dans `emu/dosbox/capture`
  (Ctrl+Option+F5 : AVI) ; Ctrl+F11/F12 : cycles -/+ 1000.
- `tools-py/wc/manifeste.py DOSSIER [sortie]` : noms, tailles, md5 d'une copie du jeu ->
  `data/gog_manifeste.txt` (versionne : empreintes seulement).
- Analyse de la version PC (`tools-py/wc/`, details dans `docs/analysis.md`) : `conteneur.py FICHIER...`
  (blocs ; `-x DOSSIER` : extraction), `lzw.py` (LZW d'Origin), `images.py FICHIER [planche.png]`
  (images RLE -> planche PNG, palette `GAME.PAL`), `x86.py FICHIER DEBUT LONGUEUR` (desassemblage
  x86 16 bits ; image de WC.EXE en `0x1200`).
  `overlays.py` (overlays VROOMM de WC.EXE), `appels.py ADRESSE...` (appelants d'une fonction).
  `supertm.py` (code original de mise a l'echelle de SUPERTM.DRV execute dans Unicorn : reference
  exacte), `echelle.py [N]` (reimplementation comparee a l'original, N cas par domaine : 0 ecart
  attendu ; ~1 min pour 5000 ; avec l'effacement de SUPERTM et les images sans echelle de TM.DRV),
  `agrandi_decoupe.py` (traces decoupes de l'agrandissement tourne). Vue du vol : `vue.py` (tri
  0x8818, effacement 0x8897, dessin 0x8939), **`verif_vue.py [-i DOSSIER] [ADVERSAIRE] [PAS
  [GRAINE]]`** (~1 min / 100 pas : DGROUP et tampon de la vue compares a l'original a chaque appel,
  0 ecart attendu ; `-i` : images du modele et des ecarts). Cockpit, textes, instruments :
  `cockpit.py`, `instruments.py`, `texte.py`, `pilotes.py`, `pc.py` ; **`verif_pc.py [-p] [-t] [-w]
  [-n] [-r] [-s SCRIPT] [-i DOSSIER] [ADVERSAIRE] [PAS] [SITE...]`** (~2 s par pas : memoire du PC,
  ecran, DAC compares apres chaque morceau de l'original ; `-p` depuis la preparation, `-t` la souris
  vise et tire, `-w` pauses entre les vagues, `-n` joueur place au point de navigation choisi tous
  les 100 pas, `-r` message radio force tous les 60 ; 0 ecart attendu ; docs/analysis.md "Cockpit").
  **`banc.py [TICKS] [-s script] [-p etats.npz] [-i dossier]`** : WC.EXE entier dans Unicorn
  (DOS/BIOS minimaux, horloge 60 Hz deterministe, clavier et souris scriptes, captures VGA) ;
  `-p` : DGROUP a chaque pas du vol, lu par `etat.py etats.npz [PAS...]` ; parcours jusqu'au
  combat du TrainSim : `-s tools-py/wc/scripts/simulateur.txt` (docs/analysis.md "Banc de
  l'original"). Disque : copie neuve de `orig/gog` dans `emu/banc/c` a chaque lancement.
  Logique du vol : `vol.py` (modele du mouvement, virgule fixe au bit pres), **`test_vol.py [N
  [PAS [GRAINE]]]`** (~15 s : fonctions originales appelees dans le banc + pas reels du combat du
  TrainSim, 0 ecart attendu) ; `ecrivains.py SCRIPT [N]` (qui ecrit position / vitesse / axes),
  `appels_pas.py SCRIPT [PROFONDEUR]` (arbre des appels d'un pas). IA : `ia.py` (decision,
  fonction par fonction, de la racine `0x4310f` aux tirs), **`verif_ia.py [-t] [-c] [-m MANOEUVRE]
  [salthi|dralthi|krant|gratha] [PAS [GRAINE]] [FONCTION...]`** (`-t` : le joueur vise et tire, `-c` :
  choc force contre l'adversaire, `-m` : manoeuvre forcee ; FONCTION `5515` : pas complet, DGROUP
  entier compare a chaque pas ; 30 s a 1 min : DGROUP et valeur rendue de chaque
  fonction modelisee compares a l'original, 0 ecart attendu ; poignees du pilote du son `0xb343`
  relevees puis rendues au modele ; `-p` : crochets poses avant le clic sur l'adversaire,
  preparation de la mission et lancement compris (`tools-py/wc/mission.py`), plus le controle
  d'ensemble de l'etape du TrainSim jusqu'au premier tour, ~15 s ; **`-s tools-py/wc/scripts/campagne.txt
  [-p]`** : premiere mission de la campagne (Enyo 1, serie 1 mission 0 : briefing, decollage, vol ;
  ~4 min pour 400 pas ; avec `-p` : preparation, lancement `0x3c0bb` et debut de la boucle
  compares a `mission.F_mission`, le vol se verifie sans `-p`) ; `STAGE=f.pkl` : etat de la
  tete de l'etape et frontieres sauves). **`etat_depart.py STAGE.pkl... [-n TOURS]`** : octets de
  l'etat de depart lus avant ecriture par l'etape et la boucle, compares a WC.EXE ;
  `etat_depart.etat_initial(exe, adversaire, graines)` : etat de la tete de l'etape construit
  depuis WC.EXE (docs/decisions.md, etape B).
  **Portage 68030 de la logique** (`src/vol.i`, etat du vol en ordre 68000 aux adresses du DGROUP :
  `etat68.py`) : **`scripts/vol68_test.sh [N [GRAINE]]`** (VOLT.PRG dans Hatari, cas tires par
  `test_vol68.py`, compares au modele : 0 ecart attendu ; `docs/decisions.md` 2026-10-23) ;
  **`scripts/vol68_objet.sh [GRAINE]`** (VOLO.PRG : fonctions d'un objet sur des etats de parties
  reelles, `ETATS=n` : recapturer n etats par adversaire) ; **`scripts/ia68_test.sh [GRAINE
  [OPS]]`** (~8 min ; IAT.PRG : IA et combats, `src/ia.i`, `src/combat.i`, pas complet compris,
  sur les etats de `capture_combat.py` et des variantes forcees ; DGROUP entier compare au
  modele, par lots ; Hatari arrete par NatFeats ; `ETATS=1` : recapturer ; operation 21 : pas
  complet en continu, `PAS=n` pas par partie, compares a chaque pas : `PAS=500
  scripts/ia68_test.sh 1 21`, ~16 min ; operation 22 : tours de la boucle du vol `0x6ec3`
  (`src/boucle.i` : commandes, pas, rendu minimal) avec des entrees scriptees, `TOURS=n` :
  `TOURS=300 scripts/ia68_test.sh 1 22` ; operation 23 : etape du TrainSim depuis WC.EXE puis
  `TOURS` tours, `src/mission.i` ; operation 24 : mission de la campagne (serie 1, mission 0 :
  Enyo 1) depuis WC.EXE, lancement `0x3c0bb`, puis `TOURS` tours ; les etats du vol de la campagne
  (`test_ia68.etats_campagne`) portent les cas forces de l'ailier, de l'ordre 3 et des grands
  vaisseaux).
  **Boucle du vol sur le Falcon** : `VOL.PRG` (`src/voljeu.s`, interactif : 25 pas/s sur horloge50,
  clavier et souris par `src/entrees.i` a la maniere du module d'entrees `0xcfc`, affichage de
  l'original en 68030 : vue, cockpit, textes, instruments (`src/pilotes.i`, `texte.i`, `cockpit.i`,
  `instruments.i`, `depart.i`, `echelle.i` en 8 bits ; ecran en index converti par `src/afficher.i`,
  lignes marquees : true color (defaut) ou 8 bits en plans par `c2p8.i` avec `-DECRAN8`
  (`VOLB8.PRG`) ; images, polices et tables : `make_images.py` ->
  `build/data/images.bin`) ; `-DSANS_AFFICHAGE` : rendu minimal des objets projetes ; part de la tete d'une etape du TrainSim construite depuis WC.EXE
  (`make_vol.py`, `make VOL_ETAT="capture n" -B build/data/flight_state.bin` : un etat capture),
  demarre sur le menu du titre (`src/title_menu.i`, boucle `title_menu` : "Start Vega Campaign" ->
  nouvelle campagne, `new_campaign` : TrainSim impose, Game Over, nom, scores (`src/trainsim.i`), puis
  le bar (`src/bar.i`, `bar_play` ; `BAR=1 aff68.py`) : la porte -> la chambree (`src/barracks.i`,
  `barracks_play` ; `BARRACKS=1 aff68.py` ; `-DSTART_BARRACKS` : VOL.PRG commence dans la chambree) :
  "Mission Hangar" -> le briefing, "Return to the Bar" -> le bar ; Shotglass, les pilotes : leur
  conversation (`bar_talk` ; `verif_anim.py -b k` : contre l'original ; `-DSTART_BAR` : VOL.PRG
  commence au bar, souris sur Shotglass ; avec `-DSTART_BOARD` : sur le tableau des victoires,
  `bar_killboard`) ; le TrainSim -> un vol ; en vol, la radio (C, 1-9 : `src/radio.i`, modele
  `radio.py` ; `KEYS="t:code,..." aff68.py` : touches au tour t ; `verif_ia.py -r "pas:touche"` ;
  `-DSTART_MISSION` : VOL.PRG commence par la mission 1, sans briefing) ;
  touches 1 a 4 : TrainSim contre l'adversaire n ; Echap : sortie ; `MENU=1 aff68.py` : menu compare
  au modele `title_menu.py`) ; sans affichage : adversaire choisi par 1 a 4 dans les 2 premieres
  secondes, ou 5 : mission 1 de la campagne
  (Enyo 1, cockpit du Hornet, tube de lancement ; `-DCAMPAGNE` : forcee ; `VOLAC.PRG` : avec
  `-DAUTOTEST`, `scripts/shot.sh VOLAC.PRG 360` : tube, 450 : vol vers Nav 1 ; radio forcee au tour 100 : 560,
  joueur au point au tour 300 : 966 "Objective Reached", sa vague, puis la fin (Echap, tour 400) ; `VOLAS.PRG`
  (`-DCHAMP`) : aussi au point suivant au tour 350, champ d'asteroides de Nav 2 (`scripts/series.sh
  VOLAS.PRG 1000 16 50` : asteroides de 1050 a 1550), Echap au tour 700 ; `VOLAU.PRG` (`-DAUTOPILOTE`) : touche A au tour 30, pilote
  automatique (`scripts/series.sh VOLAU.PRG 400 16 25` : cinematique, puis le cockpit vers 775) ; `VOLMO.PRG` (`-DMORT=200`) : joueur
  mort au tour 200 (AE = 4 force), cinematique de la mort et fondu au noir (`src/mort.i` ; `scripts/series.sh VOLMO.PRG 600
  24 25`), puis fin de la mission et funerailles (`src/funerailles.i` ; `scripts/series.sh VOLMO.PRG 900 40 50`) ; `VOLEJ.PRG` (`-DEJECTION=200`) : ejection au tour 200 (AE = 2 force ; `src/ejection.i` ;
  `scripts/series.sh VOLEJ.PRG 600 48 40`) ; `VOLAN.PRG` (`-DAPPONTAGE=200`) : au tour 200 joueur
  devant le porte-avions, appontage, debriefing au hangar, bilan, debriefing du commandant
  (`src/appontage.i`, `src/debriefing.i`, `src/fin_mission.i`, `briefing.i` ;
  `scripts/series.sh VOLAN.PRG 600 40 40`, `VOLAN.PRG 1500 16 40`) ; avant la mission de la
  campagne, briefing anime (scenes, plan, sous-titres ; 7 pas de 70 Hz toutes les 5 VBL) :
  `src/briefing.i`, Espace / Echap ; `VOLBR.PRG` : VOLAC avec le briefing, `scripts/series.sh
  VOLBR.PRG 500 24 150` : tout le briefing), preparation de la
  mission et lancement en 68030 : `src/mission.i`, donnees `make_mission.py` -> `mission.bin`) ;
  `VOLA.PRG` (`-DAUTOTEST=1` : commandes simulees, Echap au tour 400 : `scripts/shot.sh VOLA.PRG
  600`, message de fin vers VBL 1250) ; `VOLB.PRG` (`-DBENCH=1` : 300 tours d'affilee, temps du tour
  et de la conversion, puis des tours sans image, puis de chaque affichage : `scripts/bench.sh VOLB.PRG 6000` ;
  budget 40 ms). Images sautees : quand plusieurs tours sont dus, tous sauf le dernier passent sans image
  (`disp_skip`, `cockpit.i` ; `monde.py` : `m.sauter`) ; `-DIMAGE_SUR=n` : une image tous les n tours
  (test) ; `SAUT=n tools-py/wc/aff68.py ...` : verification ; `-DVERIF_TC` (VOL) : image true color comparee
  a l'ecran en index a chaque image, pixels faux dans le message de fin ; `flight_fast` (mis par le
  programme sauf sur 68060 ; `RAPIDE=0` dans aff68) : `mulu.l` / `divu.l` 64 bits dans vol.i et ia.i (`fm_r`) ;
  `flight_factors_ready` (a appeler au lancement, a5 = etat) : table des facteurs de vol_facteur ;
  **`CACHE=1 tools-py/wc/memprof68.py [ADV [TOURS [SAUT]]]`** : cout par routine et par affichage
  (Unicorn, cache de donnees du 68030 simule sur 8 placements ; 12,4 cycles par mot + 4,9 par
  instruction, ajuste sur le vrai 030 ; `SOUS=r1,r2` : sous-routines, `MANQUES=n` : conflits de cache) ;
  le profil de Hatari sous-estime.
  Score du TrainSim (toutes les versions de VOL, depuis le 2026-10-28) : sur le mur au-dessus de la vue,
  seules les fins changees refaites (`SCORE_SCREEN`, pose par voljeu.s) ; `-DSCORE_VUE` : dans la vue comme
  l'original (`VOLBV.PRG` : mesure) ; aff68 / memprof68 assemblent sans (rendu de reference compare au
  modele) : `DEFS=SCORE_SCREEN` pour la variante.
  Projection sur le DSP (`-DDSP_GEOM`, `src/geom.a56` charge par `src/chargeur.a56`, docs/dsp_geometrie.md) :
  `VOLG.PRG`, `VOLAG.PRG`, `VOLBG.PRG` ; `scripts/geom_test.sh [N]` (DSPT.PRG : calculs et projection du DSP
  contre le modele, temps), `scripts/geom_bout.sh` (sommes du DGROUP par tour, avec / sans DSP, `-DSOMME_ETAT`),
  `DEFS=DSP_GEOM aff68.py` (port hote emule par le modele). a56 : `jclr #n,x:adr` en adresse courte.
  Relance (DSP par Dsp_ExecBoot, commande 8 d'arret en sortie) : `RELVOLG.PRG` (deux fois `VOLRG.PRG`,
  `-DSANS_ATTENTE`). P interne du DSP : routines chaudes avant `end_int` (< $200, verifie par dsp.py).
  `scripts/profil_vol.sh [DEBUT [FIN [N]]]` : profileur de Hatari en vol (`-DPROFIL`).
  **Affichage 68030 contre le monde du Falcon en Python** : `tools-py/wc/aff68.py [ADVERSAIRE
  [TOURS [GRAINE]]] [-i FICHIER.png]` (Unicorn, ~15 s pour 1 000 tours : DGROUP, ecran, vue, tas,
  DAC compares a `monde.py` apres l'etape et chaque tour ; `GARDE=debut-fin` : ecritures dans le
  DGROUP avec la routine ; campagne : `AUTO=n` touche A au tour n (images des cinematiques comparees ;
  `CINE=dossier` : PNG), `EJECT=n` Ctrl E au tour n (ejection ; `PERDU=1` : pilote perdu), `APPONT=n` appontage (et debriefing, fin de mission ; `FIN_SERIE=n` : fin de la serie ; `AILIER_MORT=p` : ailier p mort, ses funerailles), `NAV=n` /
  `RADIO=n` forcent arrivees et messages radio,
  `CAS_NAV=n` : n arrivees forcees appelees directement ; `BRIEFING=1` : repliques du briefing pas a pas).
  Briefing contre l'original : `tools-py/wc/verif_briefing.py [-d] [SERIE NUMERO]` (-d : debriefing du commandant) (banc, ~30 s : chaque
  sous-titre au pixel pres), `tools-py/wc/verif_scenes.py [-d]` (~1 min : premiere image de chaque
  scene), `tools-py/wc/verif_carte.py [-i DOSSIER]` (~40 s : plan de navigation, `carte.py`),
  `tools-py/wc/verif_anim.py [-d] [-i DOSSIER]` (~1 min 30 : animations, image par image) ; `BRIEFING_PNG=dossier` avec `BRIEFING=1` : ecrans du 68030. A lancer apres chaque changement de
  l'affichage ou de la logique.
  `zmbv.py FICHIER.avi [-p DOSSIER]` : video de DOSBox (ZMBV) -> trames changees par seconde (et une
  image PNG par seconde) : mesure de la cadence de l'original.
- Prototype du moteur (`src/proto.s`, `docs/prototype.md`) : `PROTO8` / `PROTO16` / `PROTO816`
  (`-DENGINE=8|16|816`, interactifs), `PROTO8B` / `PROTO16B` / `PROT816B` (`-DBENCH=1` :
  `scripts/bench.sh PROTO16B.PRG 4000`) ; `make PROTO_OPTS=-DFREEZE=n -B build/tests/PROTO16.PRG`
  puis `scripts/shot.sh PROTO16.PRG 450` et `tools-py/proto_ref.py n capture.png 16` (rendu de
  reference, 0 pixel d'ecart attendu) ; `tools-py/proto_orig.py n...` : la reference comparee a la scene
  dessinee par le code original (SUPERTM.DRV dans Unicorn). Donnees : `tools-py/make_proto.py` (copie GOG).
  `-DROT=1` (`PROT16R`, `PROT16RB`) : vaisseaux reduits tournes par `src/echelle.i` ; `-DSALE=1`
  (`PROT16S`, `PROT16SB`, 16 bits) : rectangles sales (effacement et cockpit limites aux vaisseaux) ;
  **verification : `scripts/sale_verif.sh [PAS...]`** (pas 0 a n rendus a la suite, `-DSUITE=1`,
  captures avec et sans SALE identiques attendues).
- Profil : `scripts/profil.sh [PAS [N]]` (profileur de Hatari sur le pas PAS rendu sans fin,
  `-DPROFIL_PAS`, `OPTS` : variante ; cycles et defauts du cache d'instructions par adresse).
  **Profiler avec lui avant d'optimiser** : le cache d'instructions de 256 octets decide souvent.
  Prototype, mesures sans le TOS a la VBL : `-DSANS_DISQUETTE=1` (`flock`), `-DVBL_NU=1` (VBL
  reduite aux compteurs ; ecran plus change par le TOS : mesures seulement) : ~0,5 ms par image.
- Rotation et mise a l'echelle sur le 68030 : `src/echelle.i` (`scl_draw` : tous les cas de
  SUPERTM ; `rot_reduced` ; `echelle_agr.i` + `echelle_dec.i` : agrandissement tourne et ses traces
  decoupes, 16 bits ; `echelle_droit.i` : 0/90/180/270 ; `SCL_BPP` 1 ou 2 ; `-DECH_PROFIL=1` : sans
  les boucles de pixels de la reduction). Prototype : `-DANGLE0=1` (angle 0 par `rot_straight`).
  **Verification : `scripts/echelle_test.sh [N [GRAINE]]`** (Hatari : `ECHT.PRG`, `BPP=2` :
  `ECHT16.PRG` ; cas tires par `tools-py/wc/test_echelle.py`, compares a `echelle.py`, 0 ecart
  attendu ; `S="SMIN SMAX [1]"` : plage d'echelles, angles droits) ; rapide, sur l'hote :
  `tools-py/wc/echelle68.py [N [GRAINE [BPP [SMIN SMAX [DROITS]]]]]` (la routine dans
  Unicorn ; `ECH_SRC=fichier` : une autre version). Mesure : `scripts/bench.sh ECHB.PRG` ; par plage
  d'echelles : `scripts/echelle_mesure.sh ["8 48,48 128"]` (`OPTS=-D...` : variante ; cas tires par
  `test_echelle.py cas N GRAINE SMIN SMAX`).
  **Noms des programmes en 8.3** : un nom de 9 lettres est tronque par le GEMDOS (autre programme
  lance).
- Variantes : `DEMO.PRG` (squelette du kit : degrade + carre, fleches/Espace/Echap), `DEMOT.PRG`
  (`-DAUTOTEST=1`) ; outils `BANCMEM.PRG`, `RASTEST.PRG` (liste tenue a jour : nom, options, a quoi elle sert).

## Outils
- Assembleur : vasm (syntaxe Motorola, `tools/bin/vasmm68k_mot`), sortie TOS directe (`-Ftos`).
- DSP56001 : a56 (`tools/bin/a56`), via `tools-py/dsp.py`. a56 : pas d'etiquettes locales,
  `movec` pour les registres `m`, registre d'adresse utilisable une instruction apres son
  chargement (pipeline).
- Emulateur : `/Applications/Hatari.app` (v2.6.1). Options dans `scripts/hatari-common.sh` :
  Falcon 16 MHz, 14 Mo, RGB PAL 50 Hz, EmuTOS 1.4 FR. `MONITOR=vga`, `MACHINE=tt`,
  `CPULEVEL=6 CPUCLOCK=32` (68060), `MEMSIZE=4`, `HATARI_EXTRA="--addr24 off --ttram 64"`.
- Python : `tools/venv/bin/python` (capstone, pillow, numpy, unicorn). Outils dans `tools-py/`.
- Original de reference : PC DOS, version GOG (WC1 + Secret Missions 1 et 2), copiee dans `orig/gog`
  (depuis `/Applications/Wing Commander.app/Contents/Resources/game`) ; s'y joue dans le DOSBox
  fourni (`dosboxWC.conf`, `cycles=4000`).
- Aide a l'analyse seulement (jamais executee ni livree) : Amiga CD32 ("Dangerous Streets & Wing
  Commander", Europe), `~/Downloads/Dangerous Streets  Wing Commander (Europe) (EnFrDeIt)/` ; FS-UAE.
- Analyse de l'original : `docs/analysis.md` (a tenir a jour).

## Arborescence
- `src/` : sources assembleur 68030 (`falcon.i`, `ikbd.i`, `lzb.i` : socle du kit)
- `scripts/` : build, lancement, captures, mesures
- `tools-py/`, `tools-c/` : outils d'analyse, de conversion, de compression
- `docs/` : analyse de l'original, decisions, mesures, tests sur vrai materiel
- `data/` : fichiers versionnes sans donnees du jeu (manifeste)
- `orig/`, `assets/extracted/`, `assets/etat/`, `emu/amiga/` : donnees du jeu original, etats
  sauvegardes, ROM - **gitignore, ne jamais committer**

## Decisions d'architecture (a respecter)
1. **Logique du jeu a 50 Hz fixe**, independante de l'affichage : un "tick" par VBL de 50 Hz
   (`clock50`). Toutes les vitesses, timers et animations en ticks de 50 Hz (on reprend les
   valeurs de l'original telles quelles). Ne jamais ecrire de logique "par image affichee".
2. **Rendu separe de la logique**, organise par couche : la logique produit un etat, le rendu le
   dessine. Passer de 25 a 50 img/s doit rester un travail sur le rendu seul.
3. **Moteur** : prototype mesure (`docs/prototype.md`) : pire ecran du vol en true color 16 bits
   direct 25,4 ms (Hatari), 8 bits + conversion en plans 83,4 ms (ecarte). **Decision provisoire
   (2026-10-21) : true color 16 bits (RGB565), dessin direct** ; a revoir apres les tests sur vrai
   Falcon (vol de bus du Videl non emule : `docs/hardware-tests.md` P1-P5). Variante chunky gardee
   (option `CHUNKY`) pour le TT (plans) et la CT60.
4. **Feuille de route** : d'abord une version conforme a l'original (14 Mo, peu de compromis),
   rendu de reference "Quality" identique au pixel pres ; puis variante 4 Mo, 50 img/s, TT, CT60.
   Ne pas fermer ces portes (donnees precalculables au chargement, rendu par couche).
5. **Le joueur apporte sa copie GOG** (`docs/decisions.md` 2026-10-20) : le programme et le depot ne
   contiennent ni donnees ni code de l'original ; le Falcon reconnait la version (manifeste),
   convertit lui-meme les donnees (convertisseur 68030 identique octet pour octet au modele Python),
   lit les tables du jeu dans les fichiers du joueur (jamais recopiees dans nos sources) ; logique
   reimplementee d'apres `docs/analysis.md`, pas de desassemblage transcrit dans les sources.
6. **Cadence du vol : 25 pas/s fixes, un pas tous les 2 ticks de 50 Hz** (`docs/decisions.md`
   2026-10-21). L'original avance d'un pas par image, sans horloge (~23 pas/s dans le DOSBox de GOG
   a 4000 cycles, 11 a 35 selon la charge) : les valeurs par pas (vitesses, durees, compteur Time
   du simulateur...) sont reprises telles quelles. Les durees de l'original en ticks de 60 Hz
   (interface, messages, clignotements, double clic) sont converties en ticks de 50 Hz (x 5/6) pour
   garder leur duree reelle.

## Moniteur VGA, TT030, CT60
Socle commun (`falcon.i`, voir le kit) : le jeu est ecrit pour RGB/TV PAL 50 Hz, converti au
lancement pour le VGA (`screen_mode`, `vga_margin`, `clock50` sur `$4ba`/4, `vsync` saute une VBL
sur 6). Bureau en NTSC (vrai Falcon, TOS 4.04 d'origine) : `VsetScreen(.., 3, mode)` garde le bit PAL
du bureau (60 Hz : logique et musique 20 % trop rapides) ; `set_pal_mode` (falcon.i : VsetMode apres
chaque VsetScreen qui change de mode) remet le 50 Hz. Filet : `measure_vbl` (au lancement) compte 25 VBL
sur le Timer C et met `vbl_60` comme en VGA (`vbl_measured` ; `-DVBL_60`, `-DNO_VBL_MEASURE`,
`-DTEST_VBL_MEASURE` : resultat en `$3e0`, `scripts/memtrace.sh` : 100 en RGB, ~84 en VGA). TT : meme executable (cookie `_MCH`, `machine_tt`), dessin en 320x200 recopie en TT basse
(`tt_show`), palette via `palette_addr` (jamais `$ff9800` directement). CT60 : `flush_caches`,
`cpusha dc` avant chaque changement d'ecran, pas d'instruction absente du 68060 (`mulu.l` 64 bits,
`movep`...). Ne jamais donner au Videl l'adresse d'un tampon en memoire rapide (`fast_to_st`).

## Limites de Hatari (Falcon) a connaitre
Rendu Videl d'un bloc par trame : pas d'effet raster (palette ou adresse en cours de trame sans
effet), `$ff820e` ignore, `VWRAP` pris comme largeur affichee, pas de vol de bus par la video
(mesures optimistes), vitesse d'un 68060 non representative, joypad non simulable (port A). Le
moteur rend chaque image en logiciel ; le reste se verifie sur vrai materiel (`RASTEST.PRG`,
`BANCMEM.PRG`, `docs/hardware-tests.md`).

## Conventions Falcon
- Fenetre visible : 320x200 plein ecran, comme le mode VGA 13h du PC (a confirmer selon la version
  de reference) (`WIN_X0`, `WIN_W`, `WIN_H` de `falcon.i`) ; tout dessin
  decoupe a la fenetre.
- Video 8 bits 320x200 : plans entrelaces (8 mots par groupe de 16 px, 320 octets par ligne), mode
  VsetMode `$23` (BPS8|PAL), palette sauvee/restauree. Ecrans en ST-RAM (Mxalloc mode 0), alignes
  sur 256 ; donnees en n'importe quelle memoire (mode 3).
- Chaque programme fait `include "falcon.i"` et definit `main` (a6 = ecran, superviseur).
- Clavier et joystick : `src/ikbd.i` (interruption ACIA) : `joy1`, `keys`, `joy_all`. La voie
  TOS (`Kbdvbase`/`joyvec`) n'a rien recu dans Hatari + EmuTOS.
- Constantes partagees Python/assembleur : generees dans `build/data/*.i`, jamais recopiees.
- Donnees numpy vers le Falcon : toujours `.astype(">u2")` (un scalaire ou un `np.concatenate`
  repasse en petit-boutiste).
- Donnees par tableau (`.DAT` compresses, `lzb.i`), lues pendant les ecrans de chargement comme
  l'original ; le code y accede par des pointeurs.
- make compare les dates a la seconde : un fichier regenere dans la meme seconde que sa cible
  ne la fait pas refaire (`scripts/echelle_test.sh` efface ses .PRG apres avoir tire les cas).
- vasm : **ne pas utiliser `elseif`** (toujours pris comme vrai) ; une expression de plusieurs
  symboles definis plus loin peut etre mal calculee (verifier dans un listing `-L`) ; eviter les
  labels qui sont des directives (`image`...) ; verifier qu'une variante differe (`md5` des .PRG).
- Adresse video : ecrire `$ff8201`, `$ff8203`, puis `$ff820d` (sinon l'octet bas est remis a 0).
- MFP sous TOS : fin d'interruption logicielle (`bclr #n,$fffffa0f/11`).
- Code source en ASCII (compatibilite outils). **Nouveau code (depuis le 2026-10-28) en anglais** :
  commentaires, etiquettes, noms de fonctions, de variables et de fichiers (le code existant, en
  francais sans accents, sera traduit plus tard en une fois ; ne pas le melanger dans une meme
  routine). Les docs (`docs/`) et les explications au proprietaire restent en francais.
