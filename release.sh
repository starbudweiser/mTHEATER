#!/bin/zsh
# Publie une version : teste, compile, notarise (Apple), zippe puis crée la release GitHub.
# Usage : ./release.sh [fichier-de-notes.md]   (défaut : RELEASE_NOTES.md) — version lue dans Resources/Info.plist.
set -euo pipefail
cd "$(dirname "$0")"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
TAG="v$VERSION"
DIST="$PWD/dist"
NOTES="${1:-RELEASE_NOTES.md}"
[ -f "$NOTES" ] || { echo "Notes de version introuvables : $NOTES" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Modifications non commitées : commiter avant la release." >&2; exit 1; }
! git rev-parse "$TAG" >/dev/null 2>&1 || { echo "La version $TAG existe déjà." >&2; exit 1; }
git fetch -q origin main
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "Pas synchronisé avec origin/main (push manquant)." >&2; exit 1; }

swift test
NO_INSTALL=1 ./build_app.sh
rm -rf "$DIST"
DIST="$DIST" "/Volumes/OWC 6To/TAF/DEV/_TOOLS/notarize_app.sh" mTHEATER.app
ASSET="mTHEATER-$VERSION-macOS.zip"
mv "$DIST/mTHEATER.zip" "$DIST/$ASSET"
(cd "$DIST" && shasum -a 256 "$ASSET" > "$ASSET.sha256")
rm -rf mTHEATER.app

git tag "$TAG" && git push -q origin "$TAG"
gh release create "$TAG" "$DIST/$ASSET" "$DIST/$ASSET.sha256" --title "mTHEATER $VERSION" --notes-file "$NOTES"
echo "✓ https://github.com/starbudweiser/mTHEATER/releases/tag/$TAG"
