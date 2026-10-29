#!/bin/bash
# Prepare le kit de test pour une vraie machine (docs/hardware-tests.md) dans le kit commun a
# tous les projets, ~/Projets/kit-test/WING/ (ou DOSSIER ; tout le kit : ~/Projets/kit-test.sh,
# jamais dans le depot) : prototypes, vol (WC\), readme, liste des tests (texte CR/LF) et
# VERSION.TXT (etiquette du kit, md5, version git). Outils BANCMEM, RASTEST : dossier VIDEO du kit.
# Usage : scripts/kit-test.sh [DOSSIER]
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/../kit-test/WING}"
KIT_ID="${KIT_ID:-KIT $(date '+%Y-%m-%d %H:%M')}"	# (donne par ~/Projets/kit-test.sh : le meme partout)
GAME="${GAME:-DEMO}"; MAIN_SRC="${MAIN_SRC:-demo.s}"
VASM="$ROOT/tools/bin/vasmm68k_mot -m68030 -Ftos -nosym -quiet -I $ROOT/src -I $ROOT/build/data"
make -C "$ROOT" -s || exit 1
rm -rf "$OUT"; mkdir -p "$OUT"
cp "$ROOT/build/$GAME.PRG" "$ROOT/build/tests/BANCMEM.PRG" "$ROOT/build/tests/RASTEST.PRG" "$OUT/"
# nom : options (variantes du programme principal pour la vraie machine, ex. barre de mesure)
VARIANTS=(
)
for v in "${VARIANTS[@]}"; do
  # shellcheck disable=SC2086
  $VASM ${v#*:} -o "$OUT/${v%%:*}.PRG" "$ROOT/src/$MAIN_SRC" || exit 1
done
cp "$ROOT"/emu/hd/*.DAT "$OUT/" 2>/dev/null
# prototype du moteur (docs/prototype.md) : contient des donnees de la copie GOG du proprietaire
# (kit personnel, jamais diffuse)
cp "$ROOT"/build/tests/PROTO16.PRG "$ROOT"/build/tests/PROTO8B.PRG "$ROOT"/build/tests/PROTO16B.PRG \
   "$ROOT"/build/tests/PROT816B.PRG "$ROOT"/build/tests/PROT16RB.PRG "$ROOT"/build/tests/PROT16SB.PRG "$OUT/" 2>/dev/null
# vol avec le vrai cockpit (docs/hardware-tests.md section V) dans WC\ : programmes autonomes
# (images.bin incluse : donnees de la copie GOG du proprietaire, kit personnel, jamais diffuse)
mkdir -p "$OUT/WC"
cp "$ROOT"/build/tests/VOL.PRG "$ROOT"/build/tests/VOLA.PRG "$ROOT"/build/tests/VOLB.PRG \
   "$ROOT"/build/tests/VOLD.PRG "$ROOT"/build/tests/BORDT.PRG \
   "$ROOT"/build/tests/VOLB8.PRG "$ROOT"/build/tests/VOLBD.PRG \
   "$ROOT"/build/tests/VOLBG.PRG "$ROOT"/build/tests/VOLBV.PRG "$ROOT"/build/tests/VOLG.PRG \
   "$ROOT"/build/tests/DSPT.PRG "$ROOT"/build/tests/RELVOLG.PRG "$ROOT"/build/tests/VOLRG.PRG "$OUT/WC/" || exit 1
sed 's/$/\r/' > "$OUT/WC/LISEZMOI.TXT" <<'END'
Wing Commander - flight du TrainSim avec le true cockpit (tests V de TESTS.TXT)
Programmes autonomes (aucun other fname necessaire), Falcon 14 Mo, RGB/TV puis VGA.
Ecran true color par default (VOLB8 : 8 bits).

V7  VOLB.PRG : mesure (~30 s : 300 turns dessines, puis jusqu'a 300 without image). Noter les
    deux lines MESURE (turn + conversion ; turn without image) et les displays, puis une
    touche. Dernier releve (kit 2026-10-25 00:46) : 50,90 + 3,10 = 54,0 ms ; without image 17,16.
V8  Les variants, meme mesure que V7 (noter les deux lines MESURE de chacune) :
    VOLBG.PRG : projection des objects calculee par le DSP (le 68030 envoie, le DSP calcule).
    VOLB.PRG : score et time du TrainSim au-dessus du cockpit (default) ; VOLBV.PRG : inside la view,
    comme l'original. Estimation (memprof) : VOLB ~40 ms par turn dessine ; VOLBV ~44.
V9  DSPT.PRG : bench du DSP (rien a l'scrn, ~1 a 2 min), revient seul au bureau. Renvoyer le
    fname DSPT.BIN written inside ce folder (exactitude et time du port hote du DSP).
V10 RELVOLG.PRG : lance deux fois de rest le flight avec le DSP (VOLRG.PRG, commandes simulees,
    over seule au turn 400, ~30 s chacun). Attendu : deux vols, deux "Fin du flight", puis
    "DEUX LANCEMENTS FINIS" (une touche : bureau). Un blocage au 2e flight = DSP mal render.
V11 VOLG.PRG : jeu avec le DSP (comme VOL.PRG) : voler 1 min, Echap ; puis revenir au bureau
    et relancer VOL.PRG : il doit marcher normalement.

V2  VOL.PRG : jeu. Touches 1 a 4 inside les 2 premieres secondes (opponent), Get Ready,
    puis voler 1 min : fleches / pave = manche, Espace = shot, + / - = speed,
    Retour arriere = speed 0, Tab = afterburner, souris. Echap = over.
    Attendu : cockpit, view, textes et instruments comme sur PC, step de rest d'image.
V3  V7 et V2 sur moniteur VGA.
VOLA.PRG : comme VOL.PRG, commandes simulees, Echap automatique au turn 400.
V4  VOLD.PRG : diagnostic de l'display (see TESTS.TXT). V5  BORDT.PRG : colour du border.
END
sed 's/$/\r/' "$ROOT/docs/hardware-tests.md" > "$OUT/TESTS.TXT"
[ -f "$ROOT/readme.txt" ] && sed 's/$/\r/' "$ROOT/readme.txt" > "$OUT/README.TXT"
( cd "$OUT" && echo "$KIT_ID" > VERSION.TXT; md5 -r *.PRG WC/*.PRG >> VERSION.TXT; git -C "$ROOT" describe --tags --always --dirty >> VERSION.TXT )
ls -la "$OUT" "$OUT/WC"; du -sh "$OUT"
