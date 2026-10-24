#!/bin/bash
# Prepare le kit de test pour une vraie machine (docs/tests-materiel.md) dans le kit commun a
# tous les projets, ~/Projets/kit-test/WING/ (ou DOSSIER ; tout le kit : ~/Projets/kit-test.sh,
# jamais dans le depot) : prototypes, vol (WC\), readme, liste des tests (texte CR/LF) et
# VERSION.TXT (etiquette du kit, md5, version git). Outils BANCMEM, RASTEST : dossier VIDEO du kit.
# Usage : scripts/kit-test.sh [DOSSIER]
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/../kit-test/WING}"
KIT_ID="${KIT_ID:-KIT $(date '+%Y-%m-%d %H:%M')}"	# (donne par ~/Projets/kit-test.sh : le meme partout)
JEU="${JEU:-DEMO}"; PRINCIPAL="${PRINCIPAL:-demo.s}"
VASM="$ROOT/tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I $ROOT/src -I $ROOT/build/data"
make -C "$ROOT" -s || exit 1
rm -rf "$OUT"; mkdir -p "$OUT"
cp "$ROOT/build/$JEU.PRG" "$ROOT/build/tests/BANCMEM.PRG" "$ROOT/build/tests/RASTEST.PRG" "$OUT/"
# nom : options (variantes du programme principal pour la vraie machine, ex. barre de mesure)
VARIANTES=(
)
for v in "${VARIANTES[@]}"; do
  # shellcheck disable=SC2086
  $VASM ${v#*:} -o "$OUT/${v%%:*}.PRG" "$ROOT/src/$PRINCIPAL" || exit 1
done
cp "$ROOT"/emu/hd/*.DAT "$OUT/" 2>/dev/null
# prototype du moteur (docs/prototype.md) : contient des donnees de la copie GOG du proprietaire
# (kit personnel, jamais diffuse)
cp "$ROOT"/build/tests/PROTO16.PRG "$ROOT"/build/tests/PROTO8B.PRG "$ROOT"/build/tests/PROTO16B.PRG \
   "$ROOT"/build/tests/PROT816B.PRG "$ROOT"/build/tests/PROT16RB.PRG "$ROOT"/build/tests/PROT16SB.PRG "$OUT/" 2>/dev/null
# vol avec le vrai cockpit (docs/tests-materiel.md section V) dans WC\ : programmes autonomes
# (images.bin incluse : donnees de la copie GOG du proprietaire, kit personnel, jamais diffuse)
mkdir -p "$OUT/WC"
cp "$ROOT"/build/tests/VOL.PRG "$ROOT"/build/tests/VOLA.PRG "$ROOT"/build/tests/VOLB.PRG \
   "$ROOT"/build/tests/VOLD.PRG "$ROOT"/build/tests/BORDT.PRG \
   "$ROOT"/build/tests/VOLB16.PRG "$ROOT"/build/tests/VOLBD.PRG "$OUT/WC/" || exit 1
sed 's/$/\r/' > "$OUT/WC/LISEZMOI.TXT" <<'FIN'
Wing Commander - vol du TrainSim avec le vrai cockpit (tests V1 a V6 de TESTS.TXT)
Programmes autonomes (aucun autre fichier necessaire), Falcon 14 Mo, RGB/TV puis VGA.
Ecran 8 bits (256 couleurs) depuis le 2026-10-24 : le Videl lit deux fois moins qu'en true color.

V6  VOLB.PRG puis VOLB16.PRG : la meme mesure en 8 bits puis en true color. Noter la premiere
    ligne MESURE de chacun (tour, conversion). Hatari : 8 bits 30,5 + 14,2 = 44,7 ms ;
    true color 30,7 + 7,8 = 38,5 ms ; vrai Falcon en true color : 81 ms (V1).

V1  VOLB.PRG : mesure. Laisser tourner ~15 s (300 tours, commandes simulees), puis noter
    les lignes MESURE (ms par tour : tour, conversion, puis chaque affichage). Une touche
    pour revenir au bureau. Budget : 40 ms par tour.
V2  VOL.PRG : jeu. Touches 1 a 4 dans les 2 premieres secondes (adversaire), Get Ready,
    puis voler 1 min : fleches / pave = manche, Espace = tir, + / - = vitesse,
    Retour arriere = vitesse 0, Tab = postcombustion, souris. Echap = fin.
    Attendu : cockpit, vue, textes et instruments comme sur PC, pas de reste d'image.
V3  V1 et V2 sur moniteur VGA.
VOLA.PRG : comme VOL.PRG, commandes simulees, Echap automatique au tour 400.
V4  VOLD.PRG : diagnostic de l'affichage. Au debut, 3 s : trois bandes rouge, vert, bleu
    (les voit-on ?), puis comme VOLA (fin seule au tour 400, ~30 s, puis une touche).
    Envoyer VOLDIAG.TXT (ecrit dans ce dossier) et dire ce que l'on a vu.
V5  BORDT.PRG : couleur du bord de l'ecran (15 s). Ecran noir, trois phases de 5 s :
    noter la couleur du BORD a chaque phase (rouge ? vert ? bleu ? blanc ?).
FIN
sed 's/$/\r/' "$ROOT/docs/tests-materiel.md" > "$OUT/TESTS.TXT"
[ -f "$ROOT/readme.txt" ] && sed 's/$/\r/' "$ROOT/readme.txt" > "$OUT/README.TXT"
( cd "$OUT" && echo "$KIT_ID" > VERSION.TXT; md5 -r *.PRG WC/*.PRG >> VERSION.TXT; git -C "$ROOT" describe --tags --always --dirty >> VERSION.TXT )
ls -la "$OUT" "$OUT/WC"; du -sh "$OUT"
