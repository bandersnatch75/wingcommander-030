# Le DSP en coprocesseur pour la geometrie du vol (etude et prototype, 2026-10-25)

But : deporter sur le DSP56001 (libre pendant le vol) une partie des calculs du vol, au bit pres
de l'original, pour liberer le 68030 (qui reste seul a dessiner : le DSP n'ecrit pas en ST-RAM).
Candidat : la projection des objets (`F_28d7b`, loop.i), ~3,3 ms par tour sur le 030 (memprof68,
cout ajuste sur la machine ; `muls.l` / `divs.l` 64 bits y coutent plus que la moyenne du modele :
plutot ~4 ms), a chaque tour (25 par seconde, deux tours par image sur 030).

## Ce que fait la projection, par objet (~23 par tour dans le banc)

Position moins camera (68030), puis : longueur `d` (`m_long`) ; rejet si trop pres ; repere de la
camera (`v_frame` : 3 produits scalaires, 9 produits 24.8 tronques chacun) ecrit dans
`G_CAMERA[i]` (DGROUP) ; rejet si derriere ; `fdiv(z, d)` ; echelle (`fdiv`, `fmul`, bornes) ;
position a l'ecran (2 `fmul`, 2 `fdiv`) ; eclats : `fdiv`, `fmul`. Par tour : ~30 longueurs, ~60
divisions, ~250 produits (avec les vaisseaux, `F_29246`). Les branches (rejets) dependent des
resultats : le DSP doit faire toute la suite, le 68030 n'ecrire que les resultats (DGROUP).

## Prototype : les calculs au bit pres sur le DSP

`src/geom.a56` (charge par `src/loader.a56` : Dsp_ExecBoot puis le binaire par le port hote,
comme Tempest ; 766 mots en P:$40-$335) : commandes fmul, fdiv, longueur, tables, echo, banc.
- Entiers de 32 bits dans a1:a0 (48 bits signes). Transfert : 2 mots de 24 bits (bits 24-31 au
  signe etendu, puis 0-23).
- `fmul` : sur les valeurs absolues, membres de 23 bits (multiplicateur signe de 24 bits) :
  produit mod 2^40 = X0 Y0 + ((X1 Y0 + X0 Y1) mod 2^17) 2^23, puis >> 8, signe remis.
- `fdiv` : la division longue de l'original vaut floor(|a| x 256 / |b|) mod 2^32, signe remis
  (b = 0 : 2^(bits(|a|) + 8) - 1) : verifie en Python sur 300 000 cas. Quotient < 2^23 : estime
  par `div` sur les operandes ramenes sous 2^23, corrige par le reste exact (q D sur 56 bits) ;
  sinon 40 tours bit a bit.
- `length` : comme flight.py ; facteur de l'arbre de l'original remplace par ses 81 segments en q
  (table envoyee au lancement : 81 debuts, 81 facteurs, 256 index par paquets de 16), division
  16 / 16 par `div` + correction, `mul32x16_8` en membres de 23 bits.
- `cmp` du DSP n'accepte pas une paire 48 bits (x) : `sub` puis `add`.

Verification : `scripts/geom_test.sh [N]` (DSPT.PRG dans Hatari, `tools-py/wc/test_geom.py`) :
**0 ecart sur 3 x 5 000 cas** (valeurs de toutes tailles, cas limites : 0, +-1, 2^23, 2^24,
-2^31...), contre flight.py, et flight.i (68030) aux memes cas.

## Mesures (Hatari 2.6.1, 68030 16 MHz, DSP 32 MHz ; a confirmer sur la machine)

| | aller-retour DSP | calcul seul DSP | 68030 (flight.i) |
|---|---|---|---|
| fmul | 18 us | 3,5 us | 6 us |
| fdiv | 22 us | 5,75 us | 9 us |
| longueur | 38 us | 20 us | 37 us |
| mot du port hote | ~1,75 us | | |

(Hatari sous-estime le 68030 d'environ 2 fois sur la memoire ; le DSP et le port hote, a voir
sur la machine : DSPT.PRG est a mettre dans le kit.)

