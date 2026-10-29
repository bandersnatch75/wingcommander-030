# Tests sur du vrai materiel

Le portage est developpe et verifie sous Hatari (Falcon 16 MHz, EmuTOS 1.4). Cette liste
rassemble ce qu'Hatari ne peut pas garantir, a verifier sur de vraies machines. Elle s'enrichit
au fil du travail : **chaque fonction qui depend du materiel y ajoute ses tests** (video, son,
cache, timings, commandes, accelerateur, TOS 4.04).

Resultat : `OK`, `KO` (avec une description, une photo ou une video de l'ecran), `-` (non fait).
Noter pour chaque seance : machine, memoire, TOS, moniteur, carte acceleratrice, disque.

(Modele de l'atari-port-kit : les tests generiques du socle sont deja la ; ajouter ceux du jeu.)

## Kit de test

Prepare par `scripts/kit-test.sh` dans `kit-test/` (a copier dans un meme dossier du disque) :

| Fichier | Contenu |
|---|---|
| `WINGCOM.PRG` | le jeu tel que distribue |
| `BANCMEM.PRG` | outil : mesures de la memoire et de l'affichage (section M) ; resultats dans `MESURES.TXT` |
| `RASTEST.PRG` | outil : effets raster du Videl (section R) |
| `*.DAT` | les donnees (dans le meme dossier) |
| `README.TXT`, `TESTS.TXT`, `VERSION.TXT` | readme, cette liste, md5 et version |

## A. Lancement et systeme

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| A1 | Lancement sous TOS 4.04 (vrai TOS, pas EmuTOS) | depuis le bureau | demarrage sans bombe | - |
| A2 | Retour au bureau | Echap a chaque ecran | bureau intact : resolution, couleurs, souris, son coupe | - |
| A3 | Detection de la memoire | 14 Mo, puis 4 Mo | version choisie comme prevu | - |
| A4 | Lecture des .DAT sur un vrai disque | IDE / CF / SCSI ; chronometrer les chargements | pas d'erreur ; durees notees (Hatari : quasi instantane) | - |
| A5 | Lancement depuis un sous-dossier | kit dans `C:\WINGCOM\` | les .DAT sont trouves | - |
| A6 | Avec des accessoires / AUTO (NVDI...) | configuration habituelle | pas de conflit (IKBD et VBL detournees) | - |

## B. Video, RGB / TV (PAL 50 Hz)

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| B1 | Ecran 320x200, 256 couleurs | jeu | image stable, bords noirs hors fenetre, pas de dechirure | - |
| B2 | Couleurs | comparer aux captures de Hatari | memes teintes | - |
| B3 | Television | si possible | image entiere visible (surbalayage) | - |
| B4 | Frequence a 50 Hz, bureau en NTSC | TOS 4.04 d'origine (CT60 desactivee), bureau en NTSC (60 Hz) ; lancer le jeu, lire la frequence dans le menu du moniteur ; chronometrer une sequence (musique) | 50 Hz dans le menu ; meme duree qu'en PAL et que sous Hatari (`set_pal_mode` : VsetMode apres VsetScreen ; sinon `measure_vbl` met `vbl_60`). Sur beast-falcon, sans le correctif : 60 Hz, jeu et musique 20 % trop rapides | - |

## C. Video, VGA (60 Hz)

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| C1 | Ecran 320x240 (lignes doublees) | jeu | image centree, bandes noires propres | - |
| C2 | Vitesse du jeu et de la musique | chronometrer une sequence en VGA et en RGB | memes durees (`clock50`) | - |
| C3 | Fluidite | defilement | leger tremblement attendu (50 ticks sur 60 images) | - |

## D. Performances

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| D1 | Cadence de reference | variante a barre de mesure (si prevue) aux endroits les plus charges | comme sous Hatari, ou noter l'ecart (vol de bus du Videl) | - |

## E. Son

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| E1 | Musique et bruitages | chaque niveau | comme l'original ; pas de craquements | - |
| E2 | Son apres retour au bureau | Echap | silence ; DSP et matrice rendus au systeme | - |

## F. Commandes

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| F1 | Joystick (port 1, IKBD) | directions, diagonales, feu | reponse immediate | - |
| F2 | Joypad Jaguar/STE (port A) | boutons, directions | **non simulable sous Hatari** | - |
| F3 | Clavier | touches du jeu, Echap | comme dans Hatari | - |
| F4 | Souris dans le vol (`VOL.PRG`) | deplacer la souris : le curseur jaune suit, le point blanc du manche (cadre en bas a gauche) s'ecarte ; bouton gauche : tir (points jaunes) ; bouton droit tenu : roulis (barre rouge) ; double clic : postcombustion | souris relative active malgre le mode joystick (`activer_souris` : commande IKBD `$08` apres `$14`) ; **non simulable sous Hatari sans fenetre** | - |
| F5 | Clavier dans le vol (`VOL.PRG`) | 1 a 4 dans les 2 premieres secondes (adversaire), puis fleches, pave numerique (7 8 9 4 5 6 1 2 3 0 .), Suppr / Inser, + / -, Tab, Espace, Entree, Maj tenu, Echap | manche (cadre en bas a gauche) comme dans `VOLA.PRG` ; Entree : leurre ; Echap : message de fin | - |

## G. Carte acceleratrice (CT60 / CT63, 68060)

Points du socle (falcon.i, ikbd.i), deja traites :
- `flush_caches` : `cpusha bc` + cache des branchements (CABC) sur 68060, CACR sur 68030 ;
  a appeler apres toute modification de code (correctifs d'un lecteur son d'origine...).
- `show_screen` : `cpusha dc` avant chaque changement d'ecran (ST-RAM en copie differee).
- `read_pad` : attente par lectures sur le bus (pas de `nop`, trop courts sur 68060).
- Instructions absentes du 68060 a eviter : `mulu.l`/`divu.l` 64 bits, `movep`, `cas2`, `chk2`...
- Hatari : execution correcte en 68060, vitesse NON representative.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| G1 | Lancement, CT60 active | jeu | comme A1 | - |
| G2 | Son avec CT60 | E1 | musique juste | - |
| G3 | Image avec CT60 | jeu | pas de dechets (caches) | - |
| G4 | Vitesse du jeu | chronometrer comme C2 | meme duree (logique a 50 Hz) | - |
| G5 | Joypad avec CT60 | F2 | comme sans carte | - |

## M. Mesures de la memoire et de l'affichage (`BANCMEM.PRG`)

Lancer, attendre ~10 s, lire, une touche ; garder `MESURES.TXT`. Reference Hatari (Falcon nu) :
ST-RAM ~7300 Ko/s, fenetre 288x200 ST->ST 14,4 ms, chunky->plans ~110 ms.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| M1 | Falcon nu, RGB | `BANCMEM.PRG` | resultats + `MESURES.TXT` | - |
| M2 | Falcon + CT60 | idem | copies vers la ST-RAM, 8 / 16 bits | - |

## P. Prototype du moteur du vol (`docs/prototype.md`)

Kit personnel (les PROTO*.PRG contiennent des donnees de la copie GOG du proprietaire). Chaque
mesure affiche ses resultats a la fin (ms par image) puis attend une touche : noter les chiffres.

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| P1 | `PROTO8B.PRG` (8 bits + plans) | RGB/TV, laisser tourner (~1 min) | chiffres notes ; Hatari : rendu complet 80,5 ms (moyenne), 83,4 ms (pire pas) | - |
| P2 | `PROTO16B.PRG` (true color 16 bits direct) | idem | Hatari : 21,2 / 25,4 ms ; **l'ecart avec la vraie machine mesure le vol de bus du Videl en true color** | - |
| P3 | `PROT816B.PRG` (chunky + conversion 16 bits) | idem | Hatari : 28,6 / 31,6 ms | - |
| P4 | `PROTO16.PRG` (interactif) | regarder 20 s, Echap | image stable, sans dechirure ni bandes ; vaisseaux fluides ; retour au bureau propre | - |
| P5 | P1 a P3 sur moniteur VGA | idem | chiffres notes (VGA 60 Hz : le Videl lit plus vite) | - |
| P6 | `PROT16RB.PRG` (16 bits, vaisseaux reduits tournes) | RGB/TV, laisser tourner (~1 min) | chiffres notes ; Hatari : vaisseaux 22,6 ms, rendu complet 36,1 ms (moyenne), 38,0 ms au pas PIRE_R ; a comparer a P2 (cout de la rotation sur la vraie machine) | - |
| P7 | `PROT16SB.PRG` (P6 + rectangles sales ; tous les vaisseaux tournes, agrandis compris) | idem | Hatari : rendu complet 41,0 ms (moyenne), 48,9 ms (pire pas) | - |

## V. Vol avec le vrai cockpit (`VOL.PRG`, `VOLB.PRG`, `docs/prototype.md` R3)

Dossier `WING\WC\` du kit commun `~/Projets/kit-test` (`~/Projets/kit-test.sh`, avec `LISEZMOI.TXT`) ; kit personnel (images.bin : donnees de la copie GOG du proprietaire, dans les PRG).

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| V1 | `VOLB.PRG` (mesure) | RGB/TV, laisser tourner (~15 s), lire les lignes MESURE puis une touche | chiffres notes ; Hatari : tour 31,5 ms + conversion 7,5 ms = 39,0 ms (budget 40) ; **l'ecart mesure le vol de bus du Videl en true color** | 2026-10-24, Falcon, moniteur NEC (VGA ?) : **tour 66,91 + conversion 14,16 = 81 ms** (x2,1 / Hatari) ; 5415 1,68 ; 8818 2,06 ; 8939 3,25 ; 8897 1,85 ; 23C9E 1,40 ; 6BAE 6,65 ; 53BB 6,35 ; 23DE7 0,25 ; 7A76 1,18 ; 24BBA 8,61 ; 3E516 2,15 |
| V2 | `VOL.PRG` (interactif) | choisir 1 a 4, Get Ready, voler 1 min (fleches, Espace, + / -, souris) | cockpit, vue, instruments, textes comme le jeu sur PC ; pas de reste d'image dans la vue ; cadence reguliere | 2026-10-24 : **KO, ecran blanc** (VOL, VOLA et VOLB pendant la mesure ; les programmes tournaient : chiffres de VOLB justes). Cause probable : un seul ecran, adresse jamais redonnee au Videl apres VsetScreen / VsetMode (le TOS 4.04 ne la garde pas ; EmuTOS si). Corrige (`show_screen` a chaque image, marges VGA au noir), a refaire |
| V6 | `VOLB.PRG` (ecran 8 bits) puis `VOLB16.PRG` (true color, `-DECRAN16`) | ~15 s chacun ; noter la premiere ligne MESURE de chacun | Hatari : 8 bits 30,5 + 14,2 = 44,7 ms ; true color 30,7 + 7,8 = 38,5 ms ; vrai Falcon en true color : 81 ms (V1) ; **l'ecart entre les deux sur le vrai Falcon decide de l'ecran** | 2026-10-24 : VOLB et VOLB16 affichent le jeu puis plantent a la sortie (pas de mesure), avec la palette par VsetRGB / VgetRGB et une sequence de sortie modifiee ; les versions sans ces appels revenaient au bureau. Refait comme Beast (qui revient au bureau sur ce Falcon) : palette ecrite dans les registres du Videl, sauvee et rendue directement, sortie d'origine de falcon.i ; **OK (2026-10-24, kit 18:37) : retour au bureau correct** (comme Beast). **8 bits : tour 63,18 + conversion 21,58 = 84,8 ms ; true color : 66,20 + 15,16 = 81,4 ms**. Le 8 bits ne gagne que 3 ms sur le tour (le vol de bus du Videl pese peu) et perd 6 ms en conversion : le vrai 68030 est ~2,1 fois plus lent que Hatari sur tout le code. **CT60 (68060)** : ~16 ms de tour + ~12 de conversion, en 8 bits comme en true color. -> true color par defaut (`-DECRAN8` : 8 bits ; VOLB16 devient VOLB, VOLB8 la variante 8 bits) |
| V7 | Images sautees (`VOLB.PRG` : 2e ligne MESURE, tours sans image ; `VOL.PRG` : une partie) | VOLB ~30 s (300 tours dessines puis jusqu'a 300 sans image) ; VOL : 1 min | VOLB : ms d'un tour sans image (Hatari 10,3 ; logique, cible, pannes, verrouillage). VOL : le jeu a sa vitesse (temps du TrainSim comme sur PC), image moins frequente sur 030, fluide sur 060 ; aucun reste d'image | 2026-10-24 (kits 22:33 / 22:59, apres les lots 1-3 d'optimisation) : **030 : tour 59,03 + conversion 2,95 = 62,0 ms (avant : 81,4) ; sans image 18,84 ms** ; affichages : 24BBA 8,83, 6BAE 6,88, 53BB 6,70, 8939 3,51, 8818 2,15, 8897 1,70, 23C9E 1,23, 7A76 0,93. **CT60 : 16,31 + 1,70 = 18,0 ms ; sans image 3,57**. Rapport vrai 030 / Hatari ~x2 partout, sauf 8818 (etoiles) x5,7 ; 2026-10-25 (kit 00:46, lots 4-6) : **030 : 50,90 + 3,10 = 54,0 ms ; sans image 17,16** (8818 0,28, 6BAE 4,93, 53BB 6,36, 24BBA 8,06, 8939 3,30) ; **CT60 : 15,05 + 1,73 = 16,8 ; sans image 3,40** : sur 030, une image tous les 2 tours a 25 tours/s (~12 images/s) |
| V8 | `VOLBG.PRG` (projection par le DSP, `docs/dsp_geometrie.md`), `VOLBV.PRG` (score du TrainSim dans la vue, comme l'original ; VOLB : au-dessus, par defaut) | comme V7, ~30 s chacun ; noter les deux lignes MESURE | Hatari, tour sans image : VOLB 8,15, VOLBG ~6,95 ms ; memprof (030 reel estime) : VOLB (score au-dessus) ~40,2 ms par tour dessine, VOLBV ~44,3 ; **l'ecart VOLB / VOLBG sur la machine dit si le port hote du DSP (acces d'entree-sortie lents) mange le gain** | - |
| V9 | `DSPT.PRG` (banc du DSP) | lancer, rien a l'ecran (~1 a 2 min), retour seul au bureau ; renvoyer `DSPT.BIN` | `scripts/geom_test.sh` cote Mac (`test_geom.py comparer` sur le fichier renvoye) : 0 ecart, temps fmul / fdiv / longueur / projection par aller-retour, mot du port hote (Hatari : ~1,75 us ; echo 5,5 us) | - |
| V10 | `RELVOLG.PRG` (deux vols de suite par Pexec, `VOLRG.PRG` : VOLAG sans attente) | ~1 min, puis une touche | deux vols, deux "Fin du vol", "DEUX LANCEMENTS FINIS", retour au bureau ; le DSP charge par `Dsp_ExecBoot` et mis au repos (commande 8) a la sortie : pas de blocage au 2e (test E7 de Tempest) | Hatari : OK |
| V11 | `VOLG.PRG` (jeu avec le DSP), puis `VOL.PRG` | voler 1 min, Echap ; relancer VOL.PRG depuis le bureau | jeu identique a VOL ; VOL marche apres | - |
| V5 | `BORDT.PRG` (couleur du bord en true color) | 15 s : noter la couleur du bord a chaque phase | rouge, vert, bleu, ou blanc : le registre qui donne le bord | 2026-10-24 : **rouge, blanc, bleu** : le bord vient de `$ff9800` (registre 0 du Videl), pas de `$ff8240`. VOLA gardait un bord blanc en l'ecrivant a chaque image : le TOS y recopie sa palette (couleur 0 blanche) apres Setscreen ; VOLA (a826d89 : `$ff9800` et `$ff8240` au noir apres chaque image) : **bord noir, OK**. Version suivante : les deux, plus VsetRGB (couleur 0 du TOS au noir, rendue a la sortie) |
| V4 | `VOLD.PRG` (diagnostic de l'affichage, `-DDIAG`) | lancer, regarder les 3 premieres secondes, attendre la fin (~30 s, tour 400), une touche ; envoyer `VOLDIAG.TXT` | trois bandes rouge, vert, bleu 3 s, puis le cockpit anime ; `VOLDIAG.TXT` : adresses de l'ecran, du Videl et Physbase egales, mode, sommes du DAC, de la palette, de l'ecran en index et de l'ecran true color aux images 1, 2, 50, 200, fin (nm_code, tours) ; une ligne EXCEPTION en cas d'erreur (PC-start : listing `-L`) | 2026-10-24 : bandes visibles, puis cockpit, vol et combat affiches ; VOLDIAG.TXT : au debut le Videl montrait $DE0B00 (ecran du TOS) malgre VsetScreen (notre ecran : $307E00) ; apres show_screen, le notre ; sommes de l'image 1 egales a celles de Hatari. VOL / VOLA / VOLB : notre ecran donne au Videl des le debut, comme VOLD, a refaire |
| V3 | V1 et V2 sur moniteur VGA | idem | chiffres notes ; affichage identique | - |

## R. Effets raster du Videl (`RASTEST.PRG`)

Touches 1 a 6 : test ; C : compensation du defilement fin ; Echap : sortie. Photo ou video.

| N° | Test | Attendu si ca marche | Resultat |
|---|---|---|---|
| R1 | Palette par bande (1) | 8 bandes de couleurs a gauche | - |
| R2 | Palette par ligne (2) | degrade continu a gauche | - |
| R3 | 16 couleurs par ligne (3) | bandes de gris decalees | - |
| R4 | Adresse par bande (4) | bandes a vitesses differentes | - |
| R5 | Adresse + defilement fin (5, C) | au pixel, lignes droites avec ou sans C ? | - |
| R6 | Defilement fin de tout l'ecran (6, C) | idem | - |

## T. TT030

| N° | Test | Comment | Attendu | Resultat |
|---|---|---|---|---|
| T1 | Lancement, TOS 3.06 | jeu | demarrage | - |
| T2 | Image | jeu | fenetre centree, lignes doublees | - |
| T3 | Couleurs | comparer au Falcon | palette 12 bits du TT | - |
| T4 | Retour au bureau | Echap | resolution d'origine | - |
| T5 | Son (DMA 8 bits, mixage 68030) | si prevu | tempo juste, pas de craquements | - |
