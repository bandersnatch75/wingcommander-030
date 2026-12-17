#!/bin/bash
# Release archive for the testers (docs/diffusion.md E5, bring your own GOG copy) : WINGFALC.PRG (= VOL.PRG), WINGTT.PRG (the TT),
# README.TXT, LICENSE.TXT and LGPL.TXT (CR/LF), DATA\PAULA.DAT, in a WINGCOM folder, zipped into
# build/release/wingcommander-030-VERSION.zip ; no WC.EXE, no GAMEDAT, no WCDATA. Checked : clean git tree,
# readme.txt of this version, nothing of the copy in the files nor in the tree of HEAD
# (tools-py/audit_release.py --head ; the whole history : make audit).
# Usage : scripts/release.sh VERSION   (e.g. 0.1 ; then : git tag -a vVERSION)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage : scripts/release.sh VERSION}"
grep -q "version $VERSION" "$ROOT/readme.txt" || { echo "readme.txt : not version $VERSION" >&2; exit 1; }
[ -z "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ] || { echo "uncommitted changes" >&2; exit 1; }
make -C "$ROOT" -s < /dev/null > /dev/null 2>&1 || { echo "build failed" >&2; exit 1; }
OUT="$ROOT/build/release"
rm -rf "$OUT"; mkdir -p "$OUT/WINGCOM"
cp "$ROOT/build/tests/VOL.PRG" "$OUT/WINGCOM/WINGFALC.PRG" || exit 1
cp "$ROOT/build/tests/WINGTT.PRG" "$OUT/WINGCOM/WINGTT.PRG" || exit 1
mkdir -p "$OUT/WINGCOM/DATA" && cp "$ROOT/emu/hd/DATA/PAULA.DAT" "$OUT/WINGCOM/DATA/" || exit 1	# (the Paula sound, read when chosen)
sed 's/$/\r/' "$ROOT/readme.txt" > "$OUT/WINGCOM/README.TXT"
sed 's/$/\r/' "$ROOT/LICENSE" > "$OUT/WINGCOM/LICENSE.TXT"
sed 's/$/\r/' "$ROOT/LICENSE-LGPL" > "$OUT/WINGCOM/LGPL.TXT"
"$ROOT/tools/venv/bin/python" -I -B "$ROOT/tools-py/audit_release.py" --head "$OUT"/WINGCOM/*.* "$OUT"/WINGCOM/DATA/* ||
  { echo "data of the copy found" >&2; exit 1; }
( cd "$OUT" && md5 -r WINGCOM/*.* WINGCOM/DATA/* > MD5.TXT && zip -q -X -r "wingcommander-030-$VERSION.zip" WINGCOM )
cat "$OUT/MD5.TXT"; ls -l "$OUT/wingcommander-030-$VERSION.zip"