Le port hote coute plus que les calculs eux-memes : un appel par operation ne paie pas. Il faut
envoyer les donnees d'un objet une fois, faire toute la projection sur le DSP, et recevoir les
resultats une fois.

## Gain attendu pour la projection

Par objet : entree ~9 mots (position relative, type, rayon, taille ; repere de la camera et
constantes une fois par tour), sortie ~13 mots (repere `G_CAMERA[i]`, profondeur, x, y, echelle,
rejet, eclat) : ~40 us de port hote. Calcul sur le DSP avec le code actuel : ~85 us (longueur 20,
9 + 3 produits 40, 4 divisions 23) ; reecrit en registres (sans passer par la memoire) : ~45 us.
Le 68030 : ~140 us par objet (3,3 ms / 23).

- Sans recouvrement (le 68030 attend) : 40 + 45 = 85 us au lieu de 140 : ~1,3 ms par tour.
- Avec recouvrement (le DSP calcule l'objet k pendant que le 68030 envoie k + 1 et ecrit les
  resultats de k - 1 ; `F_29246`, `p_view_object` restent sur le 68030) : le 68030 ne paie que le
  port hote : ~2,3 ms par tour, ~4,5 ms par paire de tours (une image sur 2 a 25 tours/s), soit
  ~8 % du temps du 030.
- Suite possible : `F_29246` (vaisseaux : ~1 ms par tour), les collisions.

## Ce qu'il reste a faire pour l'integrer

1. Projection entiere en DSP (suite des calculs et des rejets de `F_28d7b`, sorties pour le DGROUP),
   avec fmul / fdiv en registres (gain de vitesse du DSP).
2. Cote 68030 : boucle de `F_28d7b` en deux passes (envoi, puis reception et ecritures dans le
   meme ordre), ou en pipeline objet par objet.
3. Exactitude : aff68 (DGROUP, ecran) et IAT tels quels : un DSP dans Unicorn n'existe pas ; pour
   aff68, un modele Python du programme DSP (les memes formules : flight.py) branche a la place du
   port hote, et la verification bit a bit dans Hatari (geom_test.sh, puis le vol complet par
   VERIF_TC et une comparaison de DGROUP).
4. Cohabitation avec la musique (plus tard) : tick du son en interruption "host command" (etude
   de Tempest, `docs/dsp_calcul.md`).

Cout estime : 2 a 3 jours. Gain : ~4,5 ms par paire de tours sur 030 (a confirmer sur la machine).

## Integration (2026-10-25) : `-DDSP_GEOM` (VOLG, VOLAG, VOLBG)

- `geom.a56`, commande 7 (un tour) : en-tete (LIM, K, L16, axes de la camera), puis par objet type,
  v, R, taille ; reponse : etat (visible, repere, echelle), repere `G_CAMERA[i]`, echelle,
  profondeur, x, y, image d'un eclat. Toute la suite de calculs et de rejets de `F_28d7b`, valeurs de
  32 bits ramenees a 32 bits signes entre deux operations (`st32`) : memes debordements que le 68030.
- Port hote du DSP par interruptions : reception rapide dans un anneau (X:$1000), emission par
  interruption depuis un anneau (X:$1400), arretee quand il est vide : le DSP calcule pendant que le
  68030 envoie et lit.
