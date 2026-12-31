#!/bin/zsh
# Construit mTHEATER, le signe et l'installe dans ~/Applications/Applications Personnelles.
#   ./build_app.sh           version locale installée : mTHEATER.app (fr.stephan.mtheater)
#   DEV=1 ./build_app.sh     version de développement : « mTHEATER Dev.app » (fr.stephan.mtheater.dev), dans le dossier du projet
# NO_INSTALL=1 : construire sans installer.
set -euo pipefail

cd "$(dirname "$0")"

if [ -n "${DEV:-}" ]; then APP="mTHEATER Dev.app"; NO_INSTALL=1; else APP="mTHEATER.app"; fi
DEST="$HOME/Applications/Applications Personnelles"
ICONSET="assets/AppIcon.iconset"
BASE_PNG="assets/AppIcon-1024.png"

mkdir -p assets
swift assets/generate_icon.swift "$BASE_PNG"

rm -rf "$ICONSET"
mkdir -p "$ICONSET"
sips -z 16 16     "$BASE_PNG" --out "$ICONSET/icon_16x16.png" >/dev/null
sips -z 32 32     "$BASE_PNG" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
sips -z 32 32     "$BASE_PNG" --out "$ICONSET/icon_32x32.png" >/dev/null
sips -z 64 64     "$BASE_PNG" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
sips -z 128 128   "$BASE_PNG" --out "$ICONSET/icon_128x128.png" >/dev/null
sips -z 256 256   "$BASE_PNG" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256   "$BASE_PNG" --out "$ICONSET/icon_256x256.png" >/dev/null
sips -z 512 512   "$BASE_PNG" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512   "$BASE_PNG" --out "$ICONSET/icon_512x512.png" >/dev/null
cp "$BASE_PNG" "$ICONSET/icon_512x512@2x.png"
iconutil -c icns "$ICONSET" -o assets/AppIcon.icns
rm -rf "$ICONSET"

swift build -c release
BIN_PATH="$(swift build -c release --show-bin-path)/mTHEATER"

rm -rf "${APP:?}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN_PATH" "$APP/Contents/MacOS/mTHEATER"
chmod +x "$APP/Contents/MacOS/mTHEATER"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -n "${DEV:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier fr.stephan.mtheater.dev" -c "Set :CFBundleName mTHEATER Dev" -c "Set :CFBundleDisplayName mTHEATER Dev" "$APP/Contents/Info.plist"
fi
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Le catalogue garde le fond coloré quand macOS affiche les icônes en sombre (l'icns seul passe au noir).
[ -f assets/compile/Assets.car ] || ./assets/make_car.sh
cp assets/compile/Assets.car "$APP/Contents/Resources/"
for lang in fr en it es; do
  cp -R "Resources/${lang}.lproj" "$APP/Contents/Resources/"
  # La version de développement garde son propre nom.
  [ -z "${DEV:-}" ] || rm -f "$APP/Contents/Resources/${lang}.lproj/Localizable.strings"
done

SIGN="/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh"
if [ -x "$SIGN" ]; then
  "$SIGN" "$APP"
else
  codesign --force --deep -s - "$APP"
fi

if [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"
  rm -rf "${DEST:?}/${APP:?}"
  mv "$APP" "$DEST/$APP"
  echo "Déplacée : $DEST/$APP"
else
  echo "OK : $APP"
fi
