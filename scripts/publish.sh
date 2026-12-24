#!/bin/bash
# Publication of a version on GitHub (remote "origin", github.com/bandersnatch75/wingcommander-030) : master pushed
# to main with the tag vVERSION, then the GitHub Release with the archive of scripts/release.sh. The history is
# public since 2026-12-24, cleaned of the game's quotes (docs/decisions.md 2026-10-31 and 2026-12-24) : every
# commit pushed is audited first (audit_release.py --since origin/main), never a push without it.
# Checked : the tag vVERSION is HEAD, the archive built, the audit of the new commits and of the archive.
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
git fetch -q origin main || exit 1
git ls-remote --exit-code --tags origin "v$VERSION" > /dev/null && { echo "v$VERSION already public" >&2; exit 1; }
git merge-base --is-ancestor origin/main HEAD || { echo "origin/main is not an ancestor of HEAD" >&2; exit 1; }
mkdir -p build/release/audit && (cd build/release/audit && rm -rf WINGCOM && unzip -q "$ZIP") || exit 1
"$ROOT/tools/venv/bin/python" -I -B tools-py/audit_release.py --since origin/main \
  build/release/audit/WINGCOM/*.* build/release/audit/WINGCOM/DATA/* || { echo "data of the copy found" >&2; exit 1; }
git push origin "HEAD:refs/heads/main" "refs/tags/v$VERSION" || exit 1
gh release create "v$VERSION" -R "$REPO" --title "Wing Commander 030 for the Falcon030 and TT030 - version $VERSION" \
  --notes-file "$NOTES" "$ZIP"
