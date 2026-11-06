#!/bin/bash
# Release archive for the testers (docs/diffusion.md E5, bring your own GOG copy) : WINGCOM.PRG (= VOL.PRG), WINGTT.PRG (the TT),
# README.TXT, LICENSE.TXT and LGPL.TXT (CR/LF) in a WINGCOM folder, zipped into
# build/release/wingcommander-falcon-VERSION.zip ; no WC.EXE, no GAMEDAT, no WCDATA. Checked : clean git tree,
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
cp "$ROOT/build/tests/VOL.PRG" "$OUT/WINGCOM/WINGCOM.PRG" || exit 1
cp "$ROOT/build/tests/WINGTT.PRG" "$OUT/WINGCOM/WINGTT.PRG" || exit 1
sed 's/$/\r/' "$ROOT/readme.txt" > "$OUT/WINGCOM/README.TXT"
sed 's/$/\r/' "$ROOT/LICENSE" > "$OUT/WINGCOM/LICENSE.TXT"
sed 's/$/\r/' "$ROOT/LICENSE-LGPL" > "$OUT/WINGCOM/LGPL.TXT"
"$ROOT/tools/venv/bin/python" -I -B "$ROOT/tools-py/audit_release.py" --head "$OUT"/WINGCOM/* ||
  { echo "data of the copy found" >&2; exit 1; }
( cd "$OUT" && md5 -r WINGCOM/* > MD5.TXT && zip -q -X -r "wingcommander-falcon-$VERSION.zip" WINGCOM )
cat "$OUT/MD5.TXT"; ls -l "$OUT/wingcommander-falcon-$VERSION.zip"
