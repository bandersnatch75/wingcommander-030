#!/bin/bash
# Publication of a version on GitHub (remote "public", github.com/bandersnatch75/wingcommander-030) : the public
# history holds one flat commit per version (the tree of the tag vVERSION, parent : the previous public
# version), never the local history (older blobs quote texts of the game : docs/decisions.md 2026-10-31).
# Then the GitHub Release with the archive of scripts/release.sh.
# Checked : the tag vVERSION is HEAD, the archive built, the audit of HEAD and of the archive.
# Usage : scripts/release.sh VERSION ; git tag -a vVERSION ; scripts/publish.sh VERSION NOTES.md
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?usage : scripts/publish.sh VERSION NOTES.md}"
NOTES="${2:?usage : scripts/publish.sh VERSION NOTES.md}"
ZIP="$ROOT/build/release/wingcommander-030-$VERSION.zip"
REPO=bandersnatch75/wingcommander-030
cd "$ROOT" || exit 1
[ -f "$NOTES" ] || { echo "$NOTES : no such file" >&2; exit 1; }
[ -f "$ZIP" ] || { echo "no archive : scripts/release.sh $VERSION first" >&2; exit 1; }
[ "$(git rev-parse "v$VERSION^{commit}")" = "$(git rev-parse HEAD)" ] || { echo "v$VERSION is not HEAD" >&2; exit 1; }
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "uncommitted changes" >&2; exit 1; }
git ls-remote --exit-code --tags public "v$VERSION" > /dev/null && { echo "v$VERSION already public" >&2; exit 1; }
mkdir -p build/release/audit && (cd build/release/audit && rm -rf WINGCOM && unzip -q "$ZIP") || exit 1
"$ROOT/tools/venv/bin/python" -I -B tools-py/audit_release.py --head build/release/audit/WINGCOM/*.* build/release/audit/WINGCOM/DATA/* ||
  { echo "data of the copy found" >&2; exit 1; }
git fetch -q public main || exit 1
C=$(git commit-tree "v$VERSION^{tree}" -p public/main -m "Wing Commander 030 for the Atari Falcon030 and TT030, version $VERSION") || exit 1
git push public "$C:refs/heads/main" "$C:refs/tags/v$VERSION" || exit 1
gh release create "v$VERSION" -R "$REPO" --title "Wing Commander 030 for the Falcon030 and TT030 - version $VERSION" \
  --notes-file "$NOTES" "$ZIP"
