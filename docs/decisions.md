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