- 68030 (`F_28d7b_dsp`, loop.i ; `dsp_geom` mis au lancement sauf sur TT) : passe A (envoi, objet
  par objet) et passe B (toutes les ecritures de l'original, dans l'ordre des objets, des que le
  resultat d'un objet est la) entrelacees. Passe B possible plus tard que la lecture des entrees :
  `F_29246` et `p_view_object` n'ecrivent que dans l'objet i et l'objet 63 (verifie dans le code).
- Pieges : a56 code `jclr #n,x:address` en adresse courte (6 bits) : la variable d'etat est en
  X:$1F ; le type envoye doit avoir le haut de d0 a zero (le mot long ecrit fournit les 24 bits).

## Verification

1. Programme DSP contre le modele : `scripts/geom_test.sh 5000` : **0 ecart sur 5 000
   projections** (tous les etats : rejete, repere seul, visible, echelle).
2. Cote 68030 et ordre des ecritures : `DEFS=DSP_GEOM aff68.py` (port hote emule, modele du DSP) :
   **0 ecart**, 4 adversaires, SAUT 1 et 3, 200 tours (~5 000 objets projetes chacun).
3. De bout en bout, vrai DSP (Hatari) : `scripts/geom_bout.sh` (VOLA sans / avec, somme du DGROUP
   apres chaque tour, `-DSOMME_ETAT`) : **identique a chacun des 401 tours**, une image par tour, sur 2
   et sur 3. VERIF_TC 0.

## Mesures (Hatari ; a refaire sur la machine : VOLB / VOLBG, DSPT)

VOLB -> VOLBG : tour sans image 8,15 -> 7,03 ms (-14 %), tour dessine 25,0 -> 23,8. Profil de
Hatari : la projection et ses calculs (~8 % des cycles) remplaces par le chemin du DSP cote 68030
(envoi, lecture, ecritures : 5,5 %, attente du port hote comprise). Le vrai 030 paie la memoire
environ deux fois plus que Hatari : le gain devrait y etre plus grand, si le DSP suit (son calcul
par objet, ~60 us, n'a pas encore ete optimise : registres au lieu de la memoire).

## Sortie et relance (2026-10-25)

Comme Tempest : programme charge par `Dsp_ExecBoot` (remet le DSP a zero : pas de blocage a la
relance, contrairement a `Dsp_ExecProg`), et en sortie la commande 8 met le DSP au repos
(interruptions du port hote coupees, attente). Verifie dans Hatari : `RELVOLG.PRG` (deux vols de
suite par Pexec, `VOLRG.PRG` = VOLAG sans attente de touche, `-DSANS_ATTENTE`) : deux "Fin du vol",
puis "DEUX LANCEMENTS FINIS". Sur la machine : test E7 de Tempest a refaire avec RELVOLG.

## Optimisation du DSP (2026-10-25)

- Profil du DSP par Hatari (`dspprofile`, cycles par etiquette du listing a56 : outil
  `dspprof.py` de la session, a reprendre dans tools-py si besoin) : le code en P externe et les
  donnees en X externe coutent ~4 cycles par instruction, le code interne ~2.
- `fmul` en registres (membres de 23 bits par `asl` / `lsr`, plus de memoire) ; `factor` sous
  forme fermee (m = bits(A | B), decalages par `rep` avec compte en registre, table des nombres de
  bits de 256 mots ; verifiee en Python sur 400 000 couples) ; les routines appelees a chaque objet en
  P interne (P:$40-$1B4 : port hote, fmul, udiv, bits, facteur, mul16, st32 / lda / ldb ;
  `end_int` verifie par dsp.py), leurs variables en X interne.
- Resultat (Hatari) : calcul seul par objet 46 -> ~46 us (le banc melange les etats) ; VOLBG tour
  sans image 7,03 -> 6,93 ms. Le DSP n'est pas le facteur limitant : le 68030 passe par objet
  ~20 mots de port hote (~1,75 us chacun) et ses ecritures, plus que le calcul du DSP pendant ce
  temps (`dg_read` n'attend que ~1 % des cycles). La suite, s'il le faut, est cote 68030 : moins de
  mots (valeurs empaquetees : 3 valeurs de 32 bits en 4 mots), lectures et ecritures sur place.

## Port hote allege cote 68030 (2026-10-25)

Commande 7 empaquetee : par objet 6 mots envoyes au lieu de 10 (type et taille en un mot, 24 bits
bas de v0, v1, v2 ecrits tels quels, leurs octets hauts en un mot, rayon en 16 bits) et 7 mots
recus au lieu de 11 pour un objet visible (etat et echelle en un mot, repere en 3 + 1, profondeur,
x, y en 2) ; ecritures et lectures du port sur place (macros `DGE`, `DGL`, plus d'appels). Exact :
geom_test (3 000 projections), aff68 avec le modele du DSP, DGROUP identique a chaque tour
(geom_bout). Hatari : VOLBG 6,93 -> 6,97 ms par tour sans image (bruit) : son port hote ne coute
presque rien ; sur la machine, chaque mot passe par des acces d'entree-sortie lents : c'est la que
les ~40 % de mots en moins doivent se voir (VOLBG dans le kit).
