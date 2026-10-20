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
- Ouvert (au proprietaire) : version de reference (PC DOS ou Amiga CD32, voir `docs/analyse.md`),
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
     `docs/analyse.md`, on le reimplemente.
  5. **Version Amiga (CD32)** : aide a l'analyse seulement (code 68000 plus lisible pour nous, a
     verifier : memes formats de donnees ? memes algorithmes ?), jamais executee ni livree, puisque
     le joueur fournit la version PC.
  6. Diffusion : le kit (`scripts/kit-test.sh`) et l'archive ne contiennent que nos programmes ;
     `readme.txt` explique ou trouver les fichiers (installation GOG Windows ou Mac,
     `innoextract` pour l'installeur hors ligne : a verifier).
  7. Memoire : 6,9 Mo bruts ; la variante 4 Mo impose de lire les donnees a la demande (le PC le
     faisait aussi, sur 640 Ko).
- Ouvert : moteur (prototype du combat), cadence de la logique (horloge du PC a trouver).
